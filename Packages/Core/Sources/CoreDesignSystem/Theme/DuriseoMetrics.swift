import SwiftUI

// 간격·크기·모서리·그림자 토큰 (tokens `space`, `size`, `radius`, `shadow`). 값은 pt.

/// `space-*` (space-7은 토큰에 없다)
public enum DuriseoSpacing {
    public static let space1: CGFloat = 4
    public static let space2: CGFloat = 8
    public static let space3: CGFloat = 12
    public static let space4: CGFloat = 16
    public static let space5: CGFloat = 20
    public static let space6: CGFloat = 24
    public static let space8: CGFloat = 32
}

/// `size-*`
public enum DuriseoSize {
    public static let touch: CGFloat = 44
    public static let icon: CGFloat = 24
    public static let buttonSmall: CGFloat = 44
    public static let buttonMedium: CGFloat = 48
    public static let buttonLarge: CGFloat = 56
    public static let input: CGFloat = 52
    public static let appBar: CGFloat = 64
    public static let bottomNav: CGFloat = 80
    public static let fab: CGFloat = 56
    public static let avatarSmall: CGFloat = 24
    public static let avatarMedium: CGFloat = 32
    public static let avatarLarge: CGFloat = 44
}

/// `radius-*`. `radius-full`(999)은 `Capsule`·`Circle`로 그린다
public enum DuriseoRadius {
    public static let xs: CGFloat = 6
    public static let sm: CGFloat = 12
    public static let md: CGFloat = 14
    public static let lg: CGFloat = 16
    public static let fab: CGFloat = 18
    public static let xl: CGFloat = 20
    public static let xxl: CGFloat = 24
    public static let full: CGFloat = 999
}

/// `shadow-*` (CSS `x y blur color`)
public struct DuriseoShadow: Equatable, Sendable {
    public let x: CGFloat
    public let y: CGFloat
    /// CSS blur 반경
    public let blur: CGFloat
    public let color: TokenColor

    /// `0 1px 3px rgba(28, 26, 34, 0.12)`
    public static let sm = DuriseoShadow(x: 0, y: 1, blur: 3, color: TokenColor(red: 28, green: 26, blue: 34, opacity: 0.12))
    /// `0 6px 16px rgba(28, 26, 34, 0.18)`
    public static let fab = DuriseoShadow(x: 0, y: 6, blur: 16, color: TokenColor(red: 28, green: 26, blue: 34, opacity: 0.18))
    /// `0 16px 40px rgba(28, 26, 34, 0.24)`
    public static let dialog = DuriseoShadow(x: 0, y: 16, blur: 40, color: TokenColor(red: 28, green: 26, blue: 34, opacity: 0.24))
}

public extension View {
    /// 그림자 토큰. SwiftUI `radius`는 CSS blur의 절반으로 옮긴다(가우시안 표준편차와 같은 값)
    func duriseoShadow(_ shadow: DuriseoShadow) -> some View {
        self.shadow(color: shadow.color.color, radius: shadow.blur / 2, x: shadow.x, y: shadow.y)
    }
}
