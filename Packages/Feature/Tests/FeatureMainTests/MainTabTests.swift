import CoreDesignSystem
import Testing
@testable import FeatureMain

@Suite("하단 탭 (D-30, SCREENS 공통)")
struct MainTabTests {
    @Test("D-30 하단 탭은 캘린더와 메모 두 개다")
    func twoTabs() {
        #expect(MainTab.allCases == [.calendar, .memo])
    }

    @Test("D-30 앱의 첫 화면은 캘린더 탭이다")
    func initialTab() {
        #expect(MainTab.initial == .calendar)
    }

    @Test("D-30 탭 라벨은 캘린더와 메모다")
    func labels() {
        #expect(MainTab.calendar.title == "캘린더")
        #expect(MainTab.memo.title == "메모")
    }

    @Test("D-30 탭 아이콘은 디자인의 탭 아이콘이다")
    func icons() {
        #expect(MainTab.calendar.navItem == DuriseoBottomNavItem(id: "calendar", title: "캘린더", icon: .tabCalendar))
        #expect(MainTab.memo.icon == .tabMemo)
    }
}
