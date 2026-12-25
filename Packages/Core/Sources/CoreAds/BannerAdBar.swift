import CoreCommon
import CoreDesignSystem
@preconcurrency import GoogleMobileAds
import SwiftUI
import UIKit

/// 전체 메뉴 아래 고정 적응형 배너 (FR-AD-03, SCR-SET-01). 화면 폭에 맞춘 고정(anchored) 적응형 배너이고 모양은 광고가 정한다.
/// 받기 전·받지 못하면 높이 0이라 목록이 화면 아래까지 쓴다 (FR-AD-04 AC1). 위 구분선 `line-100`, 배경 흰색 (`AdDemoMenu.dc.html` 177행)
public struct BannerAdBar: View {
    @Environment(\.adsSettings) private var settings
    @State private var height: CGFloat = 0

    public init() {}

    public var body: some View {
        if let unitID = settings.unitID(for: .menuBanner) {
            BannerHost(unitID: unitID) { height = $0 }
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .background(DuriseoColor.surface0)
                .overlay(alignment: .top) {
                    if height > 0 { Rectangle().fill(DuriseoColor.line100).frame(height: 1) }
                }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(Text("ads.badge", bundle: .module))
        }
    }
}

/// 폭을 알게 되면 한 번만 배너를 만들어 요청한다. 화면에 있는 동안 다시 요청하지 않는다
struct BannerHost: UIViewRepresentable {
    let unitID: String
    let onHeight: @MainActor (CGFloat) -> Void

    func makeUIView(context: Context) -> BannerContainerView {
        BannerContainerView(unitID: unitID, onHeight: onHeight)
    }

    func updateUIView(_ uiView: BannerContainerView, context: Context) {}
}

@MainActor
final class BannerContainerView: UIView, BannerViewDelegate {
    private let unitID: String
    private let onHeight: @MainActor (CGFloat) -> Void
    private var banner: BannerView?

    init(unitID: String, onHeight: @escaping @MainActor (CGFloat) -> Void) {
        self.unitID = unitID
        self.onHeight = onHeight
        super.init(frame: .zero)
        clipsToBounds = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        // 창에 붙기 전에 첫 배치가 끝났어도 폭을 다시 보고 요청한다
        if window != nil { setNeedsLayout() }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard banner == nil, bounds.width > 0, window != nil else { return }
        let banner = BannerView(adSize: largeAnchoredAdaptiveBanner(width: bounds.width))
        banner.adUnitID = unitID
        banner.delegate = self
        // 전체 메뉴는 다른 화면 위에 떠 있어서 맨 위 화면에서 광고 화면을 연다
        var top = window?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        banner.rootViewController = top
        banner.translatesAutoresizingMaskIntoConstraints = false
        addSubview(banner)
        NSLayoutConstraint.activate([
            banner.topAnchor.constraint(equalTo: topAnchor),
            banner.centerXAnchor.constraint(equalTo: centerXAnchor),
        ])
        self.banner = banner
        banner.load(Request())
    }

    nonisolated func bannerViewDidReceiveAd(_ bannerView: BannerView) {
        MainActor.assumeIsolated {
            onHeight(bannerView.adSize.size.height)
        }
    }

    nonisolated func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: any Error) {
        let message = error.localizedDescription
        MainActor.assumeIsolated {
            // 오류 안내 없음. 받은 배너가 있으면 그대로 두고, 처음부터 못 받았으면 자리를 두지 않는다
            DuriseoLog.ads.notice("배너 광고를 받지 못했어요: \(message, privacy: .public)")
        }
    }
}
