import SwiftUI
import UIKit

/// 글자 스타일 토큰 (tokens `typography.*`, `font`). 화면에는 `.duriseoTextStyle(_:)`으로 쓴다.
/// 글꼴은 앱에 넣은 IBM Plex Sans KR·Mono이고, 등록 전이거나 없으면 시스템 글꼴로 그려진다 (`DuriseoFonts.register()`).
public struct DuriseoTextStyle: Equatable, Sendable {
    public enum Family: Equatable, Sendable {
        case sans
        case mono
    }

    public let size: CGFloat
    public let lineHeight: CGFloat
    /// CSS 굵기 (400, 500, 600, 700)
    public let weight: Int
    /// 자간(em). 토큰에 없으면 0 (CSS 기본값)
    public let letterSpacingEm: CGFloat
    public let family: Family
    /// 다이내믹 타입으로 함께 커질 기준 스타일
    let relativeTo: Scale

    /// `Font.TextStyle` 대신 쓰는 값 (`Sendable`로 두려고)
    enum Scale: Equatable, Sendable {
        case largeTitle, title, title2, headline, subheadline, body, callout, footnote, caption, caption2

        var uiTextStyle: UIFont.TextStyle {
            switch self {
            case .largeTitle: .largeTitle
            case .title: .title1
            case .title2: .title2
            case .headline: .headline
            case .subheadline: .subheadline
            case .body: .body
            case .callout: .callout
            case .footnote: .footnote
            case .caption: .caption1
            case .caption2: .caption2
            }
        }

        var textStyle: Font.TextStyle {
            switch self {
            case .largeTitle: .largeTitle
            case .title: .title
            case .title2: .title2
            case .headline: .headline
            case .subheadline: .subheadline
            case .body: .body
            case .callout: .callout
            case .footnote: .footnote
            case .caption: .caption
            case .caption2: .caption2
            }
        }
    }

    init(size: CGFloat, lineHeight: CGFloat, weight: Int, letterSpacingEm: CGFloat = 0, family: Family = .sans, relativeTo: Scale) {
        self.size = size
        self.lineHeight = lineHeight
        self.weight = weight
        self.letterSpacingEm = letterSpacingEm
        self.family = family
        self.relativeTo = relativeTo
    }

    /// 같은 스타일에서 굵기만 바꾼 것 (예: 하단 탭 선택 라벨 12/700)
    public func with(weight: Int) -> DuriseoTextStyle {
        DuriseoTextStyle(size: size, lineHeight: lineHeight, weight: weight, letterSpacingEm: letterSpacingEm, family: family, relativeTo: relativeTo)
    }

    /// 같은 스타일에서 행간만 바꾼 것 (예: 스낵바 14/21)
    public func with(lineHeight: CGFloat) -> DuriseoTextStyle {
        DuriseoTextStyle(size: size, lineHeight: lineHeight, weight: weight, letterSpacingEm: letterSpacingEm, family: family, relativeTo: relativeTo)
    }

    /// 등록된 글꼴의 PostScript 이름
    public var fontName: String { DuriseoFonts.postScriptName(family: family, weight: weight) }

    public var font: Font { .custom(fontName, size: size, relativeTo: relativeTo.textStyle) }

    /// UIKit용 글꼴. 다이내믹 타입으로 기준 스타일과 함께 커진다 (광고 카드처럼 UIKit으로 그리는 곳)
    public var uiFont: UIFont {
        let base = UIFont(name: fontName, size: size) ?? .systemFont(ofSize: size, weight: weight >= 700 ? .bold : weight >= 600 ? .semibold : weight >= 500 ? .medium : .regular)
        return UIFontMetrics(forTextStyle: relativeTo.uiTextStyle).scaledFont(for: base)
    }

    /// 자간(pt) = em × 크기
    public var tracking: CGFloat { letterSpacingEm * size }

    /// SwiftUI 줄 사이 간격 = 토큰 행간 − 글꼴 자체 줄 높이
    public var lineSpacing: CGFloat {
        let uiFont = UIFont(name: fontName, size: size) ?? .systemFont(ofSize: size)
        return max(0, lineHeight - uiFont.lineHeight)
    }

    public static let display = DuriseoTextStyle(size: 40, lineHeight: 46, weight: 700, letterSpacingEm: -0.02, relativeTo: .largeTitle)
    public static let headline = DuriseoTextStyle(size: 26, lineHeight: 35, weight: 700, letterSpacingEm: -0.01, relativeTo: .title)
    public static let titleLarge = DuriseoTextStyle(size: 22, lineHeight: 30, weight: 700, letterSpacingEm: -0.01, relativeTo: .title2)
    public static let titleMedium = DuriseoTextStyle(size: 17, lineHeight: 24, weight: 700, relativeTo: .headline)
    public static let titleSmall = DuriseoTextStyle(size: 15, lineHeight: 22, weight: 700, relativeTo: .subheadline)
    public static let bodyLarge = DuriseoTextStyle(size: 16, lineHeight: 24, weight: 400, relativeTo: .body)
    public static let bodyMedium = DuriseoTextStyle(size: 15, lineHeight: 24, weight: 400, relativeTo: .body)
    public static let bodySmall = DuriseoTextStyle(size: 14, lineHeight: 22, weight: 400, relativeTo: .callout)
    public static let label = DuriseoTextStyle(size: 13, lineHeight: 18, weight: 600, relativeTo: .footnote)
    public static let caption = DuriseoTextStyle(size: 12, lineHeight: 16, weight: 500, relativeTo: .caption)
    public static let micro = DuriseoTextStyle(size: 11, lineHeight: 14, weight: 600, relativeTo: .caption2)
    public static let codeLarge = DuriseoTextStyle(size: 26, lineHeight: 32, weight: 500, letterSpacingEm: 0.04, family: .mono, relativeTo: .title)
    public static let codeMedium = DuriseoTextStyle(size: 24, lineHeight: 30, weight: 500, family: .mono, relativeTo: .title)
}

public extension View {
    /// 글자 스타일 토큰을 적용한다 (글꼴, 자간, 행간)
    func duriseoTextStyle(_ style: DuriseoTextStyle) -> some View {
        font(style.font)
            .tracking(style.tracking)
            .lineSpacing(style.lineSpacing)
    }
}
