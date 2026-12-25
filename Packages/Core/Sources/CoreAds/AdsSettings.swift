// CoreAds: Google Mobile Ads를 쓰는 유일한 곳 (단위 10, FR-AD-01~04). Feature는 SDK 타입을 모른다
import CoreCommon
import SwiftUI

/// 광고 세 곳 (D-184). 다른 곳에는 광고가 없다
public enum AdPlacement: Sendable, CaseIterable {
    /// SCR-MEMO-01 "전체 메모" 목록의 한 줄 카드 (FR-AD-01)
    case memoList
    /// SCR-ANNIV-01 다가오는 기념일 아래 큰 카드 (FR-AD-02)
    case anniversaryList
    /// SCR-SET-01 아래 고정 적응형 배너 (FR-AD-03)
    case menuBanner
}

/// 이 빌드에서 광고를 보일지와 광고 단위 ID. 앱이 `AppConfig`로 만들어 환경값으로 넘긴다
public struct AdsSettings: Equatable, Sendable {
    public let enabled: Bool
    public let units: AdUnitIDs

    public init(enabled: Bool, units: AdUnitIDs) {
        self.enabled = enabled
        self.units = units
    }

    /// NoAdsDebug, 단위 ID가 하나라도 빈 Release: 광고 자리도 요청도 없다 (FR-AD-04 AC4, D-195)
    public init(config: AppConfig) {
        self.init(enabled: config.adsEnabled, units: config.adUnits)
    }

    public static let disabled = AdsSettings(enabled: false, units: AdUnitIDs(memoList: "", anniversaryList: "", menuBanner: ""))

    /// 그 자리의 단위 ID. 광고를 끈 빌드면 nil
    public func unitID(for placement: AdPlacement) -> String? {
        guard enabled else { return nil }
        let id = switch placement {
        case .memoList: units.memoList
        case .anniversaryList: units.anniversaryList
        case .menuBanner: units.menuBanner
        }
        return id.isEmpty ? nil : id
    }
}

private struct AdsSettingsKey: EnvironmentKey {
    static let defaultValue = AdsSettings.disabled
}

public extension EnvironmentValues {
    /// 광고 설정. 기본값은 꺼짐(미리보기·테스트에는 광고가 없다)
    var adsSettings: AdsSettings {
        get { self[AdsSettingsKey.self] }
        set { self[AdsSettingsKey.self] = newValue }
    }
}

/// 메모 목록에 광고를 넣는 자리 (D-185, Q-24 기본값): 메모 5개마다 그 뒤에 하나. 5개는 메모만 센다
public enum AdInterleave {
    public static let memoListEvery = 5

    /// `index`번째(0부터) 메모 뒤에 광고가 오면 그 광고의 순번(0부터), 아니면 nil
    public static func slot(afterMemoAt index: Int, every: Int = memoListEvery) -> Int? {
        guard every > 0, index >= 0, (index + 1) % every == 0 else { return nil }
        return (index + 1) / every - 1
    }
}
