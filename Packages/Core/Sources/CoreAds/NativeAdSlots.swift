import CoreCommon
@preconcurrency import GoogleMobileAds
import Observation
import UIKit

/// 받은 네이티브 광고 하나. Feature는 안을 모른다
@MainActor
public final class NativeAdHandle {
    let nativeAd: NativeAd?

    init(nativeAd: NativeAd?) {
        self.nativeAd = nativeAd
    }
}

/// 네이티브 광고를 받아 오는 곳 (테스트에서 바꾼다)
@MainActor
protocol NativeAdSource: AnyObject {
    func load(unitID: String, wantsMedia: Bool, completion: @escaping @MainActor (NativeAdHandle?) -> Void)
}

/// 한 화면의 네이티브 광고 자리들. 화면이 `@State`로 들고 있어서 화면에 있는 동안 받은 광고를 바꾸지 않는다 (FR-AD-04 AC1, Q-24 기본값).
/// 받지 못한 자리는 그 화면에 있는 동안 다시 요청하지 않고 비워 둔다 (빈 틀·오류 안내 없음)
@MainActor
@Observable
public final class NativeAdSlots {
    enum SlotState {
        case loading
        case loaded(NativeAdHandle)
        case failed
    }

    let placement: AdPlacement
    private(set) var slots: [Int: SlotState] = [:]
    @ObservationIgnored private var source: NativeAdSource?

    public convenience init(placement: AdPlacement) {
        self.init(placement: placement, source: nil)
    }

    init(placement: AdPlacement, source: NativeAdSource?) {
        self.placement = placement
        self.source = source
    }

    /// 받은 광고. 받는 중이거나 받지 못했으면 nil
    func ad(at slot: Int) -> NativeAdHandle? {
        if case let .loaded(handle) = slots[slot] { handle } else { nil }
    }

    /// 아직 요청하지 않은 자리면 요청한다
    func requestIfNeeded(slot: Int, settings: AdsSettings) {
        guard slots[slot] == nil, let unitID = settings.unitID(for: placement) else { return }
        slots[slot] = .loading
        let source = source ?? GoogleNativeAdSource()
        self.source = source
        source.load(unitID: unitID, wantsMedia: placement == .anniversaryList) { [weak self] handle in
            guard let self else { return }
            slots[slot] = handle.map { .loaded($0) } ?? .failed
        }
    }
}

/// Google Mobile Ads로 네이티브 광고를 받는다. 요청마다 로더를 끝날 때까지 붙잡아 둔다
@MainActor
final class GoogleNativeAdSource: NativeAdSource {
    private var pending: [ObjectIdentifier: NativeAdRequest] = [:]

    func load(unitID: String, wantsMedia: Bool, completion: @escaping @MainActor (NativeAdHandle?) -> Void) {
        let request = NativeAdRequest(completion: completion)
        let key = ObjectIdentifier(request)
        pending[key] = request
        request.onFinish = { [weak self] in self?.pending[key] = nil }
        request.start(unitID: unitID, wantsMedia: wantsMedia)
    }
}

/// 광고 요청 하나 (AdLoader 대리자)
@MainActor
final class NativeAdRequest: NSObject, NativeAdLoaderDelegate {
    private var loader: AdLoader?
    private var completion: (@MainActor (NativeAdHandle?) -> Void)?
    var onFinish: (@MainActor () -> Void)?

    init(completion: @escaping @MainActor (NativeAdHandle?) -> Void) {
        self.completion = completion
    }

    func start(unitID: String, wantsMedia: Bool) {
        let choices = NativeAdViewAdOptions()
        choices.preferredAdChoicesPosition = .topRightCorner
        var options: [GADAdLoaderOptions] = [choices]
        if wantsMedia {
            let media = NativeAdMediaAdLoaderOptions()
            media.mediaAspectRatio = .landscape
            options.append(media)
        }
        let loader = AdLoader(adUnitID: unitID, rootViewController: nil, adTypes: [.native], options: options)
        loader.delegate = self
        self.loader = loader
        loader.load(Request())
    }

    private func finish(_ handle: NativeAdHandle?) {
        completion?(handle)
        completion = nil
        loader = nil
        onFinish?()
        onFinish = nil
    }

    nonisolated func adLoader(_ adLoader: AdLoader, didReceive nativeAd: NativeAd) {
        MainActor.assumeIsolated { finish(NativeAdHandle(nativeAd: nativeAd)) }
    }

    nonisolated func adLoader(_ adLoader: AdLoader, didFailToReceiveAdWithError error: any Error) {
        // 오류 안내 없음 (SCREENS 공통 "광고"). 개발 확인용 로그만
        let message = error.localizedDescription
        MainActor.assumeIsolated {
            DuriseoLog.ads.notice("네이티브 광고를 받지 못했어요: \(message, privacy: .public)")
            finish(nil)
        }
    }
}
