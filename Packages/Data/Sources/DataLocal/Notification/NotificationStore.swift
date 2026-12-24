import Domain
import Foundation
import GRDB

/// 알림 목록을 기기 저장소에 둔다 (NFR-OFF-01). 서버 응답 순서를 위치와 함께 저장하고 다시 정렬하지 않는다
public struct NotificationStore: Sendable {
    private let database: DuriseoDatabase

    public init(database: DuriseoDatabase) {
        self.database = database
    }

    /// 한 페이지를 저장한다. `replacing`이면 비우고 첫 페이지로 넣는다
    public func save(_ items: [AppNotification], nextCursor: String?, replacing: Bool) async throws {
        let rows = try items.map { ($0, try Self.encoder.encode($0)) }
        try await database.writer.write { db in
            if replacing { try db.execute(sql: "DELETE FROM notification_list") }
            let start = try Int.fetchOne(db, sql: "SELECT COALESCE(MAX(position) + 1, 0) FROM notification_list") ?? 0
            for (offset, row) in rows.enumerated() {
                try db.execute(
                    sql: "INSERT OR REPLACE INTO notification_list (position, id, createdAt, read, payload) VALUES (?, ?, ?, ?, ?)",
                    arguments: [start + offset, row.0.id, row.0.createdAt.timeIntervalSince1970, row.0.read, row.1]
                )
            }
            try Self.setMeta(db, key: "cursor", text: nextCursor, number: nil)
        }
    }

    /// 다음 페이지 커서. 받은 적이 없거나 마지막 페이지면 nil
    public func cursor() async throws -> String? {
        try await database.writer.read { db in try Self.meta(db, key: "cursor")?.text }
    }

    /// 30일 지난 알림을 지운다 (D-141)
    public func prune(before cutoff: Date) async throws {
        try await database.writer.write { db in
            try db.execute(sql: "DELETE FROM notification_list WHERE createdAt <= ?", arguments: [cutoff.timeIntervalSince1970])
        }
    }

    public func observe(after cutoff: Date) -> AsyncStream<NotificationPage> {
        let bound = cutoff.timeIntervalSince1970
        return observe(default: NotificationPage.empty) { db in
            let items = try Data.fetchAll(db, sql: "SELECT payload FROM notification_list WHERE createdAt > ? ORDER BY position", arguments: [bound])
                .compactMap { try? Self.decoder.decode(AppNotification.self, from: $0) }
            return NotificationPage(items: items, hasMore: try Self.meta(db, key: "cursor")?.text != nil)
        }
    }

    // MARK: 읽음·안 읽음 개수

    /// 기기 목록을 읽음으로 바꾼다. 안 읽었던 것이면 서버가 알려준 개수도 하나 줄인다 (점을 바로 맞추려고)
    public func markRead(id: String) async throws {
        try await database.writer.write { db in
            guard let row = try Row.fetchOne(db, sql: "SELECT read, payload FROM notification_list WHERE id = ?", arguments: [id]) else { return }
            let wasRead: Bool = row["read"]
            guard !wasRead else { return }
            let payload: Data = row["payload"]
            if var notification = try? Self.decoder.decode(AppNotification.self, from: payload) {
                notification.read = true
                try db.execute(sql: "UPDATE notification_list SET read = 1, payload = ? WHERE id = ?", arguments: [try Self.encoder.encode(notification), id])
            } else {
                try db.execute(sql: "UPDATE notification_list SET read = 1 WHERE id = ?", arguments: [id])
            }
            if let count = try Self.meta(db, key: "unreadCount")?.number, count > 0 {
                try Self.setMeta(db, key: "unreadCount", text: nil, number: count - 1)
            }
        }
    }

    /// 서버가 알려준 안 읽은 개수. nil이면 기기 개수로 돌아간다 (D-141)
    public func setServerUnreadCount(_ count: Int?) async throws {
        try await database.writer.write { db in
            if let count {
                try Self.setMeta(db, key: "unreadCount", text: nil, number: count)
            } else {
                try db.execute(sql: "DELETE FROM notification_meta WHERE key = 'unreadCount'")
            }
        }
    }

    /// 서버 개수가 있으면 그 값, 없으면 기기에 저장된 30일 안의 안 읽은 개수
    public func observeUnreadCount(after cutoff: Date) -> AsyncStream<Int> {
        let bound = cutoff.timeIntervalSince1970
        return observe(default: 0) { db in
            if let server = try Self.meta(db, key: "unreadCount")?.number { return server }
            return try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM notification_list WHERE read = 0 AND createdAt > ?", arguments: [bound]) ?? 0
        }
    }

    // MARK: 공통

    private static func meta(_ db: Database, key: String) throws -> (text: String?, number: Int?)? {
        guard let row = try Row.fetchOne(db, sql: "SELECT text, number FROM notification_meta WHERE key = ?", arguments: [key]) else { return nil }
        let text: String? = row["text"]
        let number: Int? = row["number"]
        return (text, number)
    }

    private static func setMeta(_ db: Database, key: String, text: String?, number: Int?) throws {
        try db.execute(sql: "INSERT OR REPLACE INTO notification_meta (key, text, number) VALUES (?, ?, ?)", arguments: [key, text, number])
    }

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
