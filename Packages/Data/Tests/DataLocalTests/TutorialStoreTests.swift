import Foundation
import Testing
@testable import DataLocal

@Suite("캘린더 튜토리얼 기록 (FR-CAL-06 AC4)")
struct TutorialStoreTests {
    @Test("FR-CAL-06 AC4 처음 한 번만 true이고 기기에 남는다")
    func once() throws {
        let suite = "tutorial-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        #expect(TutorialStore(defaults: defaults).markCalendarTutorialShownIfFirst())
        #expect(!TutorialStore(defaults: defaults).markCalendarTutorialShownIfFirst())
    }
}
