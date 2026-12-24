import DataLocal
import DataRemote
import Domain
import Foundation
import os
import Testing
@testable import DataRepository

/// 2026-10-12 06:00 UTC
private let now = Date(timeIntervalSince1970: 1_791_784_800)

private func notification(_ id: String, read: Bool = false, daysAgo: Double = 1) -> AppNotification {
    AppNotification(id: id, type: "EVENT_REMINDER", title: id, body: nil, targetType: "EVENT", targetId: "e", read: read, createdAt: now.addingTimeInterval(-daysAgo * 86_400))
}

private final class NotificationRemoteFake: NotificationRemote {
    let pages = OSAllocatedUnfairLock<[String: PageResponse<AppNotification>]>(initialState: [:])
    let count = OSAllocatedUnfairLock<Int?>(initialState: nil)
    let calls = OSAllocatedUnfairLock<[String]>(initialState: [])

    func list(cursor: String?, size: Int) async throws(DataError) -> PageResponse<AppNotification> {
        calls.withLock { $0.append("list \(cursor ?? "-")") }
        guard let page = pages.withLock({ $0[cursor ?? "-"] }) else { throw DataError.offline }
        return page
    }

    func unreadCount() async throws(DataError) -> Int {
        calls.withLock { $0.append("count") }
        guard let count = count.withLock({ $0 }) else { throw DataError.offline }
        return count
    }

    func markRead(id: String) async throws(DataError) {
        calls.withLock { $0.append("read \(id)") }
        throw DataError.offline
    }
}

private struct Monitor: NetworkMonitor {
    let isOnlineNow: Bool
    func onlineUpdates() -> AsyncStream<Bool> { AsyncStream { $0.yield(isOnlineNow); $0.finish() } }
}

private struct Clock: AppClock {
    let now: Date
}

private func page(_ items: [AppNotification], next: String? = nil) -> PageResponse<AppNotification> {
    PageResponse(items: items, nextCursor: next)
}

private func first<T: Sendable>(_ stream: AsyncStream<T>) async -> T? {
    var iterator = stream.makeAsyncIterator()
    return await iterator.next()
}

@Suite("알림 리포지토리 (API.md 3.5, FR-NOTI-05)")
struct NotificationRepositoryTests {
    private func make(_ remote: NotificationRemoteFake, online: Bool = true) throws -> NotificationRepositoryImpl {
        NotificationRepositoryImpl(remote: remote, store: NotificationStore(database: try DuriseoDatabase.inMemory()), generation: CacheGeneration(), networkMonitor: Monitor(isOnlineNow: online), clock: Clock(now: now))
    }

    @Test("FR-NOTI-05 AC2 첫 페이지는 응답 순서 그대로 저장한다")
    func firstPage() async throws {
        let remote = NotificationRemoteFake()
        remote.pages.withLock { $0["-"] = page([notification("b"), notification("a")], next: "c1") }
        let repository = try make(remote)
        try await repository.refresh()
        let stored = await first(repository.observe())
        #expect(stored?.items.map(\.id) == ["b", "a"])
        #expect(stored?.hasMore == true)
    }

    @Test("FR-NOTI-05 다음 페이지는 이어 붙이고 마지막이면 더 받지 않는다")
    func nextPage() async throws {
        let remote = NotificationRemoteFake()
        remote.pages.withLock {
            $0["-"] = page([notification("b")], next: "c1")
            $0["c1"] = page([notification("a")])
        }
        let repository = try make(remote)
        try await repository.refresh()
        try await repository.loadMore()
        try await repository.loadMore()
        #expect(remote.calls.withLock { $0 } == ["list -", "list c1"])
        #expect(await first(repository.observe())?.items.map(\.id) == ["b", "a"])
    }

    @Test("NFR-OFF-01 받지 못하면 저장된 목록을 그대로 둔다")
    func offline() async throws {
        let remote = NotificationRemoteFake()
        remote.pages.withLock { $0["-"] = page([notification("a")]) }
        let repository = try make(remote)
        try await repository.refresh()
        remote.pages.withLock { $0 = [:] }
        await #expect(throws: DataError.self) { try await repository.refresh() }
        #expect(await first(repository.observe())?.items.map(\.id) == ["a"])
    }

    @Test("D-141 30일 지난 알림은 목록과 기기 개수에서 빠지고 지워진다")
    func prunesOld() async throws {
        let remote = NotificationRemoteFake()
        remote.pages.withLock { $0["-"] = page([notification("new"), notification("old", daysAgo: 31)]) }
        let repository = try make(remote, online: false)
        try await repository.refresh()
        #expect(await first(repository.observe())?.items.map(\.id) == ["new"])
        await repository.refreshUnreadCount()
        #expect(await first(repository.observeUnreadCount()) == 1)
    }

    @Test("FR-NOTI-05 AC7 온라인이면 서버가 알려준 안 읽은 개수")
    func unreadOnline() async throws {
        let remote = NotificationRemoteFake()
        remote.count.withLock { $0 = 5 }
        let repository = try make(remote)
        await repository.refreshUnreadCount()
        #expect(await first(repository.observeUnreadCount()) == 5)
    }

    @Test("FR-NOTI-05 AC7 오프라인이거나 받지 못하면 기기의 안 읽은 개수")
    func unreadOffline() async throws {
        let remote = NotificationRemoteFake()
        remote.pages.withLock { $0["-"] = page([notification("a"), notification("b", read: true), notification("c")]) }
        remote.count.withLock { $0 = 9 }
        let repository = try make(remote)
        try await repository.refresh()
        await repository.refreshUnreadCount()
        #expect(await first(repository.observeUnreadCount()) == 9)
        remote.count.withLock { $0 = nil }
        await repository.refreshUnreadCount()
        #expect(await first(repository.observeUnreadCount()) == 2)
    }

    @Test("FR-NOTI-05 AC6 D-127 읽음은 기기를 먼저 바꾸고 서버 개수도 줄인다. 요청 실패는 조용히")
    func markReadLocalFirst() async throws {
        let remote = NotificationRemoteFake()
        remote.pages.withLock { $0["-"] = page([notification("a"), notification("b")]) }
        remote.count.withLock { $0 = 2 }
        let repository = try make(remote)
        try await repository.refresh()
        await repository.refreshUnreadCount()
        await repository.markRead(id: "a")
        #expect(await first(repository.observe())?.items.map(\.read) == [true, false])
        #expect(await first(repository.observeUnreadCount()) == 1)
        #expect(remote.calls.withLock { $0 }.last == "read a")
        await repository.markRead(id: "a")
        #expect(await first(repository.observeUnreadCount()) == 1)
    }

    @Test("D-127 오프라인이면 읽음 요청을 보내지 않고 기기만 바꾼다")
    func markReadOffline() async throws {
        let remote = NotificationRemoteFake()
        remote.pages.withLock { $0["-"] = page([notification("a")]) }
        let repository = try make(remote, online: false)
        try await repository.refresh()
        await repository.markRead(id: "a")
        #expect(!remote.calls.withLock { $0 }.contains("read a"))
        #expect(await first(repository.observe())?.items.first?.read == true)
    }
}
