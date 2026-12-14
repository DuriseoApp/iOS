import Domain
import Foundation
import GRDB

/// 기념일을 기기 저장소에 둔다 (NFR-OFF-01). 서버 응답 순서를 위치로 함께 저장하고 다시 정렬하지 않는다 (같은 날 순서 Q-15)
public struct AnniversaryStore: Sendable {
    private let database: DuriseoDatabase

    public init(database: DuriseoDatabase) {
        self.database = database
    }

    // MARK: 캘린더

    /// `range` 날짜의 행을 지우고 `items`를 응답 순서대로 넣는다. 범위 밖 항목은 그 날짜만 바꾼다
    public func replaceMonth(range: ClosedRange<LocalDate>, with items: [AnniversaryOccurrence]) async throws {
        let rows = try items.enumerated().map { ($0.element.date.daysSince1970, $0.offset, try Self.encoder.encode($0.element)) }
        let outside = Set(items.map(\.date).filter { !range.contains($0) }.map(\.daysSince1970))
        try await database.writer.write { db in
            try db.execute(sql: "DELETE FROM anniversary_month WHERE day BETWEEN ? AND ?", arguments: [range.lowerBound.daysSince1970, range.upperBound.daysSince1970])
            for day in outside {
                try db.execute(sql: "DELETE FROM anniversary_month WHERE day = ?", arguments: [day])
            }
            for (day, position, payload) in rows {
                try db.execute(sql: "INSERT INTO anniversary_month (day, position, payload) VALUES (?, ?, ?)", arguments: [day, position, payload])
            }
        }
    }

    public func observeMonth(from: LocalDate, to: LocalDate) -> AsyncStream<[AnniversaryOccurrence]> {
        let lower = from.daysSince1970
        let upper = to.daysSince1970
        return observe(default: []) { db in
            try Data.fetchAll(db, sql: "SELECT payload FROM anniversary_month WHERE day BETWEEN ? AND ? ORDER BY day, position", arguments: [lower, upper])
                .compactMap { try? Self.decoder.decode(AnniversaryOccurrence.self, from: $0) }
        }
    }

    // MARK: 다가오는 기념일

    /// 첫 페이지면 목록을 바꾸고, 아니면 이어 붙인다. 다음 커서도 함께 둔다
    public func saveUpcoming(_ items: [AnniversaryOccurrence], nextCursor: String?, replacing: Bool) async throws {
        let payloads = try items.map { try Self.encoder.encode($0) }
        try await database.writer.write { db in
            if replacing { try db.execute(sql: "DELETE FROM anniversary_upcoming") }
            let start = try Int.fetchOne(db, sql: "SELECT COALESCE(MAX(position) + 1, 0) FROM anniversary_upcoming") ?? 0
            for (offset, payload) in payloads.enumerated() {
                try db.execute(sql: "INSERT INTO anniversary_upcoming (position, payload) VALUES (?, ?)", arguments: [start + offset, payload])
            }
            try Self.setMeta(db, key: "upcomingCursor", text: nextCursor, number: nil)
        }
    }

    public func upcomingCursor() async throws -> String? {
        try await database.writer.read { db in try Self.meta(db, key: "upcomingCursor")?.text }
    }

    public func observeUpcoming() -> AsyncStream<UpcomingAnniversaries> {
        observe(default: UpcomingAnniversaries(items: [], hasMore: false)) { db in
            let items = try Data.fetchAll(db, sql: "SELECT payload FROM anniversary_upcoming ORDER BY position")
                .compactMap { try? Self.decoder.decode(AnniversaryOccurrence.self, from: $0) }
            return UpcomingAnniversaries(items: items, hasMore: try Self.meta(db, key: "upcomingCursor")?.text != nil)
        }
    }

    // MARK: 지난 기념일

    public func savePast(_ items: [PastAnniversary], totalCount: Int, nextCursor: String?, replacing: Bool) async throws {
        let payloads = try items.map { try Self.encoder.encode($0) }
        try await database.writer.write { db in
            if replacing { try db.execute(sql: "DELETE FROM anniversary_past") }
            let start = try Int.fetchOne(db, sql: "SELECT COALESCE(MAX(position) + 1, 0) FROM anniversary_past") ?? 0
            for (offset, payload) in payloads.enumerated() {
                try db.execute(sql: "INSERT INTO anniversary_past (position, payload) VALUES (?, ?)", arguments: [start + offset, payload])
            }
            try Self.setMeta(db, key: "pastCursor", text: nextCursor, number: totalCount)
        }
    }

    public func pastCursor() async throws -> String? {
        try await database.writer.read { db in try Self.meta(db, key: "pastCursor")?.text }
    }

    public func observePast() -> AsyncStream<PastAnniversaries> {
        observe(default: PastAnniversaries(items: [], totalCount: 0, hasMore: false)) { db in
            let items = try Data.fetchAll(db, sql: "SELECT payload FROM anniversary_past ORDER BY position")
                .compactMap { try? Self.decoder.decode(PastAnniversary.self, from: $0) }
            let meta = try Self.meta(db, key: "pastCursor")
            return PastAnniversaries(items: items, totalCount: meta?.number ?? 0, hasMore: meta?.text != nil)
        }
    }

    // MARK: 지우기

    /// 서버에 없는 직접 기념일(404)을 캘린더·다가오는·지난 목록에서 지운다 (D-121). 지난 목록에서 지우면 `totalCount`도 줄인다
    public func delete(anniversaryId id: String) async throws {
        try await database.writer.write { db in
            for row in try Row.fetchAll(db, sql: "SELECT rowId, payload FROM anniversary_month") {
                let payload: Data = row["payload"]
                if (try? Self.decoder.decode(AnniversaryOccurrence.self, from: payload))?.anniversaryId == id {
                    try db.execute(sql: "DELETE FROM anniversary_month WHERE rowId = ?", arguments: [row["rowId"] as Int64])
                }
            }
            for row in try Row.fetchAll(db, sql: "SELECT position, payload FROM anniversary_upcoming") {
                let payload: Data = row["payload"]
                if (try? Self.decoder.decode(AnniversaryOccurrence.self, from: payload))?.anniversaryId == id {
                    try db.execute(sql: "DELETE FROM anniversary_upcoming WHERE position = ?", arguments: [row["position"] as Int64])
                }
            }
            var removed = 0
            for row in try Row.fetchAll(db, sql: "SELECT position, payload FROM anniversary_past") {
                let payload: Data = row["payload"]
                if (try? Self.decoder.decode(PastAnniversary.self, from: payload))?.anniversaryId == id {
                    try db.execute(sql: "DELETE FROM anniversary_past WHERE position = ?", arguments: [row["position"] as Int64])
                    removed += 1
                }
            }
            if removed > 0, let meta = try Self.meta(db, key: "pastCursor") {
                try Self.setMeta(db, key: "pastCursor", text: meta.text, number: max(0, (meta.number ?? 0) - removed))
            }
        }
    }

    // MARK: 공통

    private func observe<Value: Equatable & Sendable>(default fallback: Value, _ fetch: @escaping @Sendable (Database) throws -> Value) -> AsyncStream<Value> {
        let observation = ValueObservation.tracking(fetch).removeDuplicates()
        let writer = database.writer
        return AsyncStream { continuation in
            let cancellable = observation.start(in: writer, scheduling: .async(onQueue: .main)) { _ in
                continuation.yield(fallback)
            } onChange: { value in
                continuation.yield(value)
            }
            continuation.onTermination = { _ in cancellable.cancel() }
        }
    }

    private static func meta(_ db: Database, key: String) throws -> (text: String?, number: Int?)? {
        guard let row = try Row.fetchOne(db, sql: "SELECT text, number FROM anniversary_meta WHERE key = ?", arguments: [key]) else { return nil }
        return (row["text"], row["number"])
    }

    private static func setMeta(_ db: Database, key: String, text: String?, number: Int?) throws {
        try db.execute(sql: "INSERT OR REPLACE INTO anniversary_meta (key, text, number) VALUES (?, ?, ?)", arguments: [key, text, number])
    }

    private static let encoder = JSONEncoder()
    private static let decoder = JSONDecoder()
}
