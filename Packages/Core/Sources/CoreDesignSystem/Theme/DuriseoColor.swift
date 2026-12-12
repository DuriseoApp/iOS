import SwiftUI

// 디자인 토큰의 색 (Docs design/tokens.json `color`, $meta.updated 2026-10-18). /sync-tokens로 갱신한다.
// 이 파일의 값은 tokens.json에서 그대로 옮겼다. 값을 지어내지 않는다.

/// 토큰 색 하나의 원래 값(sRGB 0~255, 불투명도). 테스트와 휘도 계산에 쓴다.
public struct TokenColor: Equatable, Sendable {
    public let red: UInt8
    public let green: UInt8
    public let blue: UInt8
    public let opacity: Double

    public init(red: UInt8, green: UInt8, blue: UInt8, opacity: Double = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.opacity = opacity
    }

    public init(hex: UInt32, opacity: Double = 1) {
        self.init(red: UInt8((hex >> 16) & 0xff), green: UInt8((hex >> 8) & 0xff), blue: UInt8(hex & 0xff), opacity: opacity)
    }

    public var color: Color {
        Color(.sRGB, red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255, opacity: opacity)
    }

    /// WCAG 상대휘도 (0~1)
    public var relativeLuminance: Double {
        func channel(_ value: UInt8) -> Double {
            let c = Double(value) / 255
            return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(red) + 0.7152 * channel(green) + 0.0722 * channel(blue)
    }
}

/// 토큰 원래 값. 화면은 `DuriseoColor`를 쓴다.
enum TokenColors {
    static let brand50 = TokenColor(hex: 0xf3f0fd)  // brand-50 #f3f0fd
    static let brand100 = TokenColor(hex: 0xece6fc)  // brand-100 #ece6fc
    static let brand500 = TokenColor(hex: 0x6d4ae0)  // brand-500 #6d4ae0
    static let brand700 = TokenColor(hex: 0x4a2fc0)  // brand-700 #4a2fc0
    static let onBrand = TokenColor(hex: 0xffffff)  // on-brand #ffffff
    static let personMe = TokenColor(hex: 0xe0612f)  // person-me #e0612f
    static let personPartner = TokenColor(hex: 0x2f6fdb)  // person-partner #2f6fdb
    static let personTogether = TokenColor(hex: 0x6d4ae0)  // person-together #6d4ae0
    static let ink900 = TokenColor(hex: 0x1c1a22)  // ink-900 #1c1a22
    static let ink700 = TokenColor(hex: 0x4a4553)  // ink-700 #4a4553
    static let ink600 = TokenColor(hex: 0x5b5666)  // ink-600 #5b5666
    static let ink500 = TokenColor(hex: 0x77727f)  // ink-500 #77727f
    static let ink400 = TokenColor(hex: 0x8e8996)  // ink-400 #8e8996
    static let ink300 = TokenColor(hex: 0xb3aebb)  // ink-300 #b3aebb
    static let line300 = TokenColor(hex: 0xd9d4df)  // line-300 #d9d4df
    static let line200 = TokenColor(hex: 0xe6e2ea)  // line-200 #e6e2ea
    static let line100 = TokenColor(hex: 0xeeebf1)  // line-100 #eeebf1
    static let surface0 = TokenColor(hex: 0xffffff)  // surface-0 #ffffff
    static let surface50 = TokenColor(hex: 0xf7f6f9)  // surface-50 #f7f6f9
    static let surface100 = TokenColor(hex: 0xf5f3f7)  // surface-100 #f5f3f7
    static let scrim = TokenColor(red: 28, green: 26, blue: 34, opacity: 0.48)  // scrim rgba(28, 26, 34, 0.48)
    static let danger600 = TokenColor(hex: 0xc93545)  // danger-600 #c93545
    static let danger700 = TokenColor(hex: 0xb42335)  // danger-700 #b42335
    static let warning50 = TokenColor(hex: 0xfdf1e8)  // warning-50 #fdf1e8
    static let warning700 = TokenColor(hex: 0xa8411a)  // warning-700 #a8411a
    static let warning800 = TokenColor(hex: 0x8a3a12)  // warning-800 #8a3a12
    static let new600 = TokenColor(hex: 0xc9481a)  // new-600 #c9481a
    static let info700 = TokenColor(hex: 0x1f55b5)  // info-700 #1f55b5
    static let favorite600 = TokenColor(hex: 0xc27803)  // favorite-600 #c27803
}

/// 화면에서 쓰는 토큰 색. 숫자로 색을 만들지 말고 이것만 쓴다 (CONVENTIONS "SwiftUI").
public enum DuriseoColor {
    /// `brand-50` #f3f0fd
    public static let brand50 = TokenColors.brand50.color
    /// `brand-100` #ece6fc
    public static let brand100 = TokenColors.brand100.color
    /// `brand-500` #6d4ae0
    public static let brand500 = TokenColors.brand500.color
    /// `brand-700` #4a2fc0
    public static let brand700 = TokenColors.brand700.color
    /// `on-brand` #ffffff
    public static let onBrand = TokenColors.onBrand.color
    /// `person-me` #e0612f
    public static let personMe = TokenColors.personMe.color
    /// `person-partner` #2f6fdb
    public static let personPartner = TokenColors.personPartner.color
    /// `person-together` #6d4ae0
    public static let personTogether = TokenColors.personTogether.color
    /// `ink-900` #1c1a22
    public static let ink900 = TokenColors.ink900.color
    /// `ink-700` #4a4553
    public static let ink700 = TokenColors.ink700.color
    /// `ink-600` #5b5666
    public static let ink600 = TokenColors.ink600.color
    /// `ink-500` #77727f
    public static let ink500 = TokenColors.ink500.color
    /// `ink-400` #8e8996
    public static let ink400 = TokenColors.ink400.color
    /// `ink-300` #b3aebb
    public static let ink300 = TokenColors.ink300.color
    /// `line-300` #d9d4df
    public static let line300 = TokenColors.line300.color
    /// `line-200` #e6e2ea
    public static let line200 = TokenColors.line200.color
    /// `line-100` #eeebf1
    public static let line100 = TokenColors.line100.color
    /// `surface-0` #ffffff
    public static let surface0 = TokenColors.surface0.color
    /// `surface-50` #f7f6f9
    public static let surface50 = TokenColors.surface50.color
    /// `surface-100` #f5f3f7
    public static let surface100 = TokenColors.surface100.color
    /// `scrim` rgba(28, 26, 34, 0.48)
    public static let scrim = TokenColors.scrim.color
    /// `danger-600` #c93545
    public static let danger600 = TokenColors.danger600.color
    /// `danger-700` #b42335
    public static let danger700 = TokenColors.danger700.color
    /// `warning-50` #fdf1e8
    public static let warning50 = TokenColors.warning50.color
    /// `warning-700` #a8411a
    public static let warning700 = TokenColors.warning700.color
    /// `warning-800` #8a3a12
    public static let warning800 = TokenColors.warning800.color
    /// `new-600` #c9481a
    public static let new600 = TokenColors.new600.color
    /// `info-700` #1f55b5
    public static let info700 = TokenColors.info700.color
    /// `favorite-600` #c27803
    public static let favorite600 = TokenColors.favorite600.color
}

/// 우리 색상에서 고를 수 있는 12색 (tokens `color.pick`, FR-CAL-04). 순서대로 팔레트에 표시한다.
public enum PickPalette {
    public static let colors: [PickColor] = [
        PickColor(key: "pick-orange", token: TokenColor(hex: 0xe0612f)),  // 주황
        PickColor(key: "pick-rose", token: TokenColor(hex: 0xd6336c)),  // 로즈
        PickColor(key: "pick-amber", token: TokenColor(hex: 0xf59f00)),  // 앰버
        PickColor(key: "pick-mustard", token: TokenColor(hex: 0xb8860b)),  // 머스터드
        PickColor(key: "pick-green", token: TokenColor(hex: 0x2f9e44)),  // 초록
        PickColor(key: "pick-teal", token: TokenColor(hex: 0x0c8599)),  // 청록
        PickColor(key: "pick-blue", token: TokenColor(hex: 0x2f6fdb)),  // 파랑
        PickColor(key: "pick-purple", token: TokenColor(hex: 0x6d4ae0)),  // 보라
        PickColor(key: "pick-magenta", token: TokenColor(hex: 0xae3ec9)),  // 자주
        PickColor(key: "pick-brown", token: TokenColor(hex: 0x8d6e63)),  // 브라운
        PickColor(key: "pick-gray", token: TokenColor(hex: 0x868e96)),  // 회색
        PickColor(key: "pick-ink", token: TokenColor(hex: 0x1c1a22)),  // 먹색
    ]

    /// 서버 팔레트 키(ERD `space_members.color`)의 색. 모르는 키면 nil
    public static func color(for key: String) -> PickColor? {
        colors.first { $0.key == key }
    }
}
