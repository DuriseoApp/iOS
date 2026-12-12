import SwiftUI

/// 스낵바 (design-system "스낵바", SCREENS 공통 "스낵바"). 문구 한 줄만, 행동 버튼 없음.
/// 위치는 부르는 화면이 정한다: 하단 탭이 있는 화면은 바닥에서 96, 없는 화면은 위에서 40 (D-126). 좌우 16은 이 뷰가 띄운다.
public struct DuriseoSnackbar: View {
    private let message: String

    public init(message: String) {
        self.message = message
    }

    /// 보드 값: 위아래 안쪽 여백 14, 글자 14/400 행간 21
    private enum Metrics {
        static let verticalPadding: CGFloat = 14
        static let lineHeight: CGFloat = 21
    }

    public var body: some View {
        Text(message)
            .duriseoTextStyle(DuriseoTextStyle.bodySmall.with(lineHeight: Metrics.lineHeight))
            .foregroundStyle(DuriseoColor.onBrand)
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, Metrics.verticalPadding)
            .padding(.horizontal, DuriseoSpacing.space4)
            .background(
                RoundedRectangle(cornerRadius: DuriseoRadius.md, style: .continuous)
                    .fill(DuriseoColor.ink900)
            )
            .duriseoShadow(.fab)
            .padding(.horizontal, DuriseoSpacing.space4)
            .accessibilityElement(children: .combine)
            .onAppear {
                // 나타나면 VoiceOver가 읽는다 (보드 role="status")
                AccessibilityNotification.Announcement(message).post()
            }
    }
}

#Preview("스낵바") {
    VStack {
        DuriseoSnackbar(message: DataErrorPreview.offline)
            .padding(.top, 40)
        Spacer()
    }
    .onAppear { DuriseoFonts.register() }
}

private enum DataErrorPreview {
    static let offline = String(localized: "error.offline", bundle: .module)
}
