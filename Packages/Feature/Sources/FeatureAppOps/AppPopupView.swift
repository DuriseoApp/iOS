import CoreDesignSystem
import Domain
import SwiftUI
import UIKit

/// SCR-APP-01 공지 팝업·SCR-APP-02 업데이트 팝업 (`AppNotice.dc.html`, `AppUpdate.dc.html`, design-system "공지·업데이트 팝업").
/// 뒤 막을 눌러도 닫히지 않는다 (D-179, Q-21). iOS는 [앱 종료]가 없다: 앱을 막는 공지는 버튼 없이(링크만), 강제 업데이트는 [업데이트] 한 칸 (Q-26)
public struct AppPopupView: View {
    let popup: AppPopup
    /// 받아 둔 `https://` 이미지
    let webImage: UIImage?
    let send: (AppPopupIntent) -> Void

    private typealias Board = DuriseoBoard.AppPopup

    public init(popup: AppPopup, webImage: UIImage?, send: @escaping (AppPopupIntent) -> Void) {
        self.popup = popup
        self.webImage = webImage
        self.send = send
    }

    public var body: some View {
        ZStack {
            DuriseoColor.scrim
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {}
                .accessibilityHidden(true)
            panel
                .padding(DuriseoSpacing.space6)
        }
    }

    private var panel: some View {
        VStack(spacing: 0) {
            ViewThatFits(in: .vertical) {
                content
                ScrollView {
                    content
                        .padding(.bottom, DuriseoSpacing.space3)
                }
                .overlay(alignment: .bottom) {
                    Rectangle().fill(DuriseoColor.line100).frame(height: 1)
                }
            }
            if hasButtons {
                buttons
                    .padding(.top, DuriseoSpacing.space4)
            }
        }
        .padding(EdgeInsets(top: DuriseoSpacing.space6, leading: DuriseoSpacing.space5, bottom: DuriseoSpacing.space5, trailing: DuriseoSpacing.space5))
        .frame(maxWidth: Board.panelMaxWidth)
        .background(RoundedRectangle(cornerRadius: DuriseoRadius.xxl, style: .continuous).fill(DuriseoColor.surface0))
        .duriseoShadow(.dialog)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    // MARK: 내용

    private var content: some View {
        VStack(spacing: DuriseoSpacing.space2) {
            imageView
            if let title = shownTitle {
                Text(verbatim: title)
                    .duriseoTextStyle(.titleMedium)
                    .foregroundStyle(DuriseoColor.ink900)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            if let body = shownBody {
                Text(verbatim: body)
                    .duriseoTextStyle(.bodyMedium)
                    .foregroundStyle(DuriseoColor.ink600)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var imageView: some View {
        switch popup.image {
        case .preset(let preset):
            DuriseoPopupArt.image(preset)
                .resizable()
                .frame(width: Board.presetSize, height: Board.presetSize)
                .padding(.bottom, isImageOnly ? 0 : DuriseoSpacing.space2)
                .accessibilityHidden(true)
        case .web:
            if let webImage {
                Image(uiImage: webImage)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: DuriseoRadius.lg, style: .continuous))
                    .padding(.bottom, isImageOnly ? 0 : DuriseoSpacing.space2)
                    // 이미지만 넣은 팝업은 대체 글을 읽고, 아니면 장식이다
                    .accessibilityHidden(!isImageOnly)
                    .accessibilityLabel(Text(verbatim: popup.imageAlt ?? ""))
                    .accessibilityAddTraits(.isImage)
            }
        case .none:
            EmptyView()
        }
    }

    /// 이미지만 넣은 팝업 (D-183): 제목 없이 웹 이미지를 받아 보이는 경우
    private var isImageOnly: Bool {
        popup.title == nil && popup.image.isWeb && webImage != nil && !usesDefaultCopy
    }

    /// 426에 문구가 없을 때 기본 문구 (D-180)
    private var usesDefaultCopy: Bool {
        popup.kind == .forceUpdate && popup.title == nil && popup.body == nil && popup.imageAlt == nil
    }

    private var shownTitle: String? {
        if usesDefaultCopy { return String(localized: "popup.update.defaultTitle", bundle: .module) }
        if let title = popup.title { return title }
        // 이미지를 받지 못한 이미지만 넣은 팝업은 대체 글을 제목 자리에 (D-183)
        return isImageOnly ? nil : popup.imageAlt
    }

    private var shownBody: String? {
        usesDefaultCopy ? String(localized: "popup.update.defaultBody", bundle: .module) : popup.body
    }

    // MARK: 버튼 (design-system "버튼 배치")

    private var hasButtons: Bool {
        popup.kind != .blockNotice || popup.link != nil
    }

    @ViewBuilder
    private var buttons: some View {
        VStack(spacing: DuriseoSpacing.space2) {
            if let link = popup.link {
                Button { send(.tapLink) } label: { Text(verbatim: link.text) }
                    .buttonStyle(.duriseo(.outline))
            }
            switch popup.kind {
            case .blockNotice:
                EmptyView()
            case .infoNotice:
                pair(secondary: ("popup.hideToday", .tapHideToday), primary: ("popup.confirm", .tapConfirm))
            case .forceUpdate:
                Button { send(.tapUpdate) } label: { Text("popup.update", bundle: .module) }
                    .buttonStyle(.duriseo(.brand))
            case .recommendUpdate:
                Button { send(.tapUpdate) } label: { Text("popup.update", bundle: .module) }
                    .buttonStyle(.duriseo(.brand))
                pair(secondary: ("popup.hideToday", .tapHideToday), primary: ("popup.close", .tapClose), primaryIsBrand: false)
            }
        }
    }

    /// 한 줄에 두 개가 들어갈 때만 같은 폭 두 칸, 아니면 세로로 (주 버튼이 오른쪽·아래)
    private func pair(secondary: (LocalizedStringKey, AppPopupIntent), primary: (LocalizedStringKey, AppPopupIntent), primaryIsBrand: Bool = true) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: DuriseoSpacing.space2) {
                button(secondary.0, secondary.1, style: .outline, singleLine: true)
                button(primary.0, primary.1, style: primaryIsBrand ? .brand : .outline, singleLine: true)
            }
            VStack(spacing: DuriseoSpacing.space2) {
                button(secondary.0, secondary.1, style: .outline, singleLine: false)
                button(primary.0, primary.1, style: primaryIsBrand ? .brand : .outline, singleLine: false)
            }
        }
    }

    private func button(_ title: LocalizedStringKey, _ intent: AppPopupIntent, style: DuriseoButtonStyle.Kind, singleLine: Bool) -> some View {
        Button { send(intent) } label: {
            Text(title, bundle: .module)
                .lineLimit(singleLine ? 1 : nil)
                .fixedSize(horizontal: singleLine, vertical: false)
        }
        .buttonStyle(.duriseo(style))
    }
}
