import CoreCommon
import DataLocal
import DataRemote
import Domain
import Foundation
import os

/// `AnniversaryRepository` 구현 (FR-ANNIV-04, FR-CAL-01 AC2·AC7). 읽기는 기기 저장소, 다시 불러오기·다음 페이지는 서버 응답을 그대로 넣는다
public final class AnniversaryRepositoryImpl: AnniversaryRepository {
    /// 다가오는·지난 기념일 한 페이지 (API.md 1.1 `size` 1~100)
    static let pageSize = 50

    private let remote: any AnniversaryRemote
    private let store: AnniversaryStore
    private let generation: CacheGeneration
    private let networkMonitor: any NetworkMonitor
    /// 마지막으로 불러온 달. 쓰기 뒤 캘린더에 보일 그 달을 다시 받는다
    private let lastMonth = OSAllocatedUnfairLock<CalendarMonth?>(initialState: nil)

    public init(remote: any AnniversaryRemote, store: AnniversaryStore, generation: CacheGeneration, networkMonitor: any NetworkMonitor) {
        self.remote = remote
        self.store = store
        self.generation = generation
        self.networkMonitor = networkMonitor
    }

    public func observeMonth(_ month: CalendarMonth) -> AsyncStream<[AnniversaryOccurrence]> {
        let range = Self.requestRange(of: month)
        return store.observeMonth(from: range.lowerBound, to: range.upperBound)
    }

    public func refreshMonth(_ month: CalendarMonth) async throws(DataError) {
        let requested = generation.current
        lastMonth.withLock { $0 = month }
        let range = Self.requestRange(of: month)
        let items = try await remote.month(from: range.lowerBound, to: range.upperBound)
        await save(requested) { try await $0.replaceMonth(range: range, with: items) }
    }

    public func observeUpcoming() -> AsyncStream<UpcomingAnniversaries> {
        store.observeUpcoming()
    }

    public func refreshUpcoming() async throws(DataError) {
        let requested = generation.current
        let page = try await remote.upcoming(cursor: nil, size: Self.pageSize)
        await save(requested) { try await $0.saveUpcoming(page.items, nextCursor: page.nextCursor, replacing: true) }
    }

    public func loadMoreUpcoming() async throws(DataError) {
        let requested = generation.current
        guard let cursor = try? await store.upcomingCursor() else { return }
        let page = try await remote.upcoming(cursor: cursor, size: Self.pageSize)
        await save(requested) { try await $0.saveUpcoming(page.items, nextCursor: page.nextCursor, replacing: false) }
    }

    public func observePast() -> AsyncStream<PastAnniversaries> {
        store.observePast()
    }

    public func refreshPast() async throws(DataError) {
        let requested = generation.current
        let page = try await remote.past(cursor: nil, size: Self.pageSize)
        await save(requested) { try await $0.savePast(page.items, totalCount: page.totalCount, nextCursor: page.nextCursor, replacing: true) }
    }

    public func loadMorePast() async throws(DataError) {
        let requested = generation.current
        guard let cursor = try? await store.pastCursor() else { return }
        let page = try await remote.past(cursor: cursor, size: Self.pageSize)
        await save(requested) { try await $0.savePast(page.items, totalCount: page.totalCount, nextCursor: page.nextCursor, replacing: false) }
    }

    // MARK: 쓰기 (FR-ANNIV-03)

    public func create(_ anniversary: NewAnniversary) async throws(DataError) {
        let remote = self.remote
        try await runOnlineWrite(networkMonitor) { () async throws(DataError) in
            try await remote.create(anniversary)
        }
        await refreshAfterWrite()
    }

    public func update(id: String, _ patch: AnniversaryPatch) async throws(DataError) {
        let requested = generation.current
        let remote = self.remote
        do throws(DataError) {
            try await runOnlineWrite(networkMonitor) { () async throws(DataError) in
                try await remote.update(id: id, patch)
            }
        } catch {
            await handle(error, id: id, requested: requested)
            throw error
        }
        await refreshAfterWrite()
    }

    public func delete(id: String) async throws(DataError) {
        let requested = generation.current
        let remote = self.remote
        do throws(DataError) {
            try await runOnlineWrite(networkMonitor) { () async throws(DataError) in
                try await remote.delete(id: id)
            }
        } catch {
            await handle(error, id: id, requested: requested)
            throw error
        }
        await refreshAfterWrite()
    }

    /// 404 `NOT_FOUND`는 기기에서 지우고, 403 `NOT_AUTHOR`는 다시 불러온다 (D-121)
    private func handle(_ error: DataError, id: String, requested: Int) async {
        guard case .api(let api) = error else { return }
        if api.knownCode == .notFound {
            await save(requested) { try await $0.delete(anniversaryId: id) }
        } else if api.knownCode == .notAuthor {
            await refreshAfterWrite()
        }
    }

    /// 쓰기 뒤 다가오는·지난 목록과 마지막으로 본 달을 다시 받는다. 실패는 조용히 (다음 다시 불러오기에서 맞춰진다)
    private func refreshAfterWrite() async {
        try? await refreshUpcoming()
        try? await refreshPast()
        if let month = lastMonth.withLock({ $0 }) {
            try? await refreshMonth(month)
        }
    }

    /// 그 사이 로그아웃·해제로 기기 데이터를 지웠으면 옛 응답을 넣지 않는다
    private func save(_ requested: Int, _ work: (AnniversaryStore) async throws -> Void) async {
        guard generation.current == requested else { return }
        do {
            try await work(store)
        } catch {
            DuriseoLog.database.error("기념일 저장 실패: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// 일정과 같이 그 달 앞뒤 하루 여유 (Q-19 기본값 ②)
    static func requestRange(of month: CalendarMonth) -> ClosedRange<LocalDate> {
        month.firstDay.adding(days: -1)...month.lastDay.adding(days: 1)
    }
}
