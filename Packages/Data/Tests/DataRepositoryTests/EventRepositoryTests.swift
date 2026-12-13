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

    func events(from: LocalDate, to: LocalDate) async throws(DataError) -> [Event] {
        ranges.withLock { $0.append(from...to) }
        onCall.withLock { $0 }?()
        return try result.withLock { $0 }.get()
    }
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
        let repository = EventRepositoryImpl(remote: remote, store: EventStore(database: try DuriseoDatabase.inMemory()), generation: CacheGeneration())
        try await repository.refreshMonth(october)
        #expect(remote.ranges.withLock { $0 } == [day(2026, 9, 30)...day(2026, 11, 1)])
        #expect(await first(repository.observeMonth(october))?.map(\.id) == ["e1"])
    }

    @Test("NFR-SYNC-02 다시 불러오면 서버에서 지워진 일정이 기기에서도 사라진다")
    func replaceRange() async throws {
        let remote = EventRemoteFake()
        let repository = EventRepositoryImpl(remote: remote, store: EventStore(database: try DuriseoDatabase.inMemory()), generation: CacheGeneration())
        remote.result.withLock { $0 = .success([allDay("gone", day(2026, 10, 3), day(2026, 10, 3)), allDay("kept", day(2026, 10, 9), day(2026, 10, 9))]) }
        try await repository.refreshMonth(october)
        remote.result.withLock { $0 = .success([allDay("kept", day(2026, 10, 9), day(2026, 10, 9))]) }
        try await repository.refreshMonth(october)
        #expect(await first(repository.observeMonth(october))?.map(\.id) == ["kept"])
    }

    @Test("NFR-OFF-01 실패하면 오류를 돌려주고 저장된 일정은 그대로다")
    func failure() async throws {
        let remote = EventRemoteFake()
        let repository = EventRepositoryImpl(remote: remote, store: EventStore(database: try DuriseoDatabase.inMemory()), generation: CacheGeneration())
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
        let repository = EventRepositoryImpl(remote: remote, store: EventStore(database: try DuriseoDatabase.inMemory()), generation: generation)
        try await repository.refreshMonth(october)
        #expect(await first(repository.observeMonth(october)) == [])
    }
}
