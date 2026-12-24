import CoreDesignSystem
import Domain
import Foundation
import Observation

/// SCR-NOTI-01 알림 목록 상태 (FR-NOTI-05)
public struct NotificationListState: Equatable, Sendable {
    public var page: NotificationPage = .empty
    /// 첫 페이지를 한 번이라도 받았는지 (빈 화면을 그 뒤에만 보인다)
    public var loaded = false
    /// 받은 시각 표기의 "오늘" 기준 (NFR-TIME-02)
    public var now: Date
    public var timeZone: TimeZone
    public var snackbar: SnackbarMessage?

    public init(now: Date, timeZone: TimeZone) {
        self.now = now
        self.timeZone = timeZone
    }

    public var isEmpty: Bool { loaded && page.items.isEmpty }

    public func timeText(of notification: AppNotification) -> String {
        DuriseoDateText.relative(notification.createdAt, now: now, timeZone: timeZone)
    }
}

public enum NotificationListIntent: Sendable {
    case appeared
    case becameActive
    case reachedEnd
    case tap(AppNotification)
    case tapBack
    case snackbarDismissed
}

public enum NotificationListEffect: Equatable, Sendable {
    case close
    /// 관련 화면으로 (SCREENS SCR-NOTI-01 "동작" 표)
    case open(NotificationDestination)
}

@MainActor @Observable
public final class NotificationListStore {
    public private(set) var state: NotificationListState
    public let effects: AsyncStream<NotificationListEffect>

    private let notifications: any NotificationRepository
    private let events: any EventRepository
    private let memos: any MemoRepository
    private let network: any NetworkMonitor
    private let clock: any AppClock
    private let effectContinuation: AsyncStream<NotificationListEffect>.Continuation
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var observer: Task<Void, Never>?
    @ObservationIgnored private var loadingMore = false
    /// 대상 확인 중 (두 번 눌러 두 번 이동하지 않게). 덮개는 없다 (D-127)
    @ObservationIgnored private var opening = false

    public init(notifications: any NotificationRepository, events: any EventRepository, memos: any MemoRepository, network: any NetworkMonitor, clock: any AppClock, timeZone: TimeZone = .current) {
        self.notifications = notifications
        self.events = events
        self.memos = memos
        self.network = network
        self.clock = clock
        state = NotificationListState(now: clock.now, timeZone: timeZone)
        (effects, effectContinuation) = AsyncStream.makeStream()
    }

    deinit {
        tasks.forEach { $0.cancel() }
        observer?.cancel()
        effectContinuation.finish()
    }

    public func send(_ intent: NotificationListIntent) {
        switch intent {
        case .appeared, .becameActive:
            // 들어올 때·앱으로 돌아올 때 첫 페이지를 다시 받는다 (Q-27)
            state.now = clock.now
            startObserving()
            tasks.append(Task { [weak self] in await self?.refresh() })
        case .reachedEnd:
            loadMore()
        case .tap(let notification):
            open(notification)
        case .tapBack:
            effectContinuation.yield(.close)
        case .snackbarDismissed:
            state.snackbar = nil
        }
    }

    /// 당겨서 새로고침. 실패·오프라인은 안내하지 않고 저장된 목록 그대로 (NFR-OFF-01)
    public func refresh() async {
        try? await notifications.refresh()
        await notifications.refreshUnreadCount()
        state.loaded = true
    }

    private func startObserving() {
        guard observer == nil else { return }
        let stream = notifications.observe()
        observer = Task { [weak self] in
            for await page in stream {
                guard let self else { return }
                state.page = page
                if !page.items.isEmpty { state.loaded = true }
            }
        }
    }

    private func loadMore() {
        guard state.page.hasMore, !loadingMore else { return }
        loadingMore = true
        let notifications = self.notifications
        tasks.append(Task { [weak self] in
            try? await notifications.loadMore()
            self?.loadingMore = false
        })
    }

    /// 기기 목록을 먼저 읽음으로 바꾸고(덮개 없음, 실패해도 막지 않음, D-127) 관련 화면으로 간다.
    /// 일정·메모는 온라인이면 대상을 먼저 받아 404면 "삭제된 일정이에요"·"삭제된 메모예요"를 보이고 머문다 (FR-NOTI-05 AC5, D-43)
    private func open(_ notification: AppNotification) {
        guard !opening else { return }
        if !notification.read {
            let notifications = self.notifications
            let id = notification.id
            tasks.append(Task { await notifications.markRead(id: id) })
        }
        guard let destination = NotificationRules.destination(of: notification) else { return }
        guard network.isOnlineNow else {
            effectContinuation.yield(.open(destination))
            return
        }
        switch destination {
        case .event(let id):
            let events = self.events
            check(destination, deleted: String(localized: "notification.deleted.event", bundle: .module)) { () async throws(DataError) in
                try await events.refreshEvent(id: id)
            }
        case .memo(let id):
            let memos = self.memos
            check(destination, deleted: String(localized: "notification.deleted.memo", bundle: .module)) { () async throws(DataError) in
                try await memos.refreshDetail(id: id)
            }
        case .anniversaries, .settings:
            effectContinuation.yield(.open(destination))
        }
    }

    private func check(_ destination: NotificationDestination, deleted message: String, _ fetch: @escaping @Sendable () async throws(DataError) -> Void) {
        opening = true
        tasks.append(Task { [weak self] in
            var failure: DataError?
            do throws(DataError) {
                try await fetch()
            } catch {
                failure = error
            }
            guard let self else { return }
            opening = false
            if case .api(let api) = failure, api.knownCode == .notFound {
                state.snackbar = SnackbarMessage(message)
            } else {
                // 받았거나 그 밖의 실패(네트워크 등)면 저장된 값으로 간다
                effectContinuation.yield(.open(destination))
            }
        })
    }

    func waitForTasks() async {
        var index = 0
        while index < tasks.count {
            await tasks[index].value
            index += 1
        }
    }
}
