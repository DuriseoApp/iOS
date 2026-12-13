import SwiftUI

/// 앱바 (높이 64, tokens `size-app-bar`)
public struct DuriseoAppBar: View {
    public enum Style {
        /// 전체 메뉴: 왼쪽 제목(22/700, `title-lg`) + 오른쪽 닫기 (`Menu.dc.html` 18~23행)
        case leadingTitleClose
        /// 하위 화면: 왼쪽 뒤로 가기 + 가운데 제목(17/700, `title-md`) (`Account.dc.html` 18~24행)
        case backCenteredTitle
    }

    private let title: String
    private let style: Style
    private let action: () -> Void

    public init(title: String, style: Style, action: @escaping () -> Void) {
        self.title = title
        self.style = style
        self.action = action
    }

    public var body: some View {
        HStack(spacing: 0) {
            switch style {
            case .leadingTitleClose:
                Text(title)
                    .duriseoTextStyle(.titleLarge)
                    .foregroundStyle(DuriseoColor.ink900)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.leading, DuriseoSpacing.space3)
                Spacer(minLength: 0)
                iconButton(.close, label: "nav.close")
            case .backCenteredTitle:
                iconButton(.back, label: "nav.back")
                Spacer(minLength: 0)
                Text(title)
                    .duriseoTextStyle(.titleMedium)
                    .foregroundStyle(DuriseoColor.ink900)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Color.clear.frame(width: Metrics.button, height: Metrics.button).accessibilityHidden(true)
            }
        }
        .padding(.horizontal, DuriseoSpacing.space2)
        .frame(height: DuriseoSize.appBar)
    }

    private func iconButton(_ icon: DuriseoIcon, label: LocalizedStringKey) -> some View {
        Button(action: action) {
            icon.image
                .resizable()
                .frame(width: DuriseoSize.icon, height: DuriseoSize.icon)
                .foregroundStyle(DuriseoColor.ink900)
                .frame(width: Metrics.button, height: Metrics.button)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label, bundle: .module))
    }

    private enum Metrics {
        static let button: CGFloat = 48
    }
}

/// 게스트 안내 배너 (design-system "게스트 안내 배너"). 전체 메뉴는 버튼이 있고 계정 화면은 없다
public struct DuriseoGuestBanner: View {
    private let title: String
    private let message: String
    private let actionTitle: String?
    private let action: (() -> Void)?

    public init(title: String, message: String, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.title = title
        self.message = message
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: DuriseoSpacing.space3) {
                DuriseoIcon.info.image
                    .resizable()
                    .frame(width: 22, height: 22)
                    .foregroundStyle(DuriseoColor.warning800)
                    .padding(.top, 1)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DuriseoSpacing.space1) {
                    Text(title)
                        .duriseoTextStyle(.titleSmall)
                        .accessibilityAddTraits(.isHeader)
                    Text(message)
                        .duriseoTextStyle(DuriseoTextStyle(size: 13, lineHeight: 20.8, weight: 400, relativeTo: .footnote))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(DuriseoColor.warning800)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            if let actionTitle, let action {
                Button(action: action) { Text(actionTitle) }
                    .buttonStyle(.duriseo(.filled))
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: DuriseoRadius.xl, style: .continuous)
                .fill(DuriseoColor.warning50)
        )
    }
}
