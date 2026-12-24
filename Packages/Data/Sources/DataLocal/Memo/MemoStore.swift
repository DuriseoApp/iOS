import Domain
import Foundation
import GRDB

/// 메모를 기기 저장소에 둔다 (NFR-OFF-01). 보기별로 서버 응답 순서를 위치와 함께 저장하고 다시 정렬하지 않는다 (API.md 3.4 "앱 동작")
public struct MemoStore: Sendable {
    private let database: DuriseoDatabase

    public init(database: DuriseoDatabase) {
        self.database = database
    }

    // MARK: 보기별 목록

    /// 한 페이지를 저장한다. `replacing`이면 그 보기를 비우고 첫 페이지로 넣는다
    public func saveList(_ view: MemoView, items: [Memo], nextCursor: String?, totalCount: Int, favoriteCount: Int, replacing: Bool) async throws {
        let rows = try items.map { ($0.id, try Self.encoder.encode($0)) }
        try await database.writer.write { db in
            if replacing { try db.execute(sql: "DELETE FROM memo_list WHERE view = ?", arguments: [view.rawValue]) }
            let start = try Int.fetchOne(db, sql: "SELECT COALESCE(MAX(position) + 1, 0) FROM memo_list WHERE view = ?", arguments: [view.rawValue]) ?? 0
            for (offset, row) in rows.enumerated() {
                try db.execute(sql: "INSERT INTO memo_list (view, position, id, payload) VALUES (?, ?, ?, ?)", arguments: [view.rawValue, start + offset, row.0, row.1])
            }
            try db.execute(
                sql: "INSERT OR REPLACE INTO memo_meta (view, cursor, totalCount, favoriteCount) VALUES (?, ?, ?, ?)",
                arguments: [view.rawValue, nextCursor, totalCount, favoriteCount]
            )
        }
    }

    /// 다음 페이지 커서. 첫 페이지를 받은 적이 없거나 마지막 페이지면 nil
    public func cursor(_ view: MemoView) async throws -> String? {
        try await database.writer.read { db in
            try String.fetchOne(db, sql: "SELECT cursor FROM memo_meta WHERE view = ?", arguments: [view.rawValue])
        }
    }

    public func observe(_ view: MemoView) -> AsyncStream<MemoPage> {
        observe(default: MemoPage.empty) { db in
            let items = try Data.fetchAll(db, sql: "SELECT payload FROM memo_list WHERE view = ? ORDER BY position", arguments: [view.rawValue])
                .compactMap { try? Self.decoder.decode(Memo.self, from: $0) }
            guard let meta = try Row.fetchOne(db, sql: "SELECT cursor, totalCount, favoriteCount FROM memo_meta WHERE view = ?", arguments: [view.rawValue]) else {
                return MemoPage(items: items, totalCount: 0, favoriteCount: 0, hasMore: false)
            }
            let totalCount: Int = meta["totalCount"]
            let favoriteCount: Int = meta["favoriteCount"]
            let cursor: String? = meta["cursor"]
            return MemoPage(items: items, totalCount: totalCount, favoriteCount: favoriteCount, hasMore: cursor != nil)
        }
    }

    // MARK: 고정 메모

    /// 고정 메모 전체를 응답 순서(최근 고정순)대로 바꿔 넣는다
    public func savePinned(_ items: [Memo]) async throws {
        let rows = try items.map { ($0.id, try Self.encoder.encode($0)) }
        try await database.writer.write { db in
            try db.execute(sql: "DELETE FROM memo_pinned")
            for (offset, row) in rows.enumerated() {
                try db.execute(sql: "INSERT INTO memo_pinned (position, id, payload) VALUES (?, ?, ?)", arguments: [offset, row.0, row.1])
            }
        }
    }

    public func observePinned() -> AsyncStream<[Memo]> {
        observe(default: []) { db in
            try Data.fetchAll(db, sql: "SELECT payload FROM memo_pinned ORDER BY position")
                .compactMap { try? Self.decoder.decode(Memo.self, from: $0) }
        }
    }

    // MARK: 상세

    /// `GET /memos/{id}`·`PATCH` 응답을 상세로 저장한다
    public func saveDetail(_ memo: Memo) async throws {
        let payload = try Self.encoder.encode(memo)
        try await database.writer.write { db in
            try db.execute(sql: "INSERT OR REPLACE INTO memo_detail (id, payload) VALUES (?, ?)", arguments: [memo.id, payload])
        }
    }

    /// 상세를 저장해 둔 메모인지 (D-160: 고정·즐겨찾기 뒤 이 메모만 다시 받는다)
    public func hasDetail(id: String) async throws -> Bool {
        try await database.writer.read { db in
            try Bool.fetchOne(db, sql: "SELECT EXISTS(SELECT 1 FROM memo_detail WHERE id = ?)", arguments: [id]) ?? false
        }
    }

    /// 상세가 있으면 상세, 없으면 고정 메모·목록에 저장된 값 (먼저 보여 줄 값). 어디에도 없으면 nil
    public func observeDetail(id: String) -> AsyncStream<Memo?> {
        observe(default: nil) { db in
            let payload = try Data.fetchOne(db, sql: "SELECT payload FROM memo_detail WHERE id = ?", arguments: [id])
                ?? Data.fetchOne(db, sql: "SELECT payload FROM memo_pinned WHERE id = ?", arguments: [id])
                ?? Data.fetchOne(db, sql: "SELECT payload FROM memo_list WHERE id = ? LIMIT 1", arguments: [id])
            return payload.flatMap { try? Self.decoder.decode(Memo.self, from: $0) }
        }
    }

    // MARK: 지우기

    /// 서버에 없는 메모(404)·지운 메모를 모든 보기와 고정 메모, 상세에서 지운다 (D-121). 지운 보기의 개수도 줄인다
    public func delete(memoId id: String) async throws {
        try await database.writer.write { db in
            var wasFavorite = false
            for view in MemoView.allCases {
                let payloads = try Data.fetchAll(db, sql: "SELECT payload FROM memo_list WHERE view = ? AND id = ?", arguments: [view.rawValue, id])
                guard !payloads.isEmpty else { continue }
                if payloads.compactMap({ try? Self.decoder.decode(Memo.self, from: $0) }).contains(where: \.isFavorite) { wasFavorite = true }
                try db.execute(sql: "DELETE FROM memo_list WHERE view = ? AND id = ?", arguments: [view.rawValue, id])
                try db.execute(sql: "UPDATE memo_meta SET totalCount = MAX(totalCount - ?, 0) WHERE view = ?", arguments: [payloads.count, view.rawValue])
            }
            if wasFavorite {
                try db.execute(sql: "UPDATE memo_meta SET favoriteCount = MAX(favoriteCount - 1, 0)")
            }
            try db.execute(sql: "DELETE FROM memo_pinned WHERE id = ?", arguments: [id])
            try db.execute(sql: "DELETE FROM memo_detail WHERE id = ?", arguments: [id])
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
