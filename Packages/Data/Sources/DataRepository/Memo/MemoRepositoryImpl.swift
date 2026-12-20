import CoreCommon
import DataLocal
import DataRemote
import Domain
import Foundation

/// 메모 리포지토리 (API.md 3.4). 화면은 기기 저장소만 구독하고, 응답은 그 사이 로그아웃·해제로 세대가 바뀌었으면 버린다
public final class MemoRepositoryImpl: MemoRepository {
    /// 한 번에 받는 개수 (API.md 1.1 `size` 기본 20)
    static let pageSize = 20

    private let remote: any MemoRemote
    private let store: MemoStore
    private let generation: CacheGeneration
    private let networkMonitor: any NetworkMonitor

    public init(remote: any MemoRemote, store: MemoStore, generation: CacheGeneration, networkMonitor: any NetworkMonitor) {
        self.remote = remote
        self.store = store
        self.generation = generation
        self.networkMonitor = networkMonitor
    }

    // MARK: 읽기

    public func observe(_ view: MemoView) -> AsyncStream<MemoPage> {
        store.observe(view)
    }

    public func refresh(_ view: MemoView) async throws(DataError) {
        let requested = generation.current
        let page = try await remote.list(view: view, cursor: nil, size: Self.pageSize)
        await save(requested) {
            try await $0.saveList(view, items: page.items, nextCursor: page.nextCursor, totalCount: page.totalCount, favoriteCount: page.favoriteCount, replacing: true)
        }
    }

    public func loadMore(_ view: MemoView) async throws(DataError) {
        let requested = generation.current
        guard let cursor = try? await store.cursor(view) else { return }
        let page = try await remote.list(view: view, cursor: cursor, size: Self.pageSize)
        await save(requested) {
            try await $0.saveList(view, items: page.items, nextCursor: page.nextCursor, totalCount: page.totalCount, favoriteCount: page.favoriteCount, replacing: false)
        }
    }

    public func observePinned() -> AsyncStream<[Memo]> {
        store.observePinned()
    }

    public func refreshPinned() async throws(DataError) {
        let requested = generation.current
        let items = try await remote.pinned()
        await save(requested) { try await $0.savePinned(items) }
    }

    // MARK: 고정·즐겨찾기 (FR-MEMO-05·06)

    public func setPinned(id: String, _ pinned: Bool, refreshing view: MemoView) async throws(DataError) {
        let remote = self.remote
        try await write(id: id, refreshing: view) { () async throws(DataError) in
            try await remote.setPinned(id: id, pinned)
        }
    }

    public func setFavorite(id: String, _ favorite: Bool, refreshing view: MemoView) async throws(DataError) {
        let remote = self.remote
        try await write(id: id, refreshing: view) { () async throws(DataError) in
            try await remote.setFavorite(id: id, favorite)
        }
    }

    /// 온라인에서만 쓴다. 성공하면 그 보기의 첫 페이지와 고정 메모를 다시 받는다(실패는 조용히). 404면 기기의 그 메모를 지운다 (D-121)
    private func write(id: String, refreshing view: MemoView, _ work: @escaping @Sendable () async throws(DataError) -> Void) async throws(DataError) {
        let requested = generation.current
        do throws(DataError) {
            try await runOnlineWrite(networkMonitor, work)
        } catch {
            if case .api(let api) = error, api.knownCode == .notFound {
                await save(requested) { try await $0.delete(memoId: id) }
            }
            throw error
        }
        try? await refresh(view)
        try? await refreshPinned()
    }

    private func save(_ requested: Int, _ work: (MemoStore) async throws -> Void) async {
        guard generation.current == requested else { return }
        do {
            try await work(store)
        } catch {
            DuriseoLog.database.error("메모 저장 실패: \(error.localizedDescription, privacy: .public)")
        }
    }
}
