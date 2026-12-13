import Foundation

/// 로그인 수단 (API.md 3.1 `provider`). iOS는 Apple 로그인이 없다 (D-191).
public enum SocialProvider: String, Codable, CaseIterable, Sendable {
    case google = "GOOGLE"
    case kakao = "KAKAO"
}

/// 서버가 준 토큰 (API.md 3.1 `AuthTokens`). 설명 문자열에 토큰 값을 남기지 않는다 (NFR-SEC-01).
public struct AuthTokens: Codable, Equatable, Sendable, CustomStringConvertible, CustomDebugStringConvertible {
    public let accessToken: String
    public let accessTokenExpiresAt: Date
    public let refreshToken: String
    public let refreshTokenExpiresAt: Date
    public let isNewUser: Bool

    public init(accessToken: String, accessTokenExpiresAt: Date, refreshToken: String, refreshTokenExpiresAt: Date, isNewUser: Bool) {
        self.accessToken = accessToken
        self.accessTokenExpiresAt = accessTokenExpiresAt
        self.refreshToken = refreshToken
        self.refreshTokenExpiresAt = refreshTokenExpiresAt
        self.isNewUser = isNewUser
    }

    public var description: String {
        "AuthTokens(accessToken: ***, refreshToken: ***, accessTokenExpiresAt: \(accessTokenExpiresAt), isNewUser: \(isNewUser))"
    }

    public var debugDescription: String { description }
}

/// 토큰 저장소 (NFR-SEC-01). 구현은 `DataLocal`의 Keychain 저장소다.
/// 요청마다 읽으므로 `current()`는 메모리에서 바로 돌려준다.
public protocol TokenStorage: Sendable {
    func current() -> AuthTokens?
    func save(_ tokens: AuthTokens) throws
    func clear()
}

/// 세션이 서버 쪽에서 끝난 이유 (API.md 1장)
public enum SessionEndReason: Equatable, Sendable {
    /// 다른 기기에서 같은 계정으로 로그인함 (`SESSION_REPLACED`, D-51). 시작 화면에 안내를 보여 준다
    case replaced
    /// 그 밖의 무효 (`SESSION_INVALID`, Kakao 연결 끊기 탈퇴 D-87 포함). 안내 없이 시작 화면
    case invalid
}

/// 서버가 세션을 끝냈을 때 기기 데이터를 정리하고 앱에 알린다. 구현은 `DataRepository`의 `SessionManager`.
/// 클라이언트(`DataRemote`)가 401 `SESSION_*`를 받으면 부른다.
public protocol SessionEnding: Sendable {
    func endSession(_ reason: SessionEndReason) async
}

/// 로그인 뒤 갈 곳을 고르는 데 쓰는 결과 (FR-AUTH-02 AC1)
public struct LoginResult: Equatable, Sendable {
    public let isNewUser: Bool

    public init(isNewUser: Bool) {
        self.isNewUser = isNewUser
    }
}

/// 로그인·로그아웃·탈퇴 (FR-AUTH-01~06·10). 쓰기는 모두 온라인에서만 한다 (NFR-OFF-02).
public protocol AuthRepository: Sendable {
    /// Keychain에 토큰이 있는지 = 로그인 상태 (단위 2 결정 3)
    var isSignedIn: Bool { get }
    /// 이 기기에서 마지막으로 로그인에 성공한 소셜 수단 (FR-AUTH-10, Q-25)
    var lastSignInProvider: SocialProvider? { get }
    /// 서버가 세션을 끝낸 일 (기기 데이터는 이미 지워진 뒤)
    func sessionEvents() -> AsyncStream<SessionEndReason>

    func startAsGuest() async throws(DataError) -> LoginResult
    func signIn(provider: SocialProvider, token: String) async throws(DataError) -> LoginResult
    /// 게스트를 회원으로 바꾼다. 토큰은 그대로 (API 4.3)
    func link(provider: SocialProvider, token: String) async throws(DataError)
    /// 게스트 기록을 지우고 그 소셜 계정으로 로그인한다 (API 4.7, D-67)
    func switchAccount(provider: SocialProvider, token: String) async throws(DataError) -> LoginResult
    func logout() async throws(DataError)
    func withdraw() async throws(DataError)
}

/// 소셜 SDK의 로그인 상태를 지운다 (로그아웃·탈퇴·세션 끊김). 구현은 앱이 넣는다 (`CoreCommon`)
public protocol SocialSessionClearing: Sendable {
    func clearSocialSessions() async
}
