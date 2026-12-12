import CoreDesignSystem
import SwiftUI

/// 하단 탭과 탭 내용 (D-30). 탭 내용은 기능 단위(캘린더 4, 메모 6) 전까지 문구 없는 빈 자리표시다.
/// 두 탭을 모두 만들어 두고 보이는 것만 바꿔서, 탭을 오가도 각 탭의 상태가 남는다.
struct MainView: View {
    @State private var selected = MainTab.initial

    var body: some View {
        ZStack {
            ForEach(MainTab.allCases) { tab in
                TabPlaceholder()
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
    }
}

/// 기능 화면이 들어올 자리 (문서에 없는 문구를 만들지 않으려고 비워 둔다)
private struct TabPlaceholder: View {
    var body: some View {
        DuriseoColor.surface0
            .ignoresSafeArea(edges: .top)
    }
}

#Preview("메인 하단 탭") {
    MainView()
        .onAppear { DuriseoFonts.register() }
}
