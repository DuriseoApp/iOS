import Domain
import Foundation
import GRDB

/// 받은 프로필 사진을 기기 저장소에 둔다 (FR-AUTH-07). 사람마다 한 장이고, 버전이 다르면 없는 것으로 본다
public struct ProfilePhotoStore: Sendable {
    private let database: DuriseoDatabase

    public init(database: DuriseoDatabase) {
        self.database = database
    }

    public func photo(_ key: ProfilePhotoKey) async throws -> Data? {
        try await database.writer.read { db in
            try Data.fetchOne(db, sql: "SELECT data FROM profile_photo WHERE userId = ? AND version = ?", arguments: [key.userId, key.version])
        }
    }

    /// 같은 사람의 옛 버전은 바꿔 넣는다
    public func save(_ data: Data, for key: ProfilePhotoKey) async throws {
        try await database.writer.write { db in
            try db.execute(sql: "INSERT OR REPLACE INTO profile_photo (userId, version, data) VALUES (?, ?, ?)", arguments: [key.userId, key.version, data])
        }
    }

    /// 사진을 지웠거나 없는 사람(404)의 저장분
    public func remove(userId: String) async throws {
        try await database.writer.write { db in
            try db.execute(sql: "DELETE FROM profile_photo WHERE userId = ?", arguments: [userId])
        }
    }
}
