import CoreDesignSystem
import SwiftUI

/// 메모 목록 한 줄 광고 카드 (FR-AD-01, SCR-MEMO-01). 받기 전·받지 못하면 높이 0으로 자리를 두지 않는다 (FR-AD-04 AC1)
public struct NativeAdRow: View {
    private let slots: NativeAdSlots
    private let slot: Int
    @Environment(\.adsSettings) private var settings

    public init(slots: NativeAdSlots, slot: Int) {
        self.slots = slots
        self.slot = slot
    }

    public var body: some View {
        if let handle = slots.ad(at: slot) {
            NativeAdCard(handle: handle, style: .row)
                .padding(.vertical, DuriseoBoard.Ads.rowVertical)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(DuriseoColor.line100).frame(height: 1)
                }
        } else if settings.enabled {
            Color.clear
                .frame(height: 0)
                .onAppear { slots.requestIfNeeded(slot: slot, settings: settings) }
        }
    }
}

/// 기념일 목록 큰 광고 카드 (FR-AD-02, SCR-ANNIV-01). `spacingBefore`는 카드가 보일 때만 위에 두는 간격
public struct NativeAdLargeCard: View {
    private let slots: NativeAdSlots
    private let spacingBefore: CGFloat
    @Environment(\.adsSettings) private var settings

    public init(slots: NativeAdSlots, spacingBefore: CGFloat = 0) {
        self.slots = slots
        self.spacingBefore = spacingBefore
    }

    public var body: some View {
        if let handle = slots.ad(at: 0) {
            NativeAdCard(handle: handle, style: .large)
                .padding(.top, spacingBefore)
        } else if settings.enabled {
            Color.clear
                .frame(height: 0)
                .onAppear { slots.requestIfNeeded(slot: 0, settings: settings) }
        }
    }
}

/// UIKit 카드를 폭에 맞춰 높이를 계산해 그린다
struct NativeAdCard: UIViewRepresentable {
    let handle: NativeAdHandle
    let style: NativeAdCardStyle

    func makeUIView(context: Context) -> NativeAdCardView {
        let view = NativeAdCardView(style: style)
        if let ad = handle.nativeAd { view.show(ad) }
        return view
    }

    func updateUIView(_ uiView: NativeAdCardView, context: Context) {
        // 화면에 있는 동안 광고를 바꾸지 않는다 (FR-AD-04 AC1)
        if let ad = handle.nativeAd, uiView.nativeAd !== ad { uiView.show(ad) }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: NativeAdCardView, context: Context) -> CGSize? {
        let width = proposal.width ?? uiView.window?.bounds.width ?? 320
        let size = uiView.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )
        return CGSize(width: width, height: ceil(size.height))
    }
}
