import DataLocal
import DataRemote
import Domain
import Foundation
import os
import Testing
@testable import DataRepository

private func memo(_ id: String, pinned: Bool = false, favorite: Bool = false) -> Memo {
    Memo(id: id, title: id, body: nil, authorId: "u", isPinned: pinned, pinnedAt: pinned ? Date(timeIntervalSince1970: 100) : nil, isFavorite: favorite, createdAt: Date(timeIntervalSince1970: 0), updatedAt: Date(timeIntervalSince1970: 0))
}

private final class MemoRemoteFake: MemoRemote {
    /// 키: "보기 커서"("newest -" 등)
    let pages = OSAllocatedUnfairLock<[String: MemoPageResponse]>(initialState: [:])
    let pinnedItems = OSAllocatedUnfairLock<[Memo]>(initialState: [])
    let calls = OSAllocatedUnfairLock<[String]>(initialState: [])
    let writeError = OSAllocatedUnfairLock<DataError?>(initialState: nil)

    func list(view: MemoView, cursor: String?, size: Int) async throws(DataError) -> MemoPageResponse {
        let key = "\(view.rawValue) \(cursor ?? "-")"
        calls.withLock { $0.append("list \(key)") }
        guard let page = pages.withLock({ $0[key] }) else { throw DataError.offline }
        return page
    }

    func pinned() async throws(DataError) -> [Memo] {
        calls.withLock { $0.append("pinned") }
        return pinnedItems.withLock { $0 }
    }

    private func write(_ call: String) throws(DataError) {
        calls.withLock { $0.append(call) }
        if let error = writeError.withLock({ $0 }) { throw error }
    }

    func setPinned(id: String, _ pinned: Bool) async throws(DataError) { try write("pin \(id) \(pinned)") }
    func setFavorite(id: String, _ favorite: Bool) async throws(DataError) { try write("favorite \(id) \(favorite)") }
}

private struct Monitor: NetworkMonitor {
    let isOnlineNow: Bool
    func onlineUpdates() -> AsyncStream<Bool> { AsyncStream { $0.yield(isOnlineNow); $0.finish() } }
}

private func first<T: Sendable>(_ stream: AsyncStream<T>) async -> T? {
    var iterator = stream.makeAsyncIterator()
    return await iterator.next()
}

@Suite("메모 리포지토리 (API.md 3.4)")
struct MemoRepositoryTests {
    private func make(_ remote: MemoRemoteFake, online: Bool = true) throws -> MemoRepositoryImpl {
        MemoRepositoryImpl(remote: remote, store: MemoStore(database: try DuriseoDatabase.inMemory()), generation: CacheGeneration(), networkMonitor: Monitor(isOnlineNow: online))
    }

    @Test("FR-MEMO-01 AC1 첫 페이지는 응답 순서 그대로 개수와 함께 저장한다")
    func firstPage() async throws {
        let remote = MemoRemoteFake()
        remote.pages.withLock { $0["newest -"] = MemoPageResponse(items: [memo("b"), memo("a")], nextCursor: "c1", totalCount: 3, favoriteCount: 1) }
        let repository = try make(remote)
        try await repository.refresh(.newest)
        let page = await first(repository.observe(.newest))
        #expect(page?.items.map(\.id) == ["b", "a"])
        #expect(page?.totalCount == 3)
        #expect(page?.favoriteCount == 1)
        #expect(page?.hasMore == true)
    }

    @Test("FR-MEMO-01 다음 페이지는 저장된 커서로 이어 붙이고 마지막이면 더 받지 않는다")
    func nextPage() async throws {
        let remote = MemoRemoteFake()
        remote.pages.withLock {
            $0["newest -"] = MemoPageResponse(items: [memo("b")], nextCursor: "c1", totalCount: 2, favoriteCount: 0)
            $0["newest c1"] = MemoPageResponse(items: [memo("a")], nextCursor: nil, totalCount: 2, favoriteCount: 0)
        }
        let repository = try make(remote)
        try await repository.refresh(.newest)
        try await repository.loadMore(.newest)
        try await repository.loadMore(.newest)
        #expect(remote.calls.withLock { $0 } == ["list newest -", "list newest c1"])
        let page = await first(repository.observe(.newest))
        #expect(page?.items.map(\.id) == ["b", "a"])
        #expect(page?.hasMore == false)
    }

    @Test("FR-MEMO-01 AC2 보기마다 따로 저장한다")
    func perView() async throws {
        let remote = MemoRemoteFake()
        remote.pages.withLock {
            $0["newest -"] = MemoPageResponse(items: [memo("b"), memo("a")], nextCursor: nil, totalCount: 2, favoriteCount: 1)
            $0["oldest -"] = MemoPageResponse(items: [memo("a"), memo("b")], nextCursor: nil, totalCount: 2, favoriteCount: 1)
        }
        let repository = try make(remote)
        try await repository.refresh(.newest)
        try await repository.refresh(.oldest)
        #expect(await first(repository.observe(.newest))?.items.map(\.id) == ["b", "a"])
        #expect(await first(repository.observe(.oldest))?.items.map(\.id) == ["a", "b"])
        #expect(await first(repository.observe(.favorites))?.items.isEmpty == true)
    }

    @Test("NFR-OFF-01 받지 못하면 저장된 목록을 그대로 둔다")
    func offline() async throws {
        let remote = MemoRemoteFake()
        remote.pages.withLock { $0["newest -"] = MemoPageResponse(items: [memo("a")], nextCursor: nil, totalCount: 1, favoriteCount: 0) }
        let repository = try make(remote)
        try await repository.refresh(.newest)
        remote.pages.withLock { $0 = [:] }
        await #expect(throws: DataError.self) { try await repository.refresh(.newest) }
        #expect(await first(repository.observe(.newest))?.items.map(\.id) == ["a"])
    }

    @Test("FR-MEMO-05 고정 메모는 최근 고정순으로 저장한다")
    func pinned() async throws {
        let remote = MemoRemoteFake()
        remote.pinnedItems.withLock { $0 = [memo("p2", pinned: true), memo("p1", pinned: true)] }
        let repository = try make(remote)
        try await repository.refreshPinned()
        #expect(await first(repository.observePinned())?.map(\.id) == ["p2", "p1"])
    }

    @Test("FR-MEMO-05 고정하면 그 보기의 첫 페이지와 고정 메모를 다시 받는다")
    func pinRefreshes() async throws {
        let remote = MemoRemoteFake()
        remote.pages.withLock { $0["oldest -"] = MemoPageResponse(items: [], nextCursor: nil, totalCount: 0, favoriteCount: 0) }
        let repository = try make(remote)
        try await repository.setPinned(id: "a", true, refreshing: .oldest)
        #expect(remote.calls.withLock { $0 } == ["pin a true", "list oldest -", "pinned"])
    }

    @Test("FR-MEMO-06 즐겨찾기도 같은 방식으로 다시 받는다")
    func favoriteRefreshes() async throws {
        let remote = MemoRemoteFake()
        remote.pages.withLock { $0["favorites -"] = MemoPageResponse(items: [], nextCursor: nil, totalCount: 0, favoriteCount: 0) }
        let repository = try make(remote)
        try await repository.setFavorite(id: "a", false, refreshing: .favorites)
        #expect(remote.calls.withLock { $0 } == ["favorite a false", "list favorites -", "pinned"])
    }

    @Test("NFR-OFF-02 오프라인이면 고정·즐겨찾기를 보내지 않는다")
    func writeOffline() async throws {
        let remote = MemoRemoteFake()
        let repository = try make(remote, online: false)
        await #expect(throws: DataError.offline) { try await repository.setPinned(id: "a", true, refreshing: .newest) }
        #expect(remote.calls.withLock { $0 }.isEmpty)
    }

    @Test("D-121 서버에 없는 메모는 모든 보기와 고정 메모에서 지우고 개수를 줄인다")
    func notFoundDeletesLocal() async throws {
        let remote = MemoRemoteFake()
        remote.pages.withLock {
            $0["newest -"] = MemoPageResponse(items: [memo("gone", favorite: true), memo("kept")], nextCursor: nil, totalCount: 2, favoriteCount: 1)
            $0["favorites -"] = MemoPageResponse(items: [memo("gone", favorite: true)], nextCursor: nil, totalCount: 1, favoriteCount: 1)
        }
        remote.pinnedItems.withLock { $0 = [memo("gone", pinned: true)] }
        let repository = try make(remote)
        try await repository.refresh(.newest)
        try await repository.refresh(.favorites)
        try await repository.refreshPinned()
        remote.writeError.withLock { $0 = .api(ApiError(code: "NOT_FOUND")) }
        await #expect(throws: DataError.self) { try await repository.setFavorite(id: "gone", false, refreshing: .newest) }
        let newest = await first(repository.observe(.newest))
        #expect(newest?.items.map(\.id) == ["kept"])
        #expect(newest?.totalCount == 1)
        #expect(newest?.favoriteCount == 0)
        #expect(await first(repository.observe(.favorites))?.items.isEmpty == true)
        #expect(await first(repository.observePinned())?.isEmpty == true)
    }
}
