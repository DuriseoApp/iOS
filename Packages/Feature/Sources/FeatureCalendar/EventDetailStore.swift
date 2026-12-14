import CoreDesignSystem
import Domain
import Foundation
import Observation

/// SCR-CAL-02 일정 상세 상태 (FR-CAL-03, FR-CAL-05)
public struct EventDetailState: Equatable, Sendable {
    public let id: String
    public var me: Me?
    public var event: Event?
    public var timeZone: TimeZone
    public var isDeleteDialogOpen = false
    public var isLoading = false
    public var snackbar: SnackbarMessage?

    public init(id: String, timeZone: TimeZone) {
        self.id = id
        self.timeZone = timeZone
    }

    var myId: String { me?.id ?? "" }
    public var isCouple: Bool { me?.space.type == .couple }

    public var target: EventTarget? {
        event.map { EventRules.target(of: $0, myId: myId) }
    }

    /// 수정·삭제는 작성자, '함께'면 둘 다 (FR-CAL-03 AC1·AC2)
    public var canEdit: Bool {
        guard let event else { return false }
        return EventRules.canEdit(event, myId: myId)
    }

    /// 작성자 닉네임 (FR-CAL-03 AC3): 내 것이면 내 닉네임, 아니면 상대 닉네임
    public var authorName: String {
        guard let event, let me else { return "" }
        if event.authorId == me.id { return me.nickname }
        if let partner = me.space.partner, partner.id == event.authorId { return partner.nickname }
        return ""
    }

    public var reminder: ReminderOption? { event?.reminder?.option }
}

public enum EventDetailIntent: Sendable {
    case appeared
    case tapBack
    case tapEdit
    case tapDelete
    case confirmDelete
    case cancelDelete
    /// 내 알림 칩 (nil은 "없음"): 바로 `PUT`/`DELETE …/reminder` (FR-CAL-05)
    case pickReminder(ReminderOption?)
    /// 수정 화면이 닫히며 남긴 안내
    case showMessage(String)
    case snackbarDismissed
}

public enum EventDetailEffect: Equatable, Sendable {
    /// 상세를 닫는다. 문구가 있으면 앞 화면에 안내한다
    case close(message: String?)
    case edit(String)
}

@MainActor @Observable
public final class EventDetailStore {
    public private(set) var state: EventDetailState
    public let effects: AsyncStream<EventDetailEffect>

    private let meRepository: any MeRepository
    private let events: any EventRepository
    private let effectContinuation: AsyncStream<EventDetailEffect>.Continuation
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var observers: [Task<Void, Never>] = []
    @ObservationIgnored private var observing = false
    /// 서버 요청 중이면 기기에서 일정이 사라져도 요청 결과가 화면을 닫는다 (안내 문구를 잃지 않게)
    @ObservationIgnored private var inFlight = 0
    @ObservationIgnored private var hadEvent = false
    @ObservationIgnored private var closed = false

    public init(id: String, me: any MeRepository, events: any EventRepository, timeZone: TimeZone = .current) {
        meRepository = me
        self.events = events
        state = EventDetailState(id: id, timeZone: timeZone)
        (effects, effectContinuation) = AsyncStream.makeStream()
    }

    deinit {
        tasks.forEach { $0.cancel() }
        observers.forEach { $0.cancel() }
        effectContinuation.finish()
    }

    public func send(_ intent: EventDetailIntent) {
        switch intent {
        case .appeared:
            startObserving()
            refresh()
        case .tapBack:
            close(message: nil)
        case .tapEdit:
            if state.canEdit { effectContinuation.yield(.edit(state.id)) }
        case .tapDelete:
            if state.canEdit { state.isDeleteDialogOpen = true }
        case .cancelDelete:
            state.isDeleteDialogOpen = false
        case .confirmDelete:
            state.isDeleteDialogOpen = false
            delete()
        case .pickReminder(let option):
            setReminder(option)
        case .showMessage(let text):
            state.snackbar = SnackbarMessage(text)
        case .snackbarDismissed:
            state.snackbar = nil
        }
    }

    private func startObserving() {
        guard !observing else { return }
        observing = true
        let meStream = meRepository.observeMe()
        observers.append(Task { [weak self] in
            for await me in meStream { self?.state.me = me }
        })
        let eventStream = events.observeEvent(id: state.id)
        observers.append(Task { [weak self] in
            for await event in eventStream {
                guard let self else { return }
                state.event = event
                if event != nil {
                    hadEvent = true
                } else if hadEvent, inFlight == 0 {
                    // 다른 경로(다시 불러오기 등)로 기기에서 지워졌다
                    close(message: nil)
                }
            }
        })
    }

    /// 들어올 때 `GET /events/{id}`. 404면 닫고 공통 오류, 그 밖의 실패는 조용히 기기 값을 보여 준다 (D-111, D-112)
    private func refresh() {
        let events = self.events
        let id = state.id
        run { () async throws(DataError) in
            try await events.refreshEvent(id: id)
        } onError: { [weak self] error in
            guard let self, case .api(let api) = error, api.knownCode == .notFound else { return }
            close(message: error.snackbarMessage)
        }
    }

    private func delete() {
        let events = self.events
        let id = state.id
        state.isLoading = true
        run { () async throws(DataError) in
            try await events.delete(id: id)
        } onSuccess: { [weak self] in
            self?.state.isLoading = false
            self?.close(message: nil)
        } onError: { [weak self] error in
            self?.state.isLoading = false
            self?.handleWriteError(error)
        }
    }

    private func setReminder(_ option: ReminderOption?) {
        guard let event = state.event, option != state.reminder else { return }
        if let option, option.isForAllDay != event.isAllDay { return }
        let events = self.events
        let id = state.id
        state.isLoading = true
        run { () async throws(DataError) in
            try await events.setReminder(id: id, option)
        } onSuccess: { [weak self] in
            self?.state.isLoading = false
        } onError: { [weak self] error in
            self?.state.isLoading = false
            self?.handleWriteError(error)
        }
    }

    /// 쓰기 실패 (D-111, D-121): 404는 닫고 앞 화면에 공통 오류, 그 밖(403 `NOT_AUTHOR`는 리포지토리가 다시 읽음)은 여기서 안내
    private func handleWriteError(_ error: DataError) {
        if case .api(let api) = error, api.knownCode == .notFound {
            close(message: error.snackbarMessage)
        } else if let message = error.snackbarMessage {
            state.snackbar = SnackbarMessage(message)
        }
    }

    private func close(message: String?) {
        guard !closed else { return }
        closed = true
        effectContinuation.yield(.close(message: message))
    }

    private func run(
        _ work: @escaping @Sendable () async throws(DataError) -> Void,
        onSuccess: @escaping @MainActor () -> Void = {},
        onError: @escaping @MainActor (DataError) -> Void
    ) {
        inFlight += 1
        tasks.append(Task { [weak self] in
            var failure: DataError?
            do throws(DataError) {
                try await work()
            } catch {
                failure = error
            }
            self?.inFlight -= 1
            if let failure { onError(failure) } else { onSuccess() }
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
