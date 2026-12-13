import Foundation

/// 광고를 어떻게 보여 줄지 (PRD D-195, FR-AD-04). 값은 `Config/<구성>.xcconfig`의 `DURISEO_ADS_MODE`.
public enum AdsMode: String, Sendable {
    /// Debug: Google 공개 테스트 광고
    case test
    /// NoAdsDebug: 광고 SDK 초기화·요청·광고 자리 모두 없음
    case off = "none"
    /// Release: 실제 광고
    case real
}

/// 빌드 구성마다 다른 설정값 (docs/ARCHITECTURE.md 6장).
/// `Config/Secrets.xcconfig` → `Info.plist`(`project.yml`의 `info.properties`) → 여기. 패키지 타깃은 xcconfig를 못 읽어서 앱이 만들어 넘긴다.
public struct AppConfig: Equatable, Sendable {
    /// 서버 호스트(`https://` 없이). 비어 있으면(CI 빌드) 서버를 부르지 않고 `INTERNAL_ERROR`로 실패한다
    public let apiHost: String
    public let adsMode: AdsMode
    /// `CFBundleShortVersionString` (공통 헤더 `X-App-Version`)
    public let appVersion: String
    /// `CFBundleVersion` (공통 헤더 `X-App-Build`, 정수만 쓴다 D-194)
    public let appBuild: String
    /// Google 로그인 iOS 클라이언트 ID. 비어 있으면 Google 로그인을 할 수 없다 (단위 2 결정 5)
    public let googleClientID: String
    /// 서버(웹) 클라이언트 ID. ID 토큰의 대상(aud)이 서버가 되게 한다
    public let googleServerClientID: String
    /// 카카오 네이티브 앱 키. 비어 있으면 카카오 SDK를 초기화하지 않는다
    public let kakaoNativeAppKey: String

    public init(apiHost: String, adsMode: AdsMode, appVersion: String, appBuild: String, googleClientID: String = "", googleServerClientID: String = "", kakaoNativeAppKey: String = "") {
        self.apiHost = apiHost
        self.adsMode = adsMode
        self.appVersion = appVersion
        self.appBuild = appBuild
        self.googleClientID = googleClientID
        self.googleServerClientID = googleServerClientID
        self.kakaoNativeAppKey = kakaoNativeAppKey
    }

    /// `Bundle.main.infoDictionary`에서 읽는다. 값이 없으면 빈 문자열, 모르는 광고 모드면 광고 없음
    public init(infoDictionary: [String: Any]) {
        func value(_ key: String) -> String {
            (infoDictionary[key] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        }
        self.init(
            apiHost: value(InfoKey.apiHost),
            adsMode: AdsMode(rawValue: value(InfoKey.adsMode)) ?? .off,
            appVersion: value("CFBundleShortVersionString"),
            appBuild: value("CFBundleVersion"),
            googleClientID: value(InfoKey.googleClientID),
            googleServerClientID: value(InfoKey.googleServerClientID),
            kakaoNativeAppKey: value(InfoKey.kakaoNativeAppKey)
        )
    }

    /// `project.yml`의 `info.properties` 키
    public enum InfoKey {
        public static let apiHost = "DuriseoApiHost"
        public static let adsMode = "DuriseoAdsMode"
        public static let googleClientID = "DuriseoGoogleClientID"
        public static let googleServerClientID = "DuriseoGoogleServerClientID"
        public static let kakaoNativeAppKey = "DuriseoKakaoNativeAppKey"
    }
}
