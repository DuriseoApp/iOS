@preconcurrency import GoogleMobileAds

/// 광고 SDK 시작. 광고를 끈 빌드(NoAdsDebug, 단위 ID가 빈 Release)는 초기화하지 않는다 (FR-AD-04 AC4, D-195).
/// 추적 허용 팝업(ATT)과 동의 팝업(UMP)은 띄우지 않는다 (D-193, NFR-PRIV-04)
@MainActor
public enum AdsSDK {
    private static var started = false

    public static func startIfEnabled(_ settings: AdsSettings) {
        guard settings.enabled, !started else { return }
        started = true
        MobileAds.shared.start(completionHandler: nil)
    }
}
