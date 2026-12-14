import DataLocal
import DataRemote
import Domain
import Foundation
import os
import Testing
@testable import DataRepository

private func day(_ y: Int, _ m: Int, _ d: Int) -> LocalDate { LocalDate(year: y, month: m, day: d)! }

private func allDay(_ id: String, _ start: LocalDate, _ end: LocalDate) -> Event {
    Event(id: id, title: id, note: nil, timing: .allDay(start: start, end: end), isTogether: false, authorId: "u", updatedBy: nil, reminder: nil, createdAt: Date(timeIntervalSince1970: 0), updatedAt: Date(timeIntervalSince1970: 0))
}

private final class EventRemoteFake: EventRemote {
    let result = OSAllocatedUnfairLock<Result<[Event], DataError>>(initialState: .success([]))
    let ranges = OSAllocatedUnfairLock<[ClosedRange<LocalDate>]>(initialState: [])
    let onCall = OSAllocatedUnfairLock<(@Sendable () -> Void)?>(initialState: nil)
    /// 쓰기·상세 호출 기록과 응답
    let calls = OSAllocatedUnfairLock<[String]>(initialState: [])
    let single = OSAllocatedUnfairLock<[String: Result<Event, DataError>]>(initialState: [:])
    let voidErrors = OSAllocatedUnfairLock<[String: DataError]>(initialState: [:])

    func events(from: LocalDate, to: LocalDate) async throws(DataError) -> [Event] {
        ranges.withLock { $0.append(from...to) }
        onCall.withLock { $0 }?()
        return try result.withLock { $0 }.get()
    }

    private func answer(_ call: String, key: String) throws(DataError) -> Event {
        calls.withLock { $0.append(call) }
        guard let value = single.withLock({ $0[key] }) else { throw DataError.api(.internalError()) }
        return try value.get()
    }

    private func answerVoid(_ call: String, key: String) throws(DataError) {
        calls.withLock { $0.append(call) }
        if let error = voidErrors.withLock({ $0[key] }) { throw error }
    }

    func event(id: String) async throws(DataError) -> Event { try answer("get \(id)", key: "get") }
    func create(_ event: NewEvent) async throws(DataError) -> Event { try answer("create \(event.title)", key: "create") }
    func update(id: String, _ patch: EventPatch) async throws(DataError) -> Event { try answer("update \(id)", key: "update") }
    func delete(id: String) async throws(DataError) { try answerVoid("delete \(id)", key: "delete") }
    func putReminder(id: String, option: ReminderOption) async throws(DataError) -> Event { try answer("put \(id) \(option.rawValue)", key: "put") }
    func deleteReminder(id: String) async throws(DataError) { try answerVoid("unremind \(id)", key: "unremind") }
}

private struct Monitor: NetworkMonitor {
    let isOnlineNow: Bool
    func onlineUpdates() -> AsyncStream<Bool> { AsyncStream { $0.yield(isOnlineNow); $0.finish() } }
}

private func apiError(_ code: String) -> DataError {
    .api(ApiError(code: code))
}

private func first<T: Sendable>(_ stream: AsyncStream<T>) async -> T? {
    var iterator = stream.makeAsyncIterator()
    return await iterator.next()
}

@Suite("일정 리포지토리 (FR-CAL-01 AC7, NFR-SYNC-02, Q-19)")
struct EventRepositoryTests {
    private let october = CalendarMonth(year: 2026, month: 10)!

    @Test("Q-19 그 달을 앞뒤 하루 여유로 요청하고 받은 일정을 저장한다")
    func refresh() async throws {
        let remote = EventRemoteFake()
        remote.result.withLock { $0 = .success([allDay("e1", day(2026, 10, 17), day(2026, 10, 17))]) }
        let repository = EventRepositoryImpl(remote: remote, store: EventStore(database: try DuriseoDatabase.inMemory()), generation: CacheGeneration(), networkMonitor: Monitor(isOnlineNow: true))
        try await repository.refreshMonth(october)
        #expect(remote.ranges.withLock { $0 } == [day(2026, 9, 30)...day(2026, 11, 1)])
        #expect(await first(repository.observeMonth(october))?.map(\.id) == ["e1"])
    }

    @Test("NFR-SYNC-02 다시 불러오면 서버에서 지워진 일정이 기기에서도 사라진다")
    func replaceRange() async throws {
        let remote = EventRemoteFake()
        let repository = EventRepositoryImpl(remote: remote, store: EventStore(database: try DuriseoDatabase.inMemory()), generation: CacheGeneration(), networkMonitor: Monitor(isOnlineNow: true))
        remote.result.withLock { $0 = .success([allDay("gone", day(2026, 10, 3), day(2026, 10, 3)), allDay("kept", day(2026, 10, 9), day(2026, 10, 9))]) }
        try await repository.refreshMonth(october)
        remote.result.withLock { $0 = .success([allDay("kept", day(2026, 10, 9), day(2026, 10, 9))]) }
        try await repository.refreshMonth(october)
        #expect(await first(repository.observeMonth(october))?.map(\.id) == ["kept"])
    }

    @Test("NFR-OFF-01 실패하면 오류를 돌려주고 저장된 일정은 그대로다")
    func failure() async throws {
        let remote = EventRemoteFake()
        let repository = EventRepositoryImpl(remote: remote, store: EventStore(database: try DuriseoDatabase.inMemory()), generation: CacheGeneration(), networkMonitor: Monitor(isOnlineNow: true))
        remote.result.withLock { $0 = .success([allDay("e1", day(2026, 10, 3), day(2026, 10, 3))]) }
        try await repository.refreshMonth(october)
        remote.result.withLock { $0 = .failure(.offline) }
        await #expect(throws: DataError.offline) { try await repository.refreshMonth(october) }
        #expect(await first(repository.observeMonth(october))?.map(\.id) == ["e1"])
    }

    @Test("D-103 로그아웃·해제로 기기 데이터를 지운 뒤 도착한 옛 응답은 저장하지 않는다")
    func staleResponse() async throws {
        let remote = EventRemoteFake()
        let generation = CacheGeneration()
        remote.onCall.withLock { $0 = { generation.invalidate() } }
        remote.result.withLock { $0 = .success([allDay("e1", day(2026, 10, 3), day(2026, 10, 3))]) }
        let repository = EventRepositoryImpl(remote: remote, store: EventStore(database: try DuriseoDatabase.inMemory()), generation: generation, networkMonitor: Monitor(isOnlineNow: true))
        try await repository.refreshMonth(october)
        #expect(await first(repository.observeMonth(october)) == [])
    }

    private func make(_ remote: EventRemoteFake, online: Bool = true) throws -> (EventRepositoryImpl, EventStore) {
        let store = EventStore(database: try DuriseoDatabase.inMemory())
        return (EventRepositoryImpl(remote: remote, store: store, generation: CacheGeneration(), networkMonitor: Monitor(isOnlineNow: online)), store)
    }

    private func reminded(_ event: Event, _ option: ReminderOption?) -> Event {
        Event(id: event.id, title: event.title, note: event.note, timing: event.timing, isTogether: event.isTogether, authorId: event.authorId, updatedBy: event.updatedBy, reminder: option.map { EventReminder(option: $0, fireAt: Date(timeIntervalSince1970: 0)) }, createdAt: event.createdAt, updatedAt: event.updatedAt)
    }

    @Test("FR-CAL-02 AC1 새 일정은 응답을 기기에 저장한다")
    func create() async throws {
        let remote = EventRemoteFake()
        let created = allDay("new", day(2026, 10, 12), day(2026, 10, 12))
        remote.single.withLock { $0["create"] = .success(created) }
        let (repository, store) = try make(remote)
        let result = try await repository.create(NewEvent(title: "new", note: nil, timing: created.timing, isTogether: nil, notifyPartner: nil))
        #expect(result == created)
        #expect(try await store.current(id: "new") == created)
    }

    @Test("NFR-OFF-02 오프라인이면 요청하지 않는다")
    func offline() async throws {
        let remote = EventRemoteFake()
        let (repository, _) = try make(remote, online: false)
        await #expect(throws: DataError.offline) {
            _ = try await repository.create(NewEvent(title: "t", note: nil, timing: .allDay(start: day(2026, 1, 1), end: day(2026, 1, 1)), isTogether: nil, notifyPartner: nil))
        }
        #expect(remote.calls.withLock { $0 }.isEmpty)
    }

    @Test("FR-CAL-03 AC7 D-111 404면 기기의 그 일정을 지운다")
    func notFoundDeletes() async throws {
        let remote = EventRemoteFake()
        let (repository, store) = try make(remote)
        try await store.upsert(allDay("e", day(2026, 10, 12), day(2026, 10, 12)))
        remote.voidErrors.withLock { $0["delete"] = apiError("NOT_FOUND") }
        await #expect(throws: DataError.self) { try await repository.delete(id: "e") }
        #expect(try await store.current(id: "e") == nil)
    }

    @Test("FR-CAL-03 AC7 D-121 403 NOT_AUTHOR면 그 일정을 다시 읽는다")
    func notAuthorRefetches() async throws {
        let remote = EventRemoteFake()
        let (repository, store) = try make(remote)
        let fresh = allDay("e", day(2026, 10, 13), day(2026, 10, 13))
        remote.single.withLock {
            $0["update"] = .failure(apiError("NOT_AUTHOR"))
            $0["get"] = .success(fresh)
        }
        await #expect(throws: DataError.self) { _ = try await repository.update(id: "e", EventPatch(title: "x")) }
        #expect(remote.calls.withLock { $0 } == ["update e", "get e"])
        #expect(try await store.current(id: "e") == fresh)
    }

    @Test("FR-CAL-03 AC6 삭제하면 기기에서도 지운다")
    func delete() async throws {
        let remote = EventRemoteFake()
        let (repository, store) = try make(remote)
        try await store.upsert(allDay("e", day(2026, 10, 12), day(2026, 10, 12)))
        try await repository.delete(id: "e")
        #expect(try await store.current(id: "e") == nil)
    }

    @Test("FR-CAL-05 알림을 고르면 PUT 응답을, 없음이면 DELETE 뒤 저장된 알림을 지운다")
    func reminder() async throws {
        let remote = EventRemoteFake()
        let (repository, store) = try make(remote)
        let event = allDay("e", day(2026, 10, 12), day(2026, 10, 12))
        try await store.upsert(event)
        remote.single.withLock { $0["put"] = .success(reminded(event, .allDay9AM)) }
        try await repository.setReminder(id: "e", .allDay9AM)
        #expect(try await store.current(id: "e")?.reminder?.option == .allDay9AM)
        try await repository.setReminder(id: "e", nil)
        #expect(try await store.current(id: "e")?.reminder == nil)
        #expect(remote.calls.withLock { $0 } == ["put e ALLDAY_9AM", "unremind e"])
    }

    @Test("FR-CAL-05 AC4 종일을 바꾼 수정 응답의 알림 없음을 그대로 저장한다")
    func allDayChangeClearsReminder() async throws {
        let remote = EventRemoteFake()
        let (repository, store) = try make(remote)
        let event = allDay("e", day(2026, 10, 12), day(2026, 10, 12))
        try await store.upsert(reminded(event, .allDay9AM))
        let updated = Event(id: "e", title: "e", note: nil, timing: .timed(start: Date(timeIntervalSince1970: 1_791_784_800), end: Date(timeIntervalSince1970: 1_791_788_400)), isTogether: false, authorId: "u", updatedBy: "u", reminder: nil, createdAt: .distantPast, updatedAt: .distantPast)
        remote.single.withLock { $0["update"] = .success(updated) }
        _ = try await repository.update(id: "e", EventPatch(timing: updated.timing))
        #expect(try await store.current(id: "e")?.reminder == nil)
    }
}
