import SwiftUI

/// 우리 색상에서 고를 수 있는 색 하나. `key`는 서버 팔레트 키 그대로(`pick-orange` 등, ERD `space_members.color`).
public struct PickColor: Identifiable, Equatable, Sendable {
    public let key: String
    public let token: TokenColor

    public var id: String { key }
    public var color: Color { token.color }
    /// 화면 낭독기와 팔레트에 쓰는 이름 (tokens `pick[].label`, 문구는 String Catalog)
    public var label: String { Bundle.module.localizedString(forKey: key, value: nil, table: nil) }
}

/// 나·상대·함께의 사람 색 (FR-CAL-04, tokens `person-*`). 실제 값은 단위 3에서 서버 값으로 바꿔 넣는다.
public struct PersonColors: Equatable, Sendable {
    public let me: TokenColor
    public let partner: TokenColor
    public let together: TokenColor

    public init(me: TokenColor, partner: TokenColor, together: TokenColor) {
        self.me = me
        self.partner = partner
        self.together = together
    }

    /// 토큰 기본값 `person-me`, `person-partner`, `person-together`
    public static let `default` = PersonColors(me: TokenColors.personMe, partner: TokenColors.personPartner, together: TokenColors.personTogether)
}

private struct PersonColorsKey: EnvironmentKey {
    static let defaultValue = PersonColors.default
}

public extension EnvironmentValues {
    /// 화면에 쓰는 사람 색. 기본값은 토큰 값이다
    var personColors: PersonColors {
        get { self[PersonColorsKey.self] }
        set { self[PersonColorsKey.self] = newValue }
    }
}

/// 사람 색 위 글자(아바타 "나/너")의 색: WCAG 상대휘도가 0.2보다 크면 `ink-900`, 아니면 흰색 (design-system "사람 색 규칙", SCREENS 공통 "아바타 글자색").
public func onPersonColor(_ background: TokenColor) -> Color {
    background.relativeLuminance > 0.2 ? DuriseoColor.ink900 : DuriseoColor.onBrand
}

public extension PersonColors {
    /// 서버 팔레트 키로 만든다 (FR-CAL-04 AC1). 모르는 키나 없는 값은 그 대상의 기본 사람 색으로 그린다 (API.md 3.2 "앱 동작")
    init(myKey: String?, partnerKey: String?, togetherKey: String?) {
        self.init(
            me: PickPalette.token(for: myKey) ?? TokenColors.personMe,
            partner: PickPalette.token(for: partnerKey) ?? TokenColors.personPartner,
            together: PickPalette.token(for: togetherKey) ?? TokenColors.personTogether
        )
    }
}

public extension PickPalette {
    static func token(for key: String?) -> TokenColor? {
        guard let key else { return nil }
        return colors.first { $0.key == key }?.token
    }
}
