import Domain
import Foundation
import Testing
@testable import DataLocal

@Suite("오늘 하루 안 보기 기록 (D-179)")
struct PopupHiddenTodayTests {
    @Test("D-179 그 날만 숨기고 공지와 규칙 id는 따로, 다음 날은 지운다")
    func hidden() throws {
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID().uuidString)"))
        let store = PopupHiddenTodayDefaults(defaults: defaults)
        let today = try #require(LocalDate(year: 2026, month: 12, day: 25))
        let tomorrow = try #require(LocalDate(year: 2026, month: 12, day: 26))
        store.hideToday(.notice, id: "a", today: today)
        store.hideToday(.updateRule, id: "a", today: today)
        store.hideToday(.notice, id: "a", today: today)
        #expect(store.hiddenIds(today: today) == HiddenTodayIds(notices: ["a"], rules: ["a"]))
        #expect(store.hiddenIds(today: tomorrow) == .none)
        #expect(store.hiddenIds(today: today) == .none)
    }
}
