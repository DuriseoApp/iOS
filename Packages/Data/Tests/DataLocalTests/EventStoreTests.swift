import Domain
import Foundation
import Testing
@testable import DataLocal

private func day(_ y: Int, _ m: Int, _ d: Int) -> LocalDate { LocalDate(year: y, month: m, day: d)! }

private func allDay(_ id: String, _ start: LocalDate, _ end: LocalDate) -> Event {
    Event(id: id, title: id, note: nil, timing: .allDay(start: start, end: end), isTogether: false, authorId: "u", updatedBy: nil, reminder: nil, createdAt: Date(timeIntervalSince1970: 0), updatedAt: Date(timeIntervalSince1970: 0))
}

private func first<T: Sendable>(_ stream: AsyncStream<T>) async -> T? {
    var iterator = stream.makeAsyncIterator()
    return await iterator.next()
}

@Suite("일정 기기 저장소 (NFR-OFF-01, docs/ARCHITECTURE.md 2장)")
struct EventStoreTests {
    @Test("NFR-SYNC-02 범위를 다시 넣으면 그 범위에 걸친 옛 일정은 지워지고 밖의 일정은 남는다")
    func replaceRange() async throws {
        let store = EventStore(database: try DuriseoDatabase.inMemory())
        let october = day(2026, 10, 1)...day(2026, 10, 31)
        try await store.replace(range: october, with: [allDay("old", day(2026, 10, 5), day(2026, 10, 5)), allDay("nov", day(2026, 11, 3), day(2026, 11, 3))])
        try await store.replace(range: day(2026, 11, 1)...day(2026, 11, 30), with: [allDay("nov", day(2026, 11, 3), day(2026, 11, 3))])
        try await store.replace(range: october, with: [allDay("new", day(2026, 10, 7), day(2026, 10, 8))])
        let events = await first(store.observe(from: day(2026, 9, 30), to: day(2026, 11, 30)))
        #expect(events?.map(\.id) == ["new", "nov"])
    }

    @Test("NFR-OFF-01 범위에 걸친 일정만 읽고 여러 날 일정도 걸치면 읽는다")
    func observeRange() async throws {
        let store = EventStore(database: try DuriseoDatabase.inMemory())
        try await store.replace(range: day(2026, 9, 1)...day(2026, 12, 31), with: [
            allDay("sep", day(2026, 9, 10), day(2026, 9, 10)),
            allDay("span", day(2026, 9, 28), day(2026, 10, 2)),
            allDay("oct", day(2026, 10, 15), day(2026, 10, 15)),
        ])
        let events = await first(store.observe(from: day(2026, 10, 1), to: day(2026, 10, 31)))
        #expect(events?.map(\.id) == ["oct", "span"])
    }
}
