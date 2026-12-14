import DataLocal
import DataRemote
import Domain
import Foundation
import os
import Testing
@testable import DataRepository

private func day(_ y: Int, _ m: Int, _ d: Int) -> LocalDate { LocalDate(year: y, month: m, day: d)! }

private func occurrence(_ name: String, _ date: LocalDate, auto: Bool = false) -> AnniversaryOccurrence {
    AnniversaryOccurrence(anniversaryId: auto ? nil : name, kind: auto ? .auto : .custom, name: name, date: date, daysLeft: 0, repeatsYearly: false, authorId: auto ? nil : "u")
}

private final class AnniversaryRemoteFake: AnniversaryRemote {
    let monthResult = OSAllocatedUnfairLock<Result<[AnniversaryOccurrence], DataError>>(initialState: .success([]))
    let upcomingPages = OSAllocatedUnfairLock<[String: PageResponse<AnniversaryOccurrence>]>(initialState: [:])
    let pastPages = OSAllocatedUnfairLock<[String: CountedPageResponse<PastAnniversary>]>(initialState: [:])
    let calls = OSAllocatedUnfairLock<[String]>(initialState: [])
    let writeError = OSAllocatedUnfairLock<DataError?>(initialState: nil)

    func month(from: LocalDate, to: LocalDate) async throws(DataError) -> [AnniversaryOccurrence] {
        calls.withLock { $0.append("month \(from.isoString) \(to.isoString)") }
        return try monthResult.withLock { $0 }.get()
    }

    func upcoming(cursor: String?, size: Int) async throws(DataError) -> PageResponse<AnniversaryOccurrence> {
        calls.withLock { $0.append("upcoming \(cursor ?? "-")") }
        guard let page = upcomingPages.withLock({ $0[cursor ?? "-"] }) else { throw DataError.offline }
        return page
    }

    func past(cursor: String?, size: Int) async throws(DataError) -> CountedPageResponse<PastAnniversary> {
        calls.withLock { $0.append("past \(cursor ?? "-")") }
        guard let page = pastPages.withLock({ $0[cursor ?? "-"] }) else { throw DataError.offline }
        return page
    }

    private func write(_ call: String) throws(DataError) {
        calls.withLock { $0.append(call) }
        if let error = writeError.withLock({ $0 }) { throw error }
    }

    func create(_ anniversary: NewAnniversary) async throws(DataError) { try write("create \(anniversary.name)") }
    func update(id: String, _ patch: AnniversaryPatch) async throws(DataError) { try write("update \(id)") }
    func delete(id: String) async throws(DataError) { try write("delete \(id)") }
}

private struct Monitor: NetworkMonitor {
    let isOnlineNow: Bool
    func onlineUpdates() -> AsyncStream<Bool> { AsyncStream { $0.yield(isOnlineNow); $0.finish() } }
}

private func first<T: Sendable>(_ stream: AsyncStream<T>) async -> T? {
    var iterator = stream.makeAsyncIterator()
    return await iterator.next()
}

private func decodePage<T: Decodable>(_ json: String) -> T {
    try! JSONDecoder().decode(T.self, from: Data(json.utf8))
}

@Suite("기념일 리포지토리 (FR-ANNIV-04, FR-CAL-01 AC2)")
struct AnniversaryRepositoryTests {
    private let october = CalendarMonth(year: 2026, month: 10)!

    private func make(_ remote: AnniversaryRemoteFake, online: Bool = true) throws -> AnniversaryRepositoryImpl {
        AnniversaryRepositoryImpl(remote: remote, store: AnniversaryStore(database: try DuriseoDatabase.inMemory()), generation: CacheGeneration(), networkMonitor: Monitor(isOnlineNow: online))
    }

    @Test("Q-19 그 달을 앞뒤 하루 여유로 요청하고 저장한다")
    func month() async throws {
        let remote = AnniversaryRemoteFake()
        remote.monthResult.withLock { $0 = .success([occurrence("200일", day(2026, 10, 23), auto: true)]) }
        let repository = try make(remote)
        try await repository.refreshMonth(october)
        #expect(remote.calls.withLock { $0 } == ["month 2026-09-30 2026-11-01"])
        #expect(await first(repository.observeMonth(october))?.map(\.name) == ["200일"])
    }

    @Test("FR-ANNIV-04 AC5 Q-15 같은 날 순서는 서버 응답 순서 그대로다")
    func keepsOrder() async throws {
        let remote = AnniversaryRemoteFake()
        remote.monthResult.withLock { $0 = .success([occurrence("100일", day(2026, 10, 3), auto: true), occurrence("1주년", day(2026, 10, 3), auto: true), occurrence("가", day(2026, 10, 3))]) }
        let repository = try make(remote)
        try await repository.refreshMonth(october)
        #expect(await first(repository.observeMonth(october))?.map(\.name) == ["100일", "1주년", "가"])
    }

    @Test("NFR-SYNC-02 다시 불러오면 그 달의 지워진 기념일이 사라진다")
    func replaceMonth() async throws {
        let remote = AnniversaryRemoteFake()
        let repository = try make(remote)
        remote.monthResult.withLock { $0 = .success([occurrence("gone", day(2026, 10, 3)), occurrence("kept", day(2026, 10, 9))]) }
        try await repository.refreshMonth(october)
        remote.monthResult.withLock { $0 = .success([occurrence("kept", day(2026, 10, 9))]) }
        try await repository.refreshMonth(october)
        #expect(await first(repository.observeMonth(october))?.map(\.name) == ["kept"])
    }

    @Test("FR-ANNIV-04 AC1 다가오는 기념일 첫 페이지는 바꾸고 다음 페이지는 이어 붙인다")
    func upcoming() async throws {
        let remote = AnniversaryRemoteFake()
        remote.upcomingPages.withLock {
            $0["-"] = decodePage(#"{"items":[{"anniversaryId":null,"kind":"AUTO","name":"200일","date":"2026-10-23","daysLeft":11,"repeatsYearly":false,"authorId":null}],"nextCursor":"c1"}"#)
            $0["c1"] = decodePage(#"{"items":[{"anniversaryId":null,"kind":"AUTO","name":"1주년","date":"2027-04-07","daysLeft":177,"repeatsYearly":false,"authorId":null}],"nextCursor":null}"#)
        }
        let repository = try make(remote)
        try await repository.refreshUpcoming()
        var value = await first(repository.observeUpcoming())
        #expect(value?.items.map(\.name) == ["200일"])
        #expect(value?.hasMore == true)
        try await repository.loadMoreUpcoming()
        value = await first(repository.observeUpcoming())
        #expect(value?.items.map(\.name) == ["200일", "1주년"])
        #expect(value?.hasMore == false)
        try await repository.loadMoreUpcoming()
        #expect(remote.calls.withLock { $0 } == ["upcoming -", "upcoming c1"])
        try await repository.refreshUpcoming()
        #expect(await first(repository.observeUpcoming())?.items.map(\.name) == ["200일"])
    }

    @Test("FR-ANNIV-04 AC3 지난 기념일은 totalCount를 저장한다")
    func past() async throws {
        let remote = AnniversaryRemoteFake()
        remote.pastPages.withLock {
            $0["-"] = decodePage(#"{"items":[{"anniversaryId":"p1","name":"제주","date":"2026-08-01","authorId":"u2"}],"nextCursor":null,"totalCount":1}"#)
        }
        let repository = try make(remote)
        #expect(await first(repository.observePast())?.totalCount == 0)
        try await repository.refreshPast()
        let value = await first(repository.observePast())
        #expect(value?.totalCount == 1)
        #expect(value?.items.map(\.name) == ["제주"])
    }

    @Test("NFR-OFF-01 실패하면 저장된 목록을 그대로 둔다")
    func offline() async throws {
        let remote = AnniversaryRemoteFake()
        remote.upcomingPages.withLock {
            $0["-"] = decodePage(#"{"items":[{"anniversaryId":null,"kind":"AUTO","name":"200일","date":"2026-10-23","daysLeft":11,"repeatsYearly":false,"authorId":null}],"nextCursor":null}"#)
        }
        let repository = try make(remote)
        try await repository.refreshUpcoming()
        remote.upcomingPages.withLock { $0 = [:] }
        await #expect(throws: DataError.offline) { try await repository.refreshUpcoming() }
        #expect(await first(repository.observeUpcoming())?.items.map(\.name) == ["200일"])
    }

    private func stubLists(_ remote: AnniversaryRemoteFake) {
        remote.upcomingPages.withLock {
            $0["-"] = decodePage(#"{"items":[{"anniversaryId":"a1","kind":"CUSTOM","name":"생일","date":"2026-11-20","daysLeft":39,"repeatsYearly":true,"authorId":"u"}],"nextCursor":null}"#)
        }
        remote.pastPages.withLock {
            $0["-"] = decodePage(#"{"items":[{"anniversaryId":"a1","name":"생일","date":"2026-08-01","authorId":"u"},{"anniversaryId":"p2","name":"영화","date":"2026-06-14","authorId":"u"}],"nextCursor":null,"totalCount":2}"#)
        }
    }

    @Test("FR-ANNIV-03 AC1 만들면 다가오는·지난 목록과 마지막으로 본 달을 다시 받는다")
    func createRefreshes() async throws {
        let remote = AnniversaryRemoteFake()
        stubLists(remote)
        let repository = try make(remote)
        try await repository.refreshMonth(october)
        remote.calls.withLock { $0 = [] }
        try await repository.create(NewAnniversary(name: "생일", date: day(2026, 11, 20), repeatsYearly: true))
        #expect(remote.calls.withLock { $0 } == ["create 생일", "upcoming -", "past -", "month 2026-09-30 2026-11-01"])
        #expect(await first(repository.observeUpcoming())?.items.map(\.name) == ["생일"])
    }

    @Test("FR-ANNIV-03 고치거나 지워도 다시 받는다")
    func updateRefreshes() async throws {
        let remote = AnniversaryRemoteFake()
        stubLists(remote)
        let repository = try make(remote)
        try await repository.update(id: "a1", AnniversaryPatch(name: "새 이름"))
        try await repository.delete(id: "a1")
        #expect(remote.calls.withLock { $0 } == ["update a1", "upcoming -", "past -", "delete a1", "upcoming -", "past -"])
    }

    @Test("NFR-OFF-02 오프라인이면 쓰지 않는다")
    func writeOffline() async throws {
        let remote = AnniversaryRemoteFake()
        let repository = try make(remote, online: false)
        await #expect(throws: DataError.offline) { try await repository.create(NewAnniversary(name: "가", date: day(2026, 11, 20), repeatsYearly: true)) }
        #expect(remote.calls.withLock { $0 }.isEmpty)
    }

    @Test("FR-ANNIV-03 AC5 D-121 서버에 없으면 기기의 그 기념일을 지운다")
    func notFoundDeletesLocal() async throws {
        let remote = AnniversaryRemoteFake()
        stubLists(remote)
        remote.monthResult.withLock { $0 = .success([occurrence("a1", day(2026, 10, 3)), occurrence("kept", day(2026, 10, 9))]) }
        let repository = try make(remote)
        try await repository.refreshMonth(october)
        try await repository.refreshUpcoming()
        try await repository.refreshPast()
        remote.writeError.withLock { $0 = .api(ApiError(code: "NOT_FOUND")) }
        await #expect(throws: DataError.self) { try await repository.delete(id: "a1") }
        #expect(await first(repository.observeMonth(october))?.map(\.name) == ["kept"])
        #expect(await first(repository.observeUpcoming())?.items.isEmpty == true)
        let past = await first(repository.observePast())
        #expect(past?.items.map(\.anniversaryId) == ["p2"])
        #expect(past?.totalCount == 1)
    }

    @Test("FR-ANNIV-03 AC5 D-121 작성자가 아니면 다시 불러온다")
    func notAuthorRefreshes() async throws {
        let remote = AnniversaryRemoteFake()
        stubLists(remote)
        let repository = try make(remote)
        remote.writeError.withLock { $0 = .api(ApiError(code: "NOT_AUTHOR")) }
        await #expect(throws: DataError.self) { try await repository.update(id: "a1", AnniversaryPatch(name: "x")) }
        #expect(remote.calls.withLock { $0 } == ["update a1", "upcoming -", "past -"])
    }
}
