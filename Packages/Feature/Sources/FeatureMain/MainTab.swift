import CoreDesignSystem
import Foundation

/// 하단 탭 (D-30). 캘린더·메모 두 개뿐이고 첫 화면은 캘린더다. 탭을 늘리지 않는다.
enum MainTab: String, CaseIterable, Identifiable, Sendable {
    case calendar
    case memo

    /// 앱의 첫 화면 (D-30)
    static let initial = MainTab.calendar

    var id: String { rawValue }

    /// SCREENS 공통 "하단 탭"의 문구
    var title: String {
        switch self {
        case .calendar: String(localized: "tab.calendar", bundle: .module)
        case .memo: String(localized: "tab.memo", bundle: .module)
        }
    }

    var icon: DuriseoIcon {
        switch self {
        case .calendar: .tabCalendar
        case .memo: .tabMemo
        }
    }

    var navItem: DuriseoBottomNavItem {
        DuriseoBottomNavItem(id: rawValue, title: title, icon: icon)
    }
}
