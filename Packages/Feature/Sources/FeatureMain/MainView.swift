import CoreDesignSystem
import FeatureCalendar
import FeatureMemo
import SwiftUI

/// 하단 탭과 탭 내용 (D-30).
/// 두 탭을 모두 만들어 두고 보이는 것만 바꿔서, 탭을 오가도 각 탭의 상태가 남는다.
struct MainView: View {
    private let isCovered: Bool
    private let calendar: CalendarStore
    private let memo: MemoListStore

    @Binding private var selected: MainTab
    @Environment(\.scenePhase) private var scenePhase

    /// - Parameter isCovered: 전체 메뉴나 일정 화면이 위를 덮고 있는지. 걷히면 캘린더에 다시 들어온 것으로 본다 (FR-CAL-01 AC7)
    init(calendar: CalendarStore, memo: MemoListStore, selected: Binding<MainTab>, isCovered: Bool) {
        self.calendar = calendar
        self.memo = memo
        _selected = selected
        self.isCovered = isCovered
    }

    private var isCalendarVisible: Bool { selected == .calendar && !isCovered }
    /// 메모 탭이 보일 때마다 다시 불러온다 (Q-27: 화면에 들어올 때)
    private var isMemoVisible: Bool { selected == .memo && !isCovered }

    var body: some View {
        ZStack {
            ForEach(MainTab.allCases) { tab in
                content(for: tab)
                    .opacity(tab == selected ? 1 : 0)
                    .allowsHitTesting(tab == selected)
                    .accessibilityHidden(tab != selected)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            DuriseoBottomNav(items: MainTab.allCases.map(\.navItem), selectedID: selected.rawValue) { id in
                if let tab = MainTab(rawValue: id) {
                    selected = tab
                }
            }
        }
        // 시트는 하단 탭까지 덮는다 (SCREENS SCR-CAL-01 "연도와 월" 시트)
        .overlay { CalendarOverlays(store: calendar) }
        // 튜토리얼도 하단 탭까지 덮는다. 캘린더가 보일 때만 그린다 (FR-CAL-06)
        .overlayPreferenceValue(CoachMarkTargetKey.self) { anchors in
            if isCalendarVisible {
                CalendarTutorialOverlay(store: calendar, anchors: anchors, memoTabID: DuriseoBottomNav.coachMarkID(MainTab.memo.rawValue))
            }
        }
        .onAppear {
            if isCalendarVisible { calendar.send(.appeared) }
            if isMemoVisible { memo.send(.appeared) }
        }
        .onChange(of: isCalendarVisible) { _, visible in
            calendar.send(visible ? .appeared : .disappeared)
        }
        .onChange(of: isMemoVisible) { _, visible in
            if visible { memo.send(.appeared) }
        }
        .onChange(of: scenePhase) { old, phase in
            if old == .background, phase == .active {
                calendar.send(.becameActive)
                if isMemoVisible { memo.send(.becameActive) }
            }
        }
    }

    @ViewBuilder
    private func content(for tab: MainTab) -> some View {
        switch tab {
        case .calendar:
            CalendarView(store: calendar)
        case .memo:
            MemoListView(store: memo)
        }
    }
}
