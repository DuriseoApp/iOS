import Domain
import Foundation
import GRDB

/// 내 정보 한 행을 기기 저장소에 둔다 (FR-SET-01, NFR-OFF-01)
public struct MeStore: Sendable {
    private let database: DuriseoDatabase

    public init(database: DuriseoDatabase) {
        self.database = database
    }

    public func save(_ me: Me) async throws {
        let payload = try Self.encoder.encode(me)
        try await database.writer.write { db in
            try db.execute(sql: "INSERT OR REPLACE INTO me (slot, payload) VALUES (0, ?)", arguments: [payload])
        }
    }

    public func clear() async throws {
        try await database.writer.write { db in
            try db.execute(sql: "DELETE FROM me")
        }
    }

    public func current() async throws -> Me? {
        try await database.writer.read { db in try Self.fetch(db) }
    }

    /// 값이 바뀔 때마다 내보낸다. 처음 구독하면 현재 값부터
    public func observe() -> AsyncStream<Me?> {
        let observation = ValueObservation.tracking { db in try Self.fetch(db) }.removeDuplicates()
        let writer = database.writer
        return AsyncStream { continuation in
            let cancellable = observation.start(in: writer, scheduling: .async(onQueue: .main)) { _ in
                continuation.yield(nil)
            } onChange: { me in
                continuation.yield(me)
            }
            continuation.onTermination = { _ in cancellable.cancel() }
        }
    }

    private static func fetch(_ db: Database) throws -> Me? {
        guard let data = try Data.fetchOne(db, sql: "SELECT payload FROM me WHERE slot = 0") else { return nil }
        // 저장 형식이 바뀐 옛 값이면 없는 것으로 본다 (다시 불러오면 채워짐)
        return try? decoder.decode(Me.self, from: data)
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
