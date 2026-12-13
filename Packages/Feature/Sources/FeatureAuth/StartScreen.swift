import CoreDesignSystem
import Domain
import SwiftUI

/// SCR-START-01 그림. 상태와 `send`만 받는다 (CONVENTIONS "SwiftUI")
public struct StartScreen: View {
    private let state: StartState
    private let send: (StartIntent) -> Void

    public init(state: StartState, send: @escaping (StartIntent) -> Void) {
        self.state = state
        self.send = send
    }

    public var body: some View {
        // 작은 화면(높이 667 등)에서는 스크롤된다. 큰 화면에서는 로그인 묶음이 아래에 붙는다 (design-system "시작 화면")
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    topGroup
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                    Spacer(minLength: DuriseoBoard.Start.groupSpacing)
                    loginGroup
                }
                .padding(EdgeInsets(top: DuriseoBoard.Start.topPadding, leading: DuriseoSpacing.space6, bottom: DuriseoSpacing.space8, trailing: DuriseoSpacing.space6))
                .frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(DuriseoColor.surface0.ignoresSafeArea())
        .duriseoOverlays(
            dialog: otherMethodDialog,
            isLoading: state.isLoading,
            snackbar: state.snackbar?.text,
            onDialogCancel: { send(.cancelOtherMethod) },
            onDialogConfirm: { send(.confirmOtherMethod) }
        )
    }

    private var topGroup: some View {
        VStack(alignment: .leading, spacing: DuriseoBoard.Start.groupSpacing) {
            DuriseoLogo.start
                .resizable()
                .frame(width: DuriseoBoard.Start.logoSize.width, height: DuriseoBoard.Start.logoSize.height)
                .accessibilityLabel(Text("start.logo", bundle: .module))
            VStack(alignment: .leading, spacing: DuriseoSpacing.space3) {
                Text("start.appName", bundle: .module)
                    .duriseoTextStyle(.display)
                    .foregroundStyle(DuriseoColor.ink900)
                    .accessibilityAddTraits(.isHeader)
                Text("start.intro", bundle: .module)
                    .duriseoTextStyle(.startIntro)
                    .foregroundStyle(DuriseoColor.ink600)
            }
            HStack(spacing: DuriseoSpacing.space2) {
                chip("start.chip.calendar")
                chip("start.chip.notice")
                chip("start.chip.memo")
            }
        }
    }

    private func chip(_ key: LocalizedStringKey) -> some View {
        Text(key, bundle: .module)
            .duriseoTextStyle(.chip)
            .foregroundStyle(DuriseoColor.ink600)
            .padding(DuriseoBoard.Start.chipPadding)
            .background(Capsule().fill(DuriseoColor.surface100))
    }

    private var loginGroup: some View {
        VStack(spacing: DuriseoSpacing.space3) {
            Text("start.easyStart", bundle: .module)
                .duriseoTextStyle(.footnote)
                .foregroundStyle(DuriseoColor.ink500)
                .padding(.bottom, DuriseoBoard.Start.extraGap)
            socialButton(.google, kind: .filled)
            socialButton(.kakao, kind: .outline)
            orDivider
                .padding(.top, DuriseoBoard.Start.extraGap)
            Button { send(.tapGuest) } label: {
                HStack(spacing: DuriseoSpacing.space2) {
                    DuriseoIcon.person.image
                        .resizable()
                        .frame(width: DuriseoBoard.Start.guestIcon, height: DuriseoBoard.Start.guestIcon)
                        .accessibilityHidden(true)
                    Text("start.guest", bundle: .module)
                }
            }
            .buttonStyle(.duriseo(.tonal))
            Text("start.guestDescription", bundle: .module)
                .duriseoTextStyle(.note)
                .foregroundStyle(DuriseoColor.ink600)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            consent
                .padding(.top, DuriseoBoard.Start.consentExtraGap)
        }
    }

    private func socialButton(_ provider: SocialProvider, kind: DuriseoButtonStyle.Kind) -> some View {
        let title = provider == .google ? String(localized: "start.continueGoogle", bundle: .module) : String(localized: "start.continueKakao", bundle: .module)
        let isLast = state.lastUsed == provider
        return Button { send(.tapSocial(provider)) } label: { Text(title) }
            .buttonStyle(.duriseo(kind, height: .social))
            .overlay(alignment: .topTrailing) {
                if isLast {
                    Text("start.lastUsedBadge", bundle: .module)
                        .duriseoTextStyle(.badge)
                        .foregroundStyle(DuriseoColor.onBrand)
                        .padding(DuriseoBoard.Start.badgePadding)
                        .background(Capsule().fill(DuriseoColor.brand500))
                        .offset(DuriseoBoard.Start.badgeOffset)
                        .accessibilityHidden(true)
                }
            }
            .accessibilityLabel(isLast ? String(localized: "start.buttonLastUsed \(title)", bundle: .module) : title)
    }

    private var orDivider: some View {
        HStack(spacing: DuriseoSpacing.space3) {
            Rectangle().fill(DuriseoColor.line100).frame(height: 1)
            Text("start.or", bundle: .module)
                .duriseoTextStyle(.divider)
                .foregroundStyle(DuriseoColor.ink500)
            Rectangle().fill(DuriseoColor.line100).frame(height: 1)
        }
        .accessibilityHidden(true)
    }

    /// 동의 문구와 두 링크 (FR-AUTH-08, D-154). 링크는 Safari로 연다
    private var consent: some View {
        var text = AttributedString(String(localized: "start.consent.prefix", bundle: .module))
        text += link("start.consent.terms", url: LegalLinks.terms)
        text += AttributedString(String(localized: "start.consent.middle", bundle: .module))
        text += link("start.consent.privacy", url: LegalLinks.privacy)
        text += AttributedString(String(localized: "start.consent.suffix", bundle: .module))
        return Text(text)
            .duriseoTextStyle(.note)
            .foregroundStyle(DuriseoColor.ink500)
            .tint(DuriseoColor.ink600)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func link(_ key: String.LocalizationValue, url: URL) -> AttributedString {
        var part = AttributedString(String(localized: key, bundle: .module))
        part.link = url
        part.swiftUI.foregroundColor = DuriseoColor.ink600
        return part
    }

    private var otherMethodDialog: DuriseoDialogContent? {
        guard let pressed = state.otherMethodPressed, let last = state.lastUsed else { return nil }
        return Self.otherMethodDialog(last: last, pressed: pressed)
    }

    /// 다른 수단 확인 다이얼로그 (FR-AUTH-10 AC3): 제목은 기억한 수단, 본문·버튼은 누른 수단
    static func otherMethodDialog(last: SocialProvider, pressed: SocialProvider) -> DuriseoDialogContent {
        DuriseoDialogContent(
            title: String(localized: "start.otherMethod.title \(methodName(last))", bundle: .module),
            message: String(localized: "start.otherMethod.body \(methodName(pressed))", bundle: .module),
            confirmTitle: String(localized: "start.otherMethod.confirm \(methodName(pressed))", bundle: .module),
            role: .normal
        )
    }

    static func methodName(_ provider: SocialProvider) -> String {
        switch provider {
        case .google: String(localized: "start.method.google", bundle: .module)
        case .kakao: String(localized: "start.method.kakao", bundle: .module)
        }
    }
}

/// 이용약관·개인정보처리방침 주소 (D-154, FR-AUTH-08 AC2)
public enum LegalLinks {
    public static let terms = URL(string: "https://juco-io.notion.site/41e5430a43d180f594d3c09751a82ebc")!
    public static let privacy = URL(string: "https://juco-io.notion.site/41e5430a43d18054aba8fcbd4cf6c515")!
}

#Preview("시작") {
    StartScreen(state: StartState()) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("시작 최근 사용") {
    StartScreen(state: StartState(lastUsed: .kakao)) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("시작 다른 수단 확인") {
    StartScreen(state: StartState(lastUsed: .kakao, otherMethodPressed: .google)) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("시작 다른 기기 로그인") {
    StartScreen(state: StartState(snackbar: SnackbarMessage(String(localized: "start.sessionReplaced", bundle: .module)))) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("시작 요청 중") {
    StartScreen(state: StartState(isLoading: true)) { _ in }.onAppear { DuriseoFonts.register() }
}
