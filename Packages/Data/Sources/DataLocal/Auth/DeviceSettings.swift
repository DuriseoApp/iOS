import Domain
import Foundation

/// 이 기기에만 두는 설정 (UserDefaults). 로그아웃·탈퇴해도 지우지 않는다 (FR-AUTH-10 AC3: 최근 사용 표시는 기기 단위)
public final class DeviceSettings: @unchecked Sendable {
    // UserDefaults는 스레드 안전하다
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// 이 기기에서 마지막으로 로그인에 성공한 소셜 수단 (FR-AUTH-10, Q-25)
    public var lastSignInProvider: SocialProvider? {
        get { defaults.string(forKey: Self.lastProviderKey).flatMap(SocialProvider.init(rawValue:)) }
        set { defaults.set(newValue?.rawValue, forKey: Self.lastProviderKey) }
    }

    static let lastProviderKey = "duriseo.lastSignInProvider"
}
