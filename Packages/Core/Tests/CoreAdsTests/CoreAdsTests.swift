import CoreCommon
import Testing
@testable import CoreAds

private let units = AdUnitIDs(memoList: "memo", anniversaryList: "anniv", menuBanner: "menu")

private func config(_ mode: AdsMode, _ units: AdUnitIDs) -> AppConfig {
    AppConfig(apiHost: "", adsMode: mode, appVersion: "1.0.0", appBuild: "1", adUnits: units)
}

@Suite("광고 설정 (FR-AD-04, D-195)")
struct AdsSettingsTests {
    @Test("FR-AD-04 AC4: NoAdsDebug는 광고를 끈다") func noAdsDebugIsOff() {
        let settings = AdsSettings(config: config(.off, units))
        #expect(!settings.enabled)
        #expect(settings.unitID(for: .memoList) == nil)
    }

    @Test("Debug·Release는 단위 ID가 모두 있으면 켠다") func enabledWithAllUnits() {
        for mode in [AdsMode.test, .real] {
            let settings = AdsSettings(config: config(mode, units))
            #expect(settings.enabled)
            #expect(settings.unitID(for: .memoList) == "memo")
            #expect(settings.unitID(for: .anniversaryList) == "anniv")
            #expect(settings.unitID(for: .menuBanner) == "menu")
        }
    }

    @Test("Release: 단위 ID가 하나라도 비면 광고를 끈다") func emptyUnitTurnsOff() {
        let missing = [
            AdUnitIDs(memoList: "", anniversaryList: "anniv", menuBanner: "menu"),
            AdUnitIDs(memoList: "memo", anniversaryList: "", menuBanner: "menu"),
            AdUnitIDs(memoList: "memo", anniversaryList: "anniv", menuBanner: ""),
        ]
        for value in missing {
            #expect(!AdsSettings(config: config(.real, value)).enabled)
        }
    }

    @Test("기본 환경값은 광고 없음 (미리보기·테스트)") func defaultIsDisabled() {
        #expect(AdsSettings.disabled.enabled == false)
    }
}

@Suite("메모 목록 광고 자리 (FR-AD-01, D-185)")
struct AdInterleaveTests {
    @Test("FR-AD-01: 메모 5번째 뒤, 그 뒤로 5개마다") func everyFifthMemo() {
        let slots = (0..<16).map { AdInterleave.slot(afterMemoAt: $0) }
        #expect(slots[4] == 0)
        #expect(slots[9] == 1)
        #expect(slots[14] == 2)
        #expect(slots.compactMap { $0 }.count == 3)
    }

    @Test("FR-AD-01: 메모가 5개보다 적으면 광고가 없다") func fewerThanFive() {
        #expect((0..<4).allSatisfy { AdInterleave.slot(afterMemoAt: $0) == nil })
    }
}

@MainActor
private final class FakeSource: NativeAdSource {
    var requests: [(String, Bool)] = []
    var completions: [@MainActor (NativeAdHandle?) -> Void] = []

    func load(unitID: String, wantsMedia: Bool, completion: @escaping @MainActor (NativeAdHandle?) -> Void) {
        requests.append((unitID, wantsMedia))
        completions.append(completion)
    }
}

@MainActor
@Suite("네이티브 광고 자리 (FR-AD-04 AC1, Q-24)")
struct NativeAdSlotsTests {
    let enabled = AdsSettings(enabled: true, units: units)

    @Test("받기 전에는 광고가 없고, 받은 뒤 그 자리에 나타난다") func appearsAfterLoad() {
        let source = FakeSource()
        let slots = NativeAdSlots(placement: .memoList, source: source)
        slots.requestIfNeeded(slot: 0, settings: enabled)
        #expect(slots.ad(at: 0) == nil)
        #expect(source.requests.map(\.0) == ["memo"])
        #expect(source.requests.first?.1 == false)
        source.completions[0](NativeAdHandle(nativeAd: nil))
        #expect(slots.ad(at: 0) != nil)
    }

    @Test("FR-AD-04 AC1: 화면에 있는 동안 받은 광고를 바꾸지 않는다") func keepsLoadedAd() {
        let source = FakeSource()
        let slots = NativeAdSlots(placement: .memoList, source: source)
        slots.requestIfNeeded(slot: 0, settings: enabled)
        let first = NativeAdHandle(nativeAd: nil)
        source.completions[0](first)
        slots.requestIfNeeded(slot: 0, settings: enabled)
        #expect(source.requests.count == 1)
        #expect(slots.ad(at: 0) === first)
    }

    @Test("받지 못한 자리는 비워 두고 다시 요청하지 않는다") func failedStaysEmpty() {
        let source = FakeSource()
        let slots = NativeAdSlots(placement: .anniversaryList, source: source)
        slots.requestIfNeeded(slot: 0, settings: enabled)
        #expect(source.requests.first?.0 == "anniv")
        #expect(source.requests.first?.1 == true)
        source.completions[0](nil)
        slots.requestIfNeeded(slot: 0, settings: enabled)
        #expect(slots.ad(at: 0) == nil)
        #expect(source.requests.count == 1)
    }

    @Test("FR-AD-04 AC4: 광고를 끈 빌드는 요청하지 않는다") func disabledDoesNotRequest() {
        let source = FakeSource()
        let slots = NativeAdSlots(placement: .memoList, source: source)
        slots.requestIfNeeded(slot: 0, settings: .disabled)
        #expect(source.requests.isEmpty)
    }
}
