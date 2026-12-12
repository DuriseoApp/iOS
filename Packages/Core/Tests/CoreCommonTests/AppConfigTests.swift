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

    @Test("D-195 광고 모드는 test, none, real이다")
    func adsModes() {
        #expect(AdsMode(rawValue: "none") == .off)
        #expect(AdsMode(rawValue: "real") == .real)
        #expect(AdsMode(rawValue: "unknown") == nil)
    }
}
