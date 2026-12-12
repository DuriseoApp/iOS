import GRDB
import Testing
@testable import DataLocal

@Suite("기기 저장소 (NFR-OFF-01, 결정 1)")
struct DuriseoDatabaseTests {
    @Test("DataLocal 메모리 DB를 열고 마이그레이션을 마친다")
    func openInMemory() throws {
        let database = try DuriseoDatabase.inMemory()
        let completed = try database.writer.read { db in
            try DuriseoDatabase.migrator.hasCompletedMigrations(db)
        }
        #expect(completed)
    }
}
