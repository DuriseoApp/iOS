import CoreDesignSystem
import Domain
import SwiftUI

/// SCR-COUPLE-02 초대코드 만들기
public struct InviteCreateScreen: View {
    private let state: InviteCreateState
    private let send: (InviteCreateIntent) -> Void

    public init(state: InviteCreateState, send: @escaping (InviteCreateIntent) -> Void) {
        self.state = state
        self.send = send
    }

    public var body: some View {
        VStack(spacing: 0) {
            BackOnlyBar(showsBack: true) { send(.tapBack) }
            ScrollView {
                VStack(alignment: .leading, spacing: DuriseoSpacing.space6) {
                    PageHeading("invite.create.title", message: "invite.create.subtitle")
                    panel
                    statusCard
                    reissue
                }
                .padding(EdgeInsets(top: DuriseoBoard.Couple.pageTopPadding, leading: DuriseoSpacing.space6, bottom: DuriseoSpacing.space6, trailing: DuriseoSpacing.space6))
            }
            BottomBar {
                Button { send(.tapCheck) } label: { Text("invite.create.check", bundle: .module) }
                    .buttonStyle(.duriseoPrimary)
            }
        }
        .background(DuriseoColor.surface0.ignoresSafeArea())
        .duriseoOverlays(dialog: nil, isLoading: state.isLoading, snackbar: state.snackbar?.text, onDialogCancel: {}, onDialogConfirm: {})
    }

    /// 코드 패널 (design-system "초대코드 패널")
    private var panel: some View {
        VStack(spacing: DuriseoBoard.Couple.panelSpacing) {
            DuriseoCodeBoxes(code: state.code?.code ?? "", style: .display)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(state.code.map { String(localized: "invite.create.code \($0.code)", bundle: .module) } ?? String(localized: "invite.create.codeLoading", bundle: .module))
            if let remaining = state.remaining {
                HStack(spacing: DuriseoBoard.Couple.metaGap) {
                    DuriseoIcon.clock.image.resizable().frame(width: DuriseoBoard.Couple.metaIcon, height: DuriseoBoard.Couple.metaIcon)
                    Text("invite.create.remaining \(remaining.minutes) \(remaining.seconds)", bundle: .module)
                        .duriseoTextStyle(.codeMeta)
                }
                .foregroundStyle(DuriseoColor.ink600)
            }
            if state.renewed {
                Text("invite.create.renewed", bundle: .module)
                    .duriseoTextStyle(.renewedNote)
                    .foregroundStyle(DuriseoColor.ink700)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(DuriseoBoard.Couple.renewedPadding)
                    .background(RoundedRectangle(cornerRadius: DuriseoRadius.sm, style: .continuous).fill(DuriseoColor.surface0))
                    .onAppear { AccessibilityNotification.Announcement(String(localized: "invite.create.renewed", bundle: .module)).post() }
            }
            HStack(spacing: DuriseoSpacing.space2) {
                Button { send(.tapCopy) } label: {
                    panelLabel(.copy, state.copied ? "invite.create.copied" : "invite.create.copy")
                }
                .buttonStyle(PanelButtonStyle())
                shareButton
            }
            .disabled(state.code == nil)
            .padding(.top, DuriseoSpacing.space1)
        }
        .padding(DuriseoBoard.Couple.panelPadding)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: DuriseoRadius.xxl, style: .continuous).fill(DuriseoColor.surface100))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("invite.create.panel", bundle: .module))
    }

    /// 공유는 코드 6자리만 (D-102)
    @ViewBuilder
    private var shareButton: some View {
        if let code = state.code?.code {
            ShareLink(item: code) { panelLabel(.share, "invite.create.share") }
                .buttonStyle(PanelButtonStyle())
        } else {
            Button {} label: { panelLabel(.share, "invite.create.share") }
                .buttonStyle(PanelButtonStyle())
        }
    }

    private func panelLabel(_ icon: DuriseoIcon, _ key: LocalizedStringKey) -> some View {
        HStack(spacing: DuriseoBoard.Couple.metaGap) {
            icon.image.resizable().frame(width: DuriseoBoard.Sheet.smallIcon, height: DuriseoBoard.Sheet.smallIcon)
            Text(key, bundle: .module)
        }
    }

    private var statusCard: some View {
        HStack(spacing: DuriseoBoard.Menu.rowIconGap) {
            Circle()
                .fill(DuriseoColor.brand500)
                .frame(width: DuriseoBoard.Couple.statusDotInner, height: DuriseoBoard.Couple.statusDotInner)
                .frame(width: DuriseoBoard.Couple.statusDotOuter, height: DuriseoBoard.Couple.statusDotOuter)
                .background(Circle().fill(DuriseoColor.brand100))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DuriseoBoard.Couple.tightGap) {
                Text("invite.create.waiting.title", bundle: .module)
                    .duriseoTextStyle(.actionText)
                    .foregroundStyle(DuriseoColor.ink900)
                Text("invite.create.waiting.body", bundle: .module)
                    .duriseoTextStyle(.footnote)
                    .foregroundStyle(DuriseoColor.ink600)
            }
            Spacer(minLength: 0)
        }
        .padding(DuriseoBoard.Couple.statusPadding)
        .overlay(RoundedRectangle(cornerRadius: DuriseoBoard.Couple.statusRadius, style: .continuous).strokeBorder(DuriseoColor.line100, lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("invite.create.status", bundle: .module))
    }

    private var reissue: some View {
        VStack(spacing: DuriseoBoard.Couple.tightGap) {
            Button { send(.tapReissue) } label: {
                Text("invite.create.reissue", bundle: .module)
                    .duriseoTextStyle(.linkButton)
                    .underline(state.reissueWaitSeconds == 0 && state.code != nil)
                    .foregroundStyle(state.reissueWaitSeconds > 0 || state.code == nil ? DuriseoColor.ink300 : DuriseoColor.ink600)
                    .padding(.horizontal, DuriseoSpacing.space3)
                    .frame(minHeight: DuriseoSize.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(state.reissueWaitSeconds > 0 || state.code == nil)
            if state.reissueWaitSeconds > 0 {
                Text("invite.create.reissueWait \(state.reissueWaitSeconds)", bundle: .module)
                    .duriseoTextStyle(.note)
                    .foregroundStyle(DuriseoColor.ink600)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// 패널 안 버튼: 높이 48, 모서리 14, 테두리 1 `line-200`. 비활성은 `line-100` 면 + `ink-500` 글자
private struct PanelButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .duriseoTextStyle(DuriseoTextStyle.actionText)
            .foregroundStyle(isEnabled ? DuriseoColor.ink900 : DuriseoColor.ink500)
            .frame(maxWidth: .infinity)
            .frame(height: DuriseoSize.buttonMedium)
            .background(RoundedRectangle(cornerRadius: DuriseoRadius.md, style: .continuous).fill(isEnabled ? DuriseoColor.surface0 : DuriseoColor.line100))
            .overlay(RoundedRectangle(cornerRadius: DuriseoRadius.md, style: .continuous).strokeBorder(isEnabled ? DuriseoColor.line200 : DuriseoColor.line100, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

private enum Sample {
    static let now = Date(timeIntervalSince1970: 1_792_218_600)
    static let code = InviteCode(code: "K7Q29X", expiresAt: now.addingTimeInterval(492), reissueAvailableAt: now.addingTimeInterval(-10))
}

#Preview("초대코드") {
    InviteCreateScreen(state: InviteCreateState(code: Sample.code, now: Sample.now)) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("초대코드 받는 중") {
    InviteCreateScreen(state: InviteCreateState(now: Sample.now)) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("초대코드 재요청 대기") {
    InviteCreateScreen(state: InviteCreateState(code: InviteCode(code: "K7Q29X", expiresAt: Sample.now.addingTimeInterval(558), reissueAvailableAt: Sample.now.addingTimeInterval(18)), now: Sample.now)) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("초대코드 새 코드") {
    InviteCreateScreen(state: InviteCreateState(code: InviteCode(code: "P4WM7R", expiresAt: Sample.now.addingTimeInterval(596), reissueAvailableAt: Sample.now.addingTimeInterval(56)), now: Sample.now, renewed: true)) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("초대코드 아직 연결 전") {
    InviteCreateScreen(state: InviteCreateState(code: Sample.code, now: Sample.now, snackbar: SnackbarMessage("아직 연결되지 않았어요"))) { _ in }.onAppear { DuriseoFonts.register() }
}
