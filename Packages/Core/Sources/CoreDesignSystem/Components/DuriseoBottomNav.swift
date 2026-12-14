import SwiftUI

/// 하단 탭의 칸 하나
public struct DuriseoBottomNavItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let icon: DuriseoIcon

    public init(id: String, title: String, icon: DuriseoIcon) {
        self.id = id
        self.title = title
        self.icon = icon
    }
}

/// 하단 탭 (D-30, design-system "하단 탭", 보드 `Memo.dc.html` 104~112행).
/// 바 높이 80은 내용 높이이고, 홈 인디케이터 영역은 그 아래에 같은 배경으로 더한다.
public struct DuriseoBottomNav: View {
    private let items: [DuriseoBottomNavItem]
    private let selectedID: String
    private let onSelect: (String) -> Void

    public init(items: [DuriseoBottomNavItem], selectedID: String, onSelect: @escaping (String) -> Void) {
        self.items = items
        self.selectedID = selectedID
        self.onSelect = onSelect
    }

    /// 보드 값 (design-system "하단 탭" 표): 알약 56×30(모서리 15 = 높이의 절반), 아이콘 22, 위 테두리 1
    private enum Metrics {
        static let pillWidth: CGFloat = 56
        static let pillHeight: CGFloat = 30
        static let iconSize: CGFloat = 22
        static let topBorder: CGFloat = 1
    }

    public var body: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                tab(item, selected: item.id == selectedID)
            }
        }
        .frame(height: DuriseoSize.bottomNav)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(DuriseoColor.line100)
                .frame(height: Metrics.topBorder)
        }
        .background(DuriseoColor.surface0.ignoresSafeArea(edges: .bottom))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(String(localized: "bottomNav.accessibilityLabel", bundle: .module))
    }

    /// 하단 탭 칸의 코치 마크 대상 이름
    public static func coachMarkID(_ itemID: String) -> String { "bottomNav.\(itemID)" }

    private func tab(_ item: DuriseoBottomNavItem, selected: Bool) -> some View {
        Button {
            onSelect(item.id)
        } label: {
            VStack(spacing: DuriseoSpacing.space1) {
                ZStack {
                    Capsule()
                        .fill(selected ? DuriseoColor.brand100 : Color.clear)
                        .frame(width: Metrics.pillWidth, height: Metrics.pillHeight)
                    item.icon.image
                        .resizable()
                        .frame(width: Metrics.iconSize, height: Metrics.iconSize)
                        .foregroundStyle(selected ? DuriseoColor.brand700 : DuriseoColor.ink500)
                        .accessibilityHidden(true)
                }
                Text(item.title)
                    .duriseoTextStyle(selected ? DuriseoTextStyle.caption.with(weight: 700) : .caption)
                    .foregroundStyle(selected ? DuriseoColor.ink900 : DuriseoColor.ink500)
                    .lineLimit(1)
            }
            // 튜토리얼 구멍은 탭 칸 전체가 아니라 아이콘 알약과 이름을 감싼다 (SCREENS SCR-CAL-01 "튜토리얼" 4단계)
            .coachMarkTarget(Self.coachMarkID(item.id))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

#Preview("하단 탭 캘린더 선택") {
    VStack {
        Spacer()
        DuriseoBottomNav(
            items: [
                DuriseoBottomNavItem(id: "calendar", title: "캘린더", icon: .tabCalendar),
                DuriseoBottomNavItem(id: "memo", title: "메모", icon: .tabMemo),
            ],
            selectedID: "calendar",
            onSelect: { _ in }
        )
    }
    .onAppear { DuriseoFonts.register() }
}

#Preview("하단 탭 메모 선택") {
    VStack {
        Spacer()
        DuriseoBottomNav(
            items: [
                DuriseoBottomNavItem(id: "calendar", title: "캘린더", icon: .tabCalendar),
                DuriseoBottomNavItem(id: "memo", title: "메모", icon: .tabMemo),
            ],
            selectedID: "memo",
            onSelect: { _ in }
        )
    }
    .onAppear { DuriseoFonts.register() }
}
