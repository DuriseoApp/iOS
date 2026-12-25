import Testing
@testable import CoreCommon

@Suite("AppConfig (ARCHITECTURE 6장)")
struct AppConfigTests {
    @Test("ARCH 6장 Info 사전에서 설정값을 읽는다")
    func readsInfo() {
        let config = AppConfig(infoDictionary: [
            "DuriseoApiHost": " dev.example.com ",
            "DuriseoAdsMode": "test",
            "CFBundleShortVersionString": "1.0",
            "CFBundleVersion": "7",
        ])
        #expect(config == AppConfig(apiHost: "dev.example.com", adsMode: .test, appVersion: "1.0", appBuild: "7"))
    }

    @Test("ARCH 6장 값이 없으면 빈 호스트이고 광고는 꺼진다")
    func emptyInfo() {
        let config = AppConfig(infoDictionary: [:])
        #expect(config.apiHost.isEmpty)
        #expect(config.adsMode == .off)
    }

    @Test("단위 2 결정 5 소셜 로그인 설정값을 읽는다")
    func readsSocialKeys() {
        let config = AppConfig(infoDictionary: [
            "DuriseoGoogleClientID": "ios-client",
            "DuriseoGoogleServerClientID": "web-client",
            "DuriseoKakaoNativeAppKey": " kakao-key ",
        ])
        #expect(config.googleClientID == "ios-client")
        #expect(config.googleServerClientID == "web-client")
        #expect(config.kakaoNativeAppKey == "kakao-key")
    }

    @Test("D-195 광고 모드는 test, none, real이다")
    func adsModes() {
        #expect(AdsMode(rawValue: "none") == .off)
        #expect(AdsMode(rawValue: "real") == .real)
        #expect(AdsMode(rawValue: "unknown") == nil)
    }

    @Test("FR-AD-04 광고 단위 ID를 읽고, 하나라도 비면 광고를 끈다")
    func readsAdUnits() {
        let config = AppConfig(infoDictionary: [
            "DuriseoAdsMode": "real",
            "DuriseoAdMobMemoListID": "memo",
            "DuriseoAdMobAnniversaryListID": "anniv",
            "DuriseoAdMobMenuBannerID": "menu",
        ])
        #expect(config.adUnits == AdUnitIDs(memoList: "memo", anniversaryList: "anniv", menuBanner: "menu"))
        #expect(config.adsEnabled)
        let missing = AppConfig(infoDictionary: ["DuriseoAdsMode": "real", "DuriseoAdMobMemoListID": "memo"])
        #expect(!missing.adsEnabled)
        let noAds = AppConfig(infoDictionary: ["DuriseoAdsMode": "none", "DuriseoAdMobMemoListID": "memo", "DuriseoAdMobAnniversaryListID": "anniv", "DuriseoAdMobMenuBannerID": "menu"])
        #expect(!noAds.adsEnabled)
    }
}
