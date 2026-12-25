import Foundation
import GRDB

/// 오프라인 보기용 기기 저장소 (NFR-OFF-01, 단위 1 결정 1: GRDB).
/// 테이블은 첫 엔티티가 생기는 단위에서 `migrator`에 마이그레이션으로 더한다. 화면은 리포지토리가 내보내는 `AsyncStream`만 본다.
public final class DuriseoDatabase: Sendable {
    /// 읽기·쓰기 창구. 리포지토리 구현만 쓴다
    public let writer: any DatabaseWriter

    init(writer: any DatabaseWriter) throws {
        self.writer = writer
        try Self.migrator.migrate(writer)
    }

    /// 앱 지원 폴더의 `duriseo.sqlite`
    public static func onDisk() throws -> DuriseoDatabase {
        let folder = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let url = folder.appendingPathComponent(fileName)
        return try DuriseoDatabase(writer: DatabasePool(path: url.path))
    }

    /// 테스트·Preview용 메모리 DB
    public static func inMemory() throws -> DuriseoDatabase {
        try DuriseoDatabase(writer: DatabaseQueue())
    }

    static let fileName = "duriseo.sqlite"

    /// 스키마 변경 기록. 출시 전에는 스키마가 바뀌면 지우고 다시 만들어도 되고, 출시 후에는 마이그레이션을 꼭 더한다 (add-api Skill 4장)
    static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        // 내 정보 한 행 (단위 2). 화면이 구독할 값이라 서버 응답을 JSON으로 통째로 둔다
        migrator.registerMigration("v1-me") { db in
            try db.create(table: "me") { table in
                table.primaryKey("slot", .integer)
                table.column("payload", .blob).notNull()
            }
        }
        // 일정 (단위 4). 걸친 날 키로 범위를 찾고 내용은 JSON으로 둔다 (EventStore)
        migrator.registerMigration("v2-event") { db in
            try db.create(table: "event") { table in
                table.primaryKey("id", .text)
                table.column("startDay", .integer).notNull()
                table.column("endDay", .integer).notNull()
                table.column("payload", .blob).notNull()
            }
            try db.create(index: "event_days", on: "event", columns: ["startDay", "endDay"])
        }
        // 기념일 (단위 5). 서버 응답 순서를 위치로 둔다 (AnniversaryStore)
        migrator.registerMigration("v3-anniversary") { db in
            try db.create(table: "anniversary_month") { table in
                table.autoIncrementedPrimaryKey("rowId")
                table.column("day", .integer).notNull().indexed()
                table.column("position", .integer).notNull()
                table.column("payload", .blob).notNull()
            }
            try db.create(table: "anniversary_upcoming") { table in
                table.primaryKey("position", .integer)
                table.column("payload", .blob).notNull()
            }
            try db.create(table: "anniversary_past") { table in
                table.primaryKey("position", .integer)
                table.column("payload", .blob).notNull()
            }
            try db.create(table: "anniversary_meta") { table in
                table.primaryKey("key", .text)
                table.column("text", .text)
                table.column("number", .integer)
            }
        }
        migrator.registerMigration("v4-memo") { db in
            try db.create(table: "memo_list") { table in
                table.column("view", .text).notNull()
                table.column("position", .integer).notNull()
                table.column("id", .text).notNull().indexed()
                table.column("payload", .blob).notNull()
                table.primaryKey(["view", "position"])
            }
            try db.create(table: "memo_pinned") { table in
                table.primaryKey("position", .integer)
                table.column("id", .text).notNull()
                table.column("payload", .blob).notNull()
            }
            try db.create(table: "memo_meta") { table in
                table.primaryKey("view", .text)
                table.column("cursor", .text)
                table.column("totalCount", .integer).notNull()
                table.column("favoriteCount", .integer).notNull()
            }
        }
        migrator.registerMigration("v5-memo-detail") { db in
            try db.create(table: "memo_detail") { table in
                table.primaryKey("id", .text)
                table.column("payload", .blob).notNull()
            }
        }
        migrator.registerMigration("v6-notification") { db in
            try db.create(table: "notification_list") { table in
                table.primaryKey("position", .integer)
                table.column("id", .text).notNull().indexed()
                table.column("createdAt", .double).notNull()
                table.column("read", .boolean).notNull()
                table.column("payload", .blob).notNull()
            }
            try db.create(table: "notification_meta") { table in
                table.primaryKey("key", .text)
                table.column("text", .text)
                table.column("number", .integer)
            }
        }
        // 프로필 사진 (단위 8-1). 사람마다 받은 사진 한 장(서버가 긴 변 512px JPEG로 줄임, API.md 8.1). 로그아웃 때 다른 표와 같이 지운다
        migrator.registerMigration("v7-profile-photo") { db in
            try db.create(table: "profile_photo") { table in
                table.primaryKey("userId", .text)
                table.column("version", .text).notNull()
                table.column("data", .blob).notNull()
            }
        }
        return migrator
    }

    /// 로그아웃·탈퇴·세션 끊김 때 기기 데이터를 모두 지운다 (FR-AUTH-04 AC2, FR-AUTH-05 AC4, D-51)
    public func clearAll() async throws {
        try await writer.write { db in
            for table in try String.fetchAll(db, sql: "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' AND name NOT LIKE 'grdb_%'") {
                try db.execute(sql: "DELETE FROM \(table.quotedDatabaseIdentifier)")
            }
        }
    }
}
