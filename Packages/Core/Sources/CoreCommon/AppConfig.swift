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
    /// 광고 단위 ID 세 개 (빌드별로 xcconfig가 고른 값: Debug는 Google 테스트 ID, NoAdsDebug는 빈 값, Release는 Secrets, D-195)
    public let adUnits: AdUnitIDs
    /// App Store 앱 ID(숫자). 업데이트 팝업의 [업데이트]가 연다. App Store Connect에 앱을 등록하기 전에는 비어 있고, 그때는 App Store 검색을 연다 (단위 9-1 결정)
    public let appStoreID: String

    public init(apiHost: String, adsMode: AdsMode, appVersion: String, appBuild: String, googleClientID: String = "", googleServerClientID: String = "", kakaoNativeAppKey: String = "", appStoreID: String = "", adUnits: AdUnitIDs = AdUnitIDs(memoList: "", anniversaryList: "", menuBanner: "")) {
        self.apiHost = apiHost
        self.adsMode = adsMode
        self.appVersion = appVersion
        self.appBuild = appBuild
        self.googleClientID = googleClientID
        self.googleServerClientID = googleServerClientID
        self.kakaoNativeAppKey = kakaoNativeAppKey
        self.appStoreID = appStoreID
        self.adUnits = adUnits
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
            kakaoNativeAppKey: value(InfoKey.kakaoNativeAppKey),
            appStoreID: value(InfoKey.appStoreID),
            adUnits: AdUnitIDs(memoList: value(InfoKey.adMemoList), anniversaryList: value(InfoKey.adAnniversaryList), menuBanner: value(InfoKey.adMenuBanner))
        )
    }

    /// `project.yml`의 `info.properties` 키
    public enum InfoKey {
        public static let apiHost = "DuriseoApiHost"
        public static let adsMode = "DuriseoAdsMode"
        public static let googleClientID = "DuriseoGoogleClientID"
        public static let googleServerClientID = "DuriseoGoogleServerClientID"
        public static let kakaoNativeAppKey = "DuriseoKakaoNativeAppKey"
        public static let appStoreID = "DuriseoAppStoreID"
        public static let adMemoList = "DuriseoAdMobMemoListID"
        public static let adAnniversaryList = "DuriseoAdMobAnniversaryListID"
        public static let adMenuBanner = "DuriseoAdMobMenuBannerID"
    }
}

/// 광고 세 곳의 단위 ID (FR-AD-01~03)
public struct AdUnitIDs: Equatable, Sendable {
    public let memoList: String
    public let anniversaryList: String
    public let menuBanner: String

    public init(memoList: String, anniversaryList: String, menuBanner: String) {
        self.memoList = memoList
        self.anniversaryList = anniversaryList
        self.menuBanner = menuBanner
    }

    public var isComplete: Bool { !memoList.isEmpty && !anniversaryList.isEmpty && !menuBanner.isEmpty }
}

public extension AppConfig {
    /// 광고를 보일지 (FR-AD-04 AC4): NoAdsDebug는 끔, 단위 ID가 하나라도 비면 끔 (Release.xcconfig 설명)
    var adsEnabled: Bool {
        adsMode != .off && adUnits.isComplete
    }

    /// 업데이트 팝업 [업데이트] (D-191, Q-26 ②): App Store의 둘이서 페이지. ID가 없으면 App Store에서 "둘이서" 검색
    var appStoreURL: URL {
        let digits = appStoreID.filter(\.isNumber)
        if !digits.isEmpty, let url = URL(string: "itms-apps://apps.apple.com/app/id\(digits)") {
            return url
        }
        var components = URLComponents()
        components.scheme = "itms-apps"
        components.host = "search.itunes.apple.com"
        components.path = "/WebObjects/MZSearch.woa/wa/search"
        components.queryItems = [URLQueryItem(name: "media", value: "software"), URLQueryItem(name: "term", value: "둘이서")]
        return components.url!
    }
}
