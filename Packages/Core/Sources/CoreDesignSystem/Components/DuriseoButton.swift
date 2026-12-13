import SwiftUI

/// 버튼 (design-system "버튼", "다이얼로그", "게스트 안내 배너"). 모서리 `radius-md` 14, 글자 굵기 600.
public struct DuriseoButtonStyle: ButtonStyle {
    public enum Kind: Sendable {
        /// `ink-900` 채움 + `on-brand` (Google 로그인, 로그인해서 기록 지키기)
        case filled
        /// `surface-0` 면 + `line-200` 테두리 + `ink-900` (카카오 로그인, 다이얼로그 취소)
        case outline
        /// `surface-100` 면 + `ink-900` (게스트로 시작하기)
        case tonal
        /// `danger-700` 채움 + `on-brand` (파괴적 확인)
        case destructive
        /// `brand-500` 채움 + `on-brand` (다이얼로그 확인)
        case brand
    }

    /// 54: 시작·계정 화면 소셜 버튼 (보드 값, design-system "버튼") / 48: `size-button-md`
    public enum Height: Sendable {
        case social
        case medium

        var value: CGFloat {
            switch self {
            case .social: 54
            case .medium: DuriseoSize.buttonMedium
            }
        }

        /// 소셜 버튼 16, 그 밖 15 (보드 값)
        var textSize: CGFloat {
            switch self {
            case .social: 16
            case .medium: 15
            }
        }
    }

    private let kind: Kind
    private let height: Height

    public init(_ kind: Kind, height: Height = .medium) {
        self.kind = kind
        self.height = height
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .duriseoTextStyle(DuriseoTextStyle(size: height.textSize, lineHeight: height.textSize + 6, weight: 600, relativeTo: .body))
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity)
            .frame(height: height.value)
            .background(
                RoundedRectangle(cornerRadius: DuriseoRadius.md, style: .continuous)
                    .fill(background)
            )
            .overlay {
                if kind == .outline {
                    RoundedRectangle(cornerRadius: DuriseoRadius.md, style: .continuous)
                        .strokeBorder(DuriseoColor.line200, lineWidth: 1)
                }
            }
            .opacity(configuration.isPressed ? 0.85 : 1)
            .contentShape(RoundedRectangle(cornerRadius: DuriseoRadius.md, style: .continuous))
    }

    private var foreground: Color {
        switch kind {
        case .filled, .destructive, .brand: DuriseoColor.onBrand
        case .outline, .tonal: DuriseoColor.ink900
        }
    }

    private var background: Color {
        switch kind {
        case .filled: DuriseoColor.ink900
        case .outline: DuriseoColor.surface0
        case .tonal: DuriseoColor.surface100
        case .destructive: DuriseoColor.danger700
        case .brand: DuriseoColor.brand500
        }
    }
}

public extension ButtonStyle where Self == DuriseoButtonStyle {
    static func duriseo(_ kind: DuriseoButtonStyle.Kind, height: DuriseoButtonStyle.Height = .medium) -> DuriseoButtonStyle {
        DuriseoButtonStyle(kind, height: height)
    }
}
