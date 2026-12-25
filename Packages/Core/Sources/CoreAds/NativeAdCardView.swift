import CoreDesignSystem
@preconcurrency import GoogleMobileAds
import SwiftUI
import UIKit

/// 네이티브 광고 카드 두 모양 (SCREENS 공통 "광고")
enum NativeAdCardStyle {
    /// 메모 목록 한 줄 카드 (`AdDemoMemo.dc.html` 97~100행)
    case row
    /// 기념일 목록 큰 카드 (`AdDemoAnniversaries.dc.html` 77~83행)
    case large
}

/// Google `NativeAdView`에 보드 모양을 그린 UIKit 카드. 광고 글자는 광고가 정한다 (문구 없음).
/// "광고" 배지를 낭독 순서 맨 앞에 둔다 (SCREENS 공통 "광고" 접근성)
@MainActor
final class NativeAdCardView: NativeAdView {
    private typealias Board = DuriseoBoard.Ads

    let style: NativeAdCardStyle
    private let icon = UIImageView()
    private let badge = PaddedLabel()
    private let advertiser = UILabel()
    private let headline = UILabel()
    private let body = UILabel()
    private let action = PaddedLabel()
    private let media = MediaView()
    private let choices = AdChoicesView()

    init(style: NativeAdCardStyle) {
        self.style = style
        super.init(frame: .zero)
        build()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func build() {
        backgroundColor = UIColor(DuriseoColor.surface50)
        layer.cornerRadius = style == .row ? Board.rowRadius : Board.largeRadius
        layer.cornerCurve = .continuous
        clipsToBounds = true

        icon.contentMode = .scaleAspectFill
        icon.clipsToBounds = true
        icon.layer.cornerCurve = .continuous
        icon.backgroundColor = UIColor(DuriseoColor.line200)
        icon.isAccessibilityElement = false

        badge.text = String(localized: "ads.badge", bundle: .module)
        badge.font = DuriseoTextStyle.adBadge.uiFont
        badge.adjustsFontForContentSizeCategory = true
        badge.textColor = UIColor(DuriseoColor.warning800)
        badge.backgroundColor = UIColor(DuriseoColor.warning50)
        badge.insets = UIEdgeInsets(top: Board.badgeVertical, left: Board.badgeHorizontal, bottom: Board.badgeVertical, right: Board.badgeHorizontal)
        badge.layer.cornerRadius = Board.badgeRadius
        badge.clipsToBounds = true
        badge.setContentHuggingPriority(.required, for: .horizontal)
        badge.setContentCompressionResistancePriority(.required, for: .horizontal)

        configure(advertiser, style: style == .row ? .adAdvertiser : .label, color: style == .row ? DuriseoColor.ink600 : DuriseoColor.ink700, lines: 1)
        configure(headline, style: .titleSmall, color: DuriseoColor.ink900, lines: style == .row ? 1 : 2)
        configure(body, style: style == .row ? .adBody : .adBodyLarge, color: DuriseoColor.ink600, lines: style == .row ? 1 : 2)

        action.font = (style == .row ? DuriseoTextStyle.label : .adActionLarge).uiFont
        action.adjustsFontForContentSizeCategory = true
        action.textColor = UIColor(DuriseoColor.ink900)
        action.textAlignment = .center
        action.backgroundColor = UIColor(DuriseoColor.surface0)
        action.layer.borderColor = UIColor(DuriseoColor.line200).cgColor
        action.layer.borderWidth = 1
        action.layer.cornerRadius = style == .row ? Board.rowActionRadius : Board.largeActionRadius
        action.layer.cornerCurve = .continuous
        action.clipsToBounds = true
        action.insets = UIEdgeInsets(top: 0, left: Board.actionHorizontal, bottom: 0, right: Board.actionHorizontal)
        // 누름은 SDK가 받는다
        action.isUserInteractionEnabled = false
        action.accessibilityTraits = .button

        media.layer.cornerRadius = Board.mediaRadius
        media.layer.cornerCurve = .continuous
        media.clipsToBounds = true
        media.isAccessibilityElement = false

        let badgeLine = UIStackView(arrangedSubviews: [badge, advertiser])
        badgeLine.axis = .horizontal
        badgeLine.alignment = .center
        badgeLine.spacing = Board.badgeGap

        let content: UIView
        switch style {
        case .row:
            content = rowLayout(badgeLine: badgeLine)
        case .large:
            content = largeLayout(badgeLine: badgeLine)
        }
        let inset = style == .row ? Board.rowPadding : Board.largePadding
        let choicesInset = style == .row ? Board.rowAdChoicesInset : Board.largeAdChoicesInset
        content.translatesAutoresizingMaskIntoConstraints = false
        choices.translatesAutoresizingMaskIntoConstraints = false
        addSubview(content)
        addSubview(choices)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: topAnchor, constant: inset),
            content.leadingAnchor.constraint(equalTo: leadingAnchor, constant: inset),
            content.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -inset),
            content.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -inset),
            choices.topAnchor.constraint(equalTo: topAnchor, constant: choicesInset),
            choices.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -choicesInset),
            choices.widthAnchor.constraint(equalToConstant: Board.adChoices),
            choices.heightAnchor.constraint(equalToConstant: Board.adChoices),
        ])

        headlineView = headline
        bodyView = body
        callToActionView = action
        iconView = icon
        advertiserView = advertiser
        adChoicesView = choices
        if style == .large { mediaView = media }
        accessibilityElements = [badge, advertiser, headline, body, action]
    }

    private func rowLayout(badgeLine: UIStackView) -> UIView {
        icon.layer.cornerRadius = Board.rowIconRadius
        let texts = UIStackView(arrangedSubviews: [badgeLine, headline, body])
        texts.axis = .vertical
        texts.alignment = .leading
        texts.spacing = Board.textGap
        texts.setContentHuggingPriority(.defaultLow, for: .horizontal)
        texts.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let actionWrap = UIView()
        action.translatesAutoresizingMaskIntoConstraints = false
        actionWrap.addSubview(action)
        NSLayoutConstraint.activate([
            action.topAnchor.constraint(equalTo: actionWrap.topAnchor, constant: Board.rowActionTop),
            action.leadingAnchor.constraint(equalTo: actionWrap.leadingAnchor),
            action.trailingAnchor.constraint(equalTo: actionWrap.trailingAnchor),
            action.bottomAnchor.constraint(equalTo: actionWrap.bottomAnchor),
            action.heightAnchor.constraint(greaterThanOrEqualToConstant: Board.rowActionHeight),
        ])
        actionWrap.setContentHuggingPriority(.required, for: .horizontal)
        actionWrap.setContentCompressionResistancePriority(.required, for: .horizontal)
        action.setContentHuggingPriority(.required, for: .horizontal)
        action.setContentCompressionResistancePriority(.required, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [icon, texts, actionWrap])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = Board.rowGap
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: Board.rowIcon),
            icon.heightAnchor.constraint(equalToConstant: Board.rowIcon),
        ])
        return row
    }

    private func largeLayout(badgeLine: UIStackView) -> UIView {
        icon.layer.cornerRadius = Board.largeIconRadius
        let header = UIStackView(arrangedSubviews: [icon, badgeLine])
        header.axis = .horizontal
        header.alignment = .center
        header.spacing = Board.largeGap
        header.isLayoutMarginsRelativeArrangement = true
        header.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 0, leading: 0, bottom: 0, trailing: Board.largeHeaderTrailing)

        let texts = UIStackView(arrangedSubviews: [headline, body])
        texts.axis = .vertical
        texts.alignment = .fill
        texts.spacing = Board.textGap

        let card = UIStackView(arrangedSubviews: [header, media, texts, action])
        card.axis = .vertical
        card.alignment = .fill
        card.spacing = Board.largeGap
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: Board.largeIcon),
            icon.heightAnchor.constraint(equalToConstant: Board.largeIcon),
            media.heightAnchor.constraint(equalToConstant: Board.mediaHeight),
            action.heightAnchor.constraint(greaterThanOrEqualToConstant: Board.largeActionHeight),
        ])
        return card
    }

    private func configure(_ label: UILabel, style: DuriseoTextStyle, color: Color, lines: Int) {
        label.font = style.uiFont
        label.adjustsFontForContentSizeCategory = true
        label.textColor = UIColor(color)
        label.numberOfLines = lines
        label.lineBreakMode = .byTruncatingTail
    }

    /// 받은 광고를 채운다. 없는 글자는 그 줄을 숨긴다
    func show(_ ad: NativeAd) {
        headline.text = ad.headline
        body.text = ad.body
        body.isHidden = (ad.body ?? "").isEmpty
        advertiser.text = ad.advertiser
        advertiser.isHidden = (ad.advertiser ?? "").isEmpty
        action.text = ad.callToAction
        action.superview?.isHidden = style == .row && (ad.callToAction ?? "").isEmpty
        action.isHidden = (ad.callToAction ?? "").isEmpty
        icon.image = ad.icon?.image
        icon.isHidden = ad.icon == nil
        if style == .large { media.mediaContent = ad.mediaContent }
        nativeAd = ad
    }
}

/// 안쪽 여백이 있는 라벨 (배지, 행동 버튼)
final class PaddedLabel: UILabel {
    var insets: UIEdgeInsets = .zero {
        didSet { invalidateIntrinsicContentSize() }
    }

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: insets))
    }

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(width: size.width + insets.left + insets.right, height: size.height + insets.top + insets.bottom)
    }
}
