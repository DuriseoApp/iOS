import CoreDesignSystem
import Domain
import Foundation

/// 로그인 뒤 갈 곳 (FR-AUTH-02 AC1·AC2, SCREENS SCR-START-01 "동작").
/// 커플 연결 화면은 단위 3이라, 그 전까지 앱은 `.coupleConnect`도 캘린더로 보낸다 (단위 2 "하지 않는 것").
public enum LoginDestination: Equatable, Sendable {
    /// 게스트·기존 회원
    case calendar
    /// 새로 가입한 소셜 회원 → SCR-COUPLE-01
    case coupleConnect
}

/// SCR-START-01 상태
public struct StartState: Equatable, Sendable {
    /// 이 기기에서 마지막으로 성공한 소셜 수단. 그 버튼에 "최근 사용" 배지 (FR-AUTH-10 AC1·AC2)
    public var lastUsed: SocialProvider?
    /// 다른 수단 확인 다이얼로그: 누른 수단 (FR-AUTH-10 AC3)
    public var otherMethodPressed: SocialProvider?
    /// 요청 중 덮개 (SCREENS 공통 "요청 중")
    public var isLoading = false
    public var snackbar: SnackbarMessage?

    public init(lastUsed: SocialProvider? = nil, otherMethodPressed: SocialProvider? = nil, isLoading: Bool = false, snackbar: SnackbarMessage? = nil) {
        self.lastUsed = lastUsed
        self.otherMethodPressed = otherMethodPressed
        self.isLoading = isLoading
        self.snackbar = snackbar
    }
}

public enum StartIntent: Sendable {
    case tapSocial(SocialProvider)
    case confirmOtherMethod
    case cancelOtherMethod
    case tapGuest
    /// 화면이 SDK에서 받은 결과
    case socialTokenReceived(SocialProvider, String)
    case socialSignInCancelled
    case socialSignInFailed
    case snackbarDismissed
}

public enum StartEffect: Equatable, Sendable {
    /// 화면이 소셜 SDK 로그인 창을 연다 (단위 2 결정 5)
    case requestSocialToken(SocialProvider)
    case signedIn(LoginDestination)
}
