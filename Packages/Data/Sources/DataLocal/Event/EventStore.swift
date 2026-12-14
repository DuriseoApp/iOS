import Domain
import Foundation
import GRDB

/// 일정을 기기 저장소에 둔다 (NFR-OFF-01). 행마다 일정 JSON과 걸친 날 키(1970-01-01부터 센 날 수)를 둔다.
/// 날 키는 종일이면 시작·종료 날짜, 시간 일정이면 UTC 날짜라 기기 시간대와 하루까지 어긋날 수 있다. 그래서 읽을 때 하루 여유를 두고, 날짜별 나눔은 `EventRules`가 기기 시간대로 한다
public struct EventStore: Sendable {
    private let database: DuriseoDatabase

    public init(database: DuriseoDatabase) {
        self.database = database
    }

    /// `range`에 걸친 행을 지우고 `events`를 넣는다 (한 번에, docs/ARCHITECTURE.md 2장). `range` 밖에만 걸친 받은 일정은 덮어쓰기만 한다
    public func replace(range: ClosedRange<LocalDate>, with events: [Event]) async throws {
        let rows = try events.map { event in (event.id, Self.dayKeys(of: event), try Self.encoder.encode(event)) }
        try await database.writer.write { db in
            try db.execute(sql: "DELETE FROM event WHERE startDay <= ? AND endDay >= ?", arguments: [range.upperBound.daysSince1970, range.lowerBound.daysSince1970])
            for (id, keys, payload) in rows {
                try db.execute(sql: "INSERT OR REPLACE INTO event (id, startDay, endDay, payload) VALUES (?, ?, ?, ?)", arguments: [id, keys.start, keys.end, payload])
            }
        }
    }

    /// `from`~`to`에 걸친 일정. 값이 바뀔 때마다 내보내고, 처음 구독하면 현재 값부터
    public func observe(from: LocalDate, to: LocalDate) -> AsyncStream<[Event]> {
        let lower = from.daysSince1970
        let upper = to.daysSince1970
        let observation = ValueObservation.tracking { db in
            try Data.fetchAll(db, sql: "SELECT payload FROM event WHERE startDay <= ? AND endDay >= ? ORDER BY id", arguments: [upper, lower])
        }
        .removeDuplicates()
        let writer = database.writer
        return AsyncStream { continuation in
            let cancellable = observation.start(in: writer, scheduling: .async(onQueue: .main)) { _ in
                continuation.yield([])
            } onChange: { payloads in
                // 저장 형식이 바뀐 옛 행은 건너뛴다 (다시 불러오면 채워짐)
                continuation.yield(payloads.compactMap { try? Self.decoder.decode(Event.self, from: $0) })
            }
            continuation.onTermination = { _ in cancellable.cancel() }
        }
    }

    /// 일정 하나를 넣거나 바꾼다 (쓰기 응답, `GET /events/{id}`)
    public func upsert(_ event: Event) async throws {
        let keys = Self.dayKeys(of: event)
        let payload = try Self.encoder.encode(event)
        try await database.writer.write { db in
            try db.execute(sql: "INSERT OR REPLACE INTO event (id, startDay, endDay, payload) VALUES (?, ?, ?, ?)", arguments: [event.id, keys.start, keys.end, payload])
        }
    }

    public func delete(id: String) async throws {
        try await database.writer.write { db in
            try db.execute(sql: "DELETE FROM event WHERE id = ?", arguments: [id])
        }
    }

    /// 저장된 일정 하나. 없으면 nil
    public func current(id: String) async throws -> Event? {
        let payload = try await database.writer.read { db in
            try Data.fetchOne(db, sql: "SELECT payload FROM event WHERE id = ?", arguments: [id])
        }
        return payload.flatMap { try? Self.decoder.decode(Event.self, from: $0) }
    }

    /// 일정 하나. 지워지면 nil을 내보낸다
    public func observe(id: String) -> AsyncStream<Event?> {
        let observation = ValueObservation.tracking { db in
            try Data.fetchOne(db, sql: "SELECT payload FROM event WHERE id = ?", arguments: [id])
        }
        .removeDuplicates()
        let writer = database.writer
        return AsyncStream { continuation in
            let cancellable = observation.start(in: writer, scheduling: .async(onQueue: .main)) { _ in
                continuation.yield(nil)
            } onChange: { payload in
                continuation.yield(payload.flatMap { try? Self.decoder.decode(Event.self, from: $0) })
            }
            continuation.onTermination = { _ in cancellable.cancel() }
        }
    }

    static func dayKeys(of event: Event) -> (start: Int, end: Int) {
        let utc = TimeZone(identifier: "UTC")!
        return (EventRules.firstDay(of: event, in: utc).daysSince1970, EventRules.lastDay(of: event, in: utc).daysSince1970)
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }()
}
