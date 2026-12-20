import CoreCommon
import DataLocal
import DataRemote
import Domain
import Foundation
import os

/// 메모 리포지토리 (API.md 3.4). 화면은 기기 저장소만 구독하고, 응답은 그 사이 로그아웃·해제로 세대가 바뀌었으면 버린다
public final class MemoRepositoryImpl: MemoRepository {
    /// 한 번에 받는 개수 (API.md 1.1 `size` 기본 20)
    static let pageSize = 20

    private let remote: any MemoRemote
    private let store: MemoStore
    private let generation: CacheGeneration
    private let networkMonitor: any NetworkMonitor
    /// 마지막으로 불러온 보기. 쓰기 뒤 이 보기의 첫 페이지를 다시 받는다 (API.md 3.4 "앱 동작")
    private let lastView = OSAllocatedUnfairLock<MemoView>(initialState: .newest)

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
        lastView.withLock { $0 = view }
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

    // MARK: 상세

    public func observeDetail(id: String) -> AsyncStream<Memo?> {
        store.observeDetail(id: id)
    }

    public func refreshDetail(id: String) async throws(DataError) {
        let requested = generation.current
        do throws(DataError) {
            let memo = try await remote.detail(id: id)
            await save(requested) { try await $0.saveDetail(memo) }
        } catch {
            if case .api(let api) = error, api.knownCode == .notFound {
                await save(requested) { try await $0.delete(memoId: id) }
            }
            throw error
        }
    }

    // MARK: 고정·즐겨찾기 (FR-MEMO-05·06)

    public func setPinned(id: String, _ pinned: Bool) async throws(DataError) {
        let remote = self.remote
        try await write(id: id) { () async throws(DataError) in
            try await remote.setPinned(id: id, pinned)
        }
        await refetchStoredDetail(id: id)
    }

    public func setFavorite(id: String, _ favorite: Bool) async throws(DataError) {
        let remote = self.remote
        try await write(id: id) { () async throws(DataError) in
            try await remote.setFavorite(id: id, favorite)
        }
        await refetchStoredDetail(id: id)
    }

    /// 204 뒤 상세를 저장해 둔 메모만 다시 받는다 (D-160). 실패는 조용히
    private func refetchStoredDetail(id: String) async {
        guard (try? await store.hasDetail(id: id)) == true else { return }
        try? await refreshDetail(id: id)
    }

    // MARK: 작성·수정·삭제 (FR-MEMO-02·03)

    public func create(_ memo: NewMemo) async throws(DataError) {
        let remote = self.remote
        try await write(id: nil) { () async throws(DataError) in
            _ = try await remote.create(memo)
        }
    }

    public func update(id: String, _ patch: MemoPatch) async throws(DataError) {
        let requested = generation.current
        let remote = self.remote
        let updated = OSAllocatedUnfairLock<Memo?>(initialState: nil)
        try await write(id: id) { () async throws(DataError) in
            let memo = try await remote.update(id: id, patch)
            updated.withLock { $0 = memo }
        }
        if let memo = updated.withLock({ $0 }) {
            await save(requested) { try await $0.saveDetail(memo) }
        }
    }

    public func delete(id: String) async throws(DataError) {
        let requested = generation.current
        let remote = self.remote
        try await write(id: id, beforeRefresh: { [weak self] in
            await self?.save(requested) { try await $0.delete(memoId: id) }
        }) { () async throws(DataError) in
            try await remote.delete(id: id)
        }
    }

    /// 온라인에서만 쓴다. 성공하면 마지막으로 불러온 보기의 첫 페이지와 고정 메모를 다시 받는다(실패는 조용히).
    /// 404면 기기의 그 메모를 지우고, 403 `NOT_AUTHOR`면 상세를 다시 받는다 (D-121)
    private func write(
        id: String?,
        beforeRefresh: @Sendable () async -> Void = {},
        _ work: @escaping @Sendable () async throws(DataError) -> Void
    ) async throws(DataError) {
        let requested = generation.current
        do throws(DataError) {
            try await runOnlineWrite(networkMonitor, work)
        } catch {
            if let id, case .api(let api) = error {
                if api.knownCode == .notFound {
                    await save(requested) { try await $0.delete(memoId: id) }
                } else if api.knownCode == .notAuthor {
                    try? await refreshDetail(id: id)
                }
            }
            throw error
        }
        await beforeRefresh()
        try? await refresh(lastView.withLock { $0 })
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
