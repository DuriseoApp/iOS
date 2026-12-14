import SwiftUI

/// 코치 마크로 밝게 보일 곳 (design-system "튜토리얼 (코치 마크)"). 화면이 대상에 `.coachMarkTarget(_:)`로 표시하고,
/// 덮개를 그리는 쪽이 `overlayPreferenceValue(CoachMarkTargetKey.self)`로 위치를 읽는다
public struct CoachMarkTargetKey: PreferenceKey {
    public static let defaultValue: [String: Anchor<CGRect>] = [:]

    public static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { _, new in new }
    }
}

public extension View {
    func coachMarkTarget(_ id: String) -> some View {
        anchorPreference(key: CoachMarkTargetKey.self, value: .bounds) { [id: $0] }
    }
}

/// 튜토리얼 한 단계 (SCR-CAL-01, D-168): 하단 탭까지 화면 전체를 `scrim`으로 덮고 `hole`만 뚫는다(둘레 8).
/// 말풍선은 구멍 아래 12(구멍이 화면 아래쪽 반이면 위 12), 좌우 20 안쪽. 아무 곳이나 누르면 `onNext`, [건너뛰기]는 `onSkip`
public struct DuriseoCoachMark: View {
    /// 구멍 모서리: 대상 모양을 따른다 (달력 `radius-lg`, FAB `radius-fab`, 그 밖은 `radius-full`)
    public enum HoleShape: Equatable, Sendable {
        case rounded(CGFloat)
        case capsule
    }

    private let step: Int
    private let total: Int
    private let text: String
    private let hole: CGRect?
    private let shape: HoleShape
    private let onNext: () -> Void
    private let onSkip: () -> Void

    /// - Parameter hole: 대상의 테두리(덮개 좌표). nil이면 구멍 없이 말풍선을 가운데에 둔다
    public init(step: Int, total: Int, text: String, hole: CGRect?, shape: HoleShape, onNext: @escaping () -> Void, onSkip: @escaping () -> Void) {
        self.step = step
        self.total = total
        self.text = text
        self.hole = hole
        self.shape = shape
        self.onNext = onNext
        self.onSkip = onSkip
    }

    private enum Metrics {
        static let holeInset: CGFloat = 8
        static let bubbleGap: CGFloat = 12
        static let bubbleMargin: CGFloat = 20
        static let bubblePadding: CGFloat = 16
        static let skipMinWidth: CGFloat = 44
        static let skipTrailing: CGFloat = -8
        static let skipPadding: CGFloat = 8
    }

    public var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let expanded = hole?.insetBy(dx: -Metrics.holeInset, dy: -Metrics.holeInset)
            ZStack(alignment: .topLeading) {
                ScrimWithHole(hole: expanded, cornerRadius: cornerRadius(for: expanded))
                    .fill(DuriseoColor.scrim, style: FillStyle(eoFill: true))
                    .ignoresSafeArea()
                bubble
                    .frame(width: max(0, size.width - Metrics.bubbleMargin * 2))
                    .fixedSize(horizontal: false, vertical: true)
                    .alignmentGuide(.top) { dimensions in -bubbleTop(in: size, bubbleHeight: dimensions.height, hole: expanded) }
                    .alignmentGuide(.leading) { _ in -Metrics.bubbleMargin }
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture(perform: onNext)
        .animation(.default, value: step)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private func cornerRadius(for rect: CGRect?) -> CGFloat {
        guard let rect else { return 0 }
        switch shape {
        case .rounded(let radius): return radius
        case .capsule: return min(rect.width, rect.height) / 2
        }
    }

    /// 구멍이 화면 위쪽 반이면 아래에, 아래쪽 반이면 위에 둔다
    private func bubbleTop(in size: CGSize, bubbleHeight: CGFloat, hole: CGRect?) -> CGFloat {
        guard let hole else { return (size.height - bubbleHeight) / 2 }
        if hole.midY > size.height / 2 {
            return max(0, hole.minY - Metrics.bubbleGap - bubbleHeight)
        }
        return min(size.height - bubbleHeight, hole.maxY + Metrics.bubbleGap)
    }

    private var bubble: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("coachMark.progress \(String(step)) \(String(total))", bundle: .module)
                    .duriseoTextStyle(.caption)
                    .foregroundStyle(DuriseoColor.ink500)
                Spacer()
                Button(action: onSkip) {
                    Text("coachMark.skip", bundle: .module)
                        .duriseoTextStyle(.label)
                        .foregroundStyle(DuriseoColor.ink500)
                        .padding(.horizontal, Metrics.skipPadding)
                        .frame(minWidth: Metrics.skipMinWidth, minHeight: DuriseoSize.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, Metrics.skipTrailing)
            }
            Text(text)
                .duriseoTextStyle(.bodyMedium)
                .foregroundStyle(DuriseoColor.ink900)
                .fixedSize(horizontal: false, vertical: true)
                // 화면 낭독기는 문구를 두 번 누르면 다음 단계로 (덮개 누르기와 같음)
                .accessibilityAction { onNext() }
        }
        .padding(Metrics.bubblePadding)
        .background(RoundedRectangle(cornerRadius: DuriseoRadius.lg, style: .continuous).fill(DuriseoColor.surface0))
        .duriseoShadow(.dialog)
        .accessibilityElement(children: .contain)
    }
}

/// 화면 전체 사각형 + 구멍 (짝홀 채우기로 구멍이 비어 보인다)
private struct ScrimWithHole: Shape {
    var hole: CGRect?
    var cornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path(rect.insetBy(dx: -200, dy: -200))
        if let hole {
            path.addRoundedRect(in: hole, cornerSize: CGSize(width: cornerRadius, height: cornerRadius), style: .continuous)
        }
        return path
    }
}
