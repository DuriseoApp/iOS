import CoreCommon
import DataLocal
import DataRemote
import Domain
import Foundation

/// 알림 목록 리포지토리 (API.md 3.5, FR-NOTI-05). 화면은 기기 저장소만 구독하고, 응답은 그 사이 로그아웃·해제로 세대가 바뀌었으면 버린다
public final class NotificationRepositoryImpl: NotificationRepository {
    /// 한 번에 받는 개수 (API.md 1.1 `size` 기본 20)
    static let pageSize = 20

    private let remote: any NotificationRemote
    private let store: NotificationStore
    private let generation: CacheGeneration
    private let networkMonitor: any NetworkMonitor
    private let clock: any AppClock

    public init(remote: any NotificationRemote, store: NotificationStore, generation: CacheGeneration, networkMonitor: any NetworkMonitor, clock: any AppClock) {
        self.remote = remote
        self.store = store
        self.generation = generation
        self.networkMonitor = networkMonitor
        self.clock = clock
    }

    private var cutoff: Date { NotificationRules.cutoff(now: clock.now) }

    public func observe() -> AsyncStream<NotificationPage> {
        store.observe(after: cutoff)
    }

    public func refresh() async throws(DataError) {
        let requested = generation.current
        await save(requested) { [cutoff] in try await $0.prune(before: cutoff) }
        let page = try await remote.list(cursor: nil, size: Self.pageSize)
        await save(requested) { try await $0.save(page.items, nextCursor: page.nextCursor, replacing: true) }
    }

    public func loadMore() async throws(DataError) {
        let requested = generation.current
        guard let cursor = try? await store.cursor() else { return }
        let page = try await remote.list(cursor: cursor, size: Self.pageSize)
        await save(requested) { try await $0.save(page.items, nextCursor: page.nextCursor, replacing: false) }
    }

    public func observeUnreadCount() -> AsyncStream<Int> {
        store.observeUnreadCount(after: cutoff)
    }

    /// 온라인이면 서버 개수, 오프라인이거나 받지 못하면 기기에 저장된 30일 안의 안 읽은 개수 (FR-NOTI-05 AC7, D-141)
    public func refreshUnreadCount() async {
        let requested = generation.current
        await save(requested) { [cutoff] in try await $0.prune(before: cutoff) }
        guard networkMonitor.isOnlineNow else {
            await save(requested) { try await $0.setServerUnreadCount(nil) }
            return
        }
        do throws(DataError) {
            let count = try await remote.unreadCount()
            await save(requested) { try await $0.setServerUnreadCount(count) }
        } catch {
            await save(requested) { try await $0.setServerUnreadCount(nil) }
        }
    }

    /// 기기 먼저 읽음, 그 뒤 온라인이면 `PUT`. 실패는 조용히, 다음 조회에서 서버 값으로 바로잡힌다 (D-127)
    public func markRead(id: String) async {
        let requested = generation.current
        await save(requested) { try await $0.markRead(id: id) }
        guard networkMonitor.isOnlineNow else { return }
        try? await remote.markRead(id: id)
    }

    private func save(_ requested: Int, _ work: (NotificationStore) async throws -> Void) async {
        guard generation.current == requested else { return }
        do {
            try await work(store)
        } catch {
            DuriseoLog.database.error("알림 저장 실패: \(error.localizedDescription, privacy: .public)")
        }
    }
}
