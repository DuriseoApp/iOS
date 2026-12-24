import SwiftUI

/// 하단 시트 (design-system "연결 완료 시트"·"처음 만난 날 선택 시트": 위 모서리 24, 손잡이 36×4, 면 `surface-0`).
/// 시스템 `.sheet`를 쓰지 않고 화면 위에 그린다 (CONVENTIONS "SwiftUI": 하단 탭 위에 떠야 함).
/// `onDismiss`가 nil이면 뒤 막을 눌러도 닫히지 않는다 (FR-COUPLE-03 AC4)
public struct DuriseoBottomSheet<Content: View>: View {
    private let spacing: CGFloat
    private let padding: EdgeInsets
    private let onDismiss: (() -> Void)?
    private let content: Content

    public init(spacing: CGFloat, padding: EdgeInsets = DuriseoBoard.Sheet.padding, onDismiss: (() -> Void)?, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.padding = padding
        self.onDismiss = onDismiss
        self.content = content()
    }

    public var body: some View {
        ZStack(alignment: .bottom) {
            DuriseoColor.scrim
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { onDismiss?() }
                .accessibilityHidden(onDismiss == nil)
                .accessibilityLabel(Text("nav.close", bundle: .module))
                .accessibilityAddTraits(.isButton)

            VStack(alignment: .leading, spacing: spacing) {
                Capsule()
                    .fill(DuriseoColor.line300)
                    .frame(width: DuriseoBoard.Sheet.handle.width, height: DuriseoBoard.Sheet.handle.height)
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
                content
            }
            .padding(padding)
            .frame(maxWidth: .infinity)
            .background(
                UnevenRoundedRectangle(topLeadingRadius: DuriseoRadius.xxl, topTrailingRadius: DuriseoRadius.xxl, style: .continuous)
                    .fill(DuriseoColor.surface0)
                    .ignoresSafeArea(edges: .bottom)
            )
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}

/// 큰 버튼 (높이 56, 모서리 16, `brand-500` 면, 글자 16 / 700). 꺼지면 `line-100` 면 + `ink-500` 글자
/// ([시작하기], [저장], [연결 확인하기], [연결하고 시작하기] — design-system "초대코드 패널"·"연결 완료 시트")
public struct DuriseoPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .duriseoTextStyle(.primaryButton)
            .foregroundStyle(isEnabled ? DuriseoColor.onBrand : DuriseoColor.ink500)
            .frame(maxWidth: .infinity)
            .frame(height: DuriseoSize.buttonLarge)
            .background(
                RoundedRectangle(cornerRadius: DuriseoBoard.Couple.bigButtonRadius, style: .continuous)
                    .fill(isEnabled ? DuriseoColor.brand500 : DuriseoColor.line100)
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
            .contentShape(RoundedRectangle(cornerRadius: DuriseoBoard.Couple.bigButtonRadius, style: .continuous))
    }
}

public extension ButtonStyle where Self == DuriseoPrimaryButtonStyle {
    static var duriseoPrimary: DuriseoPrimaryButtonStyle { DuriseoPrimaryButtonStyle() }
}

/// 떨어진 두 원 그림 164×56 (`Connect.dc.html` 26~29행). 브랜드 고정색 (`person-me`·`person-partner`), 점선 `ink-300`
public struct DuriseoCoupleMarks: View {
    public init() {}

    public var body: some View {
        Canvas { context, size in
            let scale = size.width / DuriseoBoard.Couple.marks.width
            let radius = 26 * scale
            context.fill(Path(ellipseIn: CGRect(x: 2 * scale, y: 2 * scale, width: radius * 2, height: radius * 2)), with: .color(DuriseoColor.personMe))
            context.fill(Path(ellipseIn: CGRect(x: 110 * scale, y: 2 * scale, width: radius * 2, height: radius * 2)), with: .color(DuriseoColor.personPartner))
            var line = Path()
            line.move(to: CGPoint(x: 62 * scale, y: 28 * scale))
            line.addLine(to: CGPoint(x: 102 * scale, y: 28 * scale))
            context.stroke(line, with: .color(DuriseoColor.ink300), style: StrokeStyle(lineWidth: 2.5 * scale, lineCap: .round, dash: [2 * scale, 8 * scale]))
        }
        .frame(width: DuriseoBoard.Couple.marks.width, height: DuriseoBoard.Couple.marks.height)
        .accessibilityHidden(true)
    }
}

/// 초대코드 칸 6개 (design-system "초대코드 패널"·"초대코드 입력 칸")
public struct DuriseoCodeBoxes: View {
    public enum Style: Equatable, Sendable {
        /// SCR-COUPLE-02: 42×56, 면 `surface-0`, `code-lg`
        case display
        /// SCR-COUPLE-03: 높이 58, 폭 나눔, `code-md`. `current`는 지금 칸, `hasError`면 채운 칸 테두리가 `danger-600`
        case entry(current: Int?, hasError: Bool)
    }

    private let characters: [Character?]
    private let style: Style

    public init(code: String, style: Style) {
        let chars = Array(code.prefix(6))
        characters = (0..<6).map { $0 < chars.count ? chars[$0] : nil }
        self.style = style
    }

    public var body: some View {
        HStack(spacing: DuriseoSpacing.space2) {
            ForEach(0..<6, id: \.self) { index in
                box(index)
            }
        }
    }

    @ViewBuilder
    private func box(_ index: Int) -> some View {
        let text = Text(characters[index].map { String($0) } ?? " ")
        switch style {
        case .display:
            text
                .duriseoTextStyle(.codeLarge)
                .foregroundStyle(DuriseoColor.ink900)
                .frame(width: DuriseoBoard.Couple.codeBox.width, height: DuriseoBoard.Couple.codeBox.height)
                .background(RoundedRectangle(cornerRadius: DuriseoRadius.sm, style: .continuous).fill(DuriseoColor.surface0))
        case .entry(let current, let hasError):
            let filled = characters[index] != nil
            let isCurrent = current == index
            let border: Color = isCurrent ? DuriseoColor.brand500 : (filled ? (hasError ? DuriseoColor.danger600 : DuriseoColor.line300) : DuriseoColor.surface100)
            text
                .duriseoTextStyle(.codeMedium)
                .foregroundStyle(DuriseoColor.ink900)
                .frame(maxWidth: .infinity)
                .frame(height: DuriseoBoard.Couple.entryBoxHeight)
                .background(RoundedRectangle(cornerRadius: DuriseoRadius.sm, style: .continuous).fill(filled && !isCurrent ? DuriseoColor.surface0 : DuriseoColor.surface100))
                .overlay(RoundedRectangle(cornerRadius: DuriseoRadius.sm, style: .continuous).strokeBorder(border, lineWidth: isCurrent ? 2 : 1))
        }
    }
}
