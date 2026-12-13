import CoreDesignSystem
import SwiftUI

/// SCR-COUPLE-01 커플 연결 (연결 방법 선택). 회원·게스트 (FR-AUTH-04 AC2)
public struct ConnectScreen: View {
    private let state: ConnectState
    private let send: (ConnectIntent) -> Void

    public init(state: ConnectState, send: @escaping (ConnectIntent) -> Void) {
        self.state = state
        self.send = send
    }

    public var body: some View {
        VStack(spacing: 0) {
            BackOnlyBar(showsBack: state.showsBack) { send(.tapBack) }
            ScrollView {
                VStack(alignment: .leading, spacing: DuriseoBoard.Couple.pageSpacing) {
                    VStack(alignment: .leading, spacing: DuriseoSpacing.space5) {
                        DuriseoCoupleMarks()
                        PageHeading("connect.title", message: "connect.description")
                    }
                    if state.isGuest {
                        guestContent
                    } else {
                        memberContent
                    }
                }
                .padding(EdgeInsets(top: DuriseoSpacing.space2, leading: DuriseoSpacing.space6, bottom: DuriseoSpacing.space6, trailing: DuriseoSpacing.space6))
            }
            if !state.isGuest {
                Button { send(.tapOtherAccount) } label: {
                    Text("connect.otherAccount", bundle: .module)
                        .duriseoTextStyle(.subtleAction)
                        .foregroundStyle(DuriseoColor.ink500)
                        .frame(minHeight: DuriseoSize.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(EdgeInsets(top: DuriseoSpacing.space3, leading: DuriseoSpacing.space6, bottom: DuriseoBoard.Menu.accountBottomPadding, trailing: DuriseoSpacing.space6))
            }
        }
        .background(DuriseoColor.surface0.ignoresSafeArea())
        .duriseoOverlays(
            dialog: state.isLogoutDialogOpen ? DuriseoDialogContent(
                title: String(localized: "logout.dialog.title", bundle: .module),
                message: String(localized: "logout.dialog.body", bundle: .module),
                confirmTitle: String(localized: "action.logout", bundle: .module),
                role: .destructive
            ) : nil,
            isLoading: state.isLoading,
            snackbar: state.snackbar?.text,
            onDialogCancel: { send(.cancelDialog) },
            onDialogConfirm: { send(.confirmLogout) }
        )
    }

    private var memberContent: some View {
        VStack(spacing: DuriseoSpacing.space3) {
            connectCard(icon: .ticketPlus, title: "connect.makeCode", subtitle: "connect.makeCode.subtitle", isBrand: true) { send(.tapMakeCode) }
            connectCard(icon: .keyboard, title: "connect.enterCode", subtitle: "connect.enterCode.subtitle", isBrand: false) { send(.tapEnterCode) }
            soloRow
        }
    }

    /// 연결 카드 (design-system "연결 방법 카드")
    private func connectCard(icon: DuriseoIcon, title: LocalizedStringKey, subtitle: LocalizedStringKey, isBrand: Bool, action: @escaping () -> Void) -> some View {
        let foreground = isBrand ? DuriseoColor.onBrand : DuriseoColor.ink900
        return Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    icon.image
                        .resizable()
                        .frame(width: DuriseoSize.icon, height: DuriseoSize.icon)
                        .foregroundStyle(isBrand ? DuriseoColor.onBrand : DuriseoColor.brand700)
                        .frame(width: DuriseoBoard.Couple.iconTile, height: DuriseoBoard.Couple.iconTile)
                        .background(RoundedRectangle(cornerRadius: DuriseoRadius.lg, style: .continuous).fill(isBrand ? DuriseoColor.onBrand.opacity(DuriseoBoard.Couple.brandTileOpacity) : DuriseoColor.surface0))
                    Spacer(minLength: 0)
                    DuriseoIcon.chevronRight.image
                        .resizable()
                        .frame(width: DuriseoBoard.Couple.arrow, height: DuriseoBoard.Couple.arrow)
                        .foregroundStyle(isBrand ? DuriseoColor.onBrand : DuriseoColor.ink600)
                }
                Spacer(minLength: DuriseoSpacing.space4)
                VStack(alignment: .leading, spacing: DuriseoSpacing.space1) {
                    Text(title, bundle: .module).duriseoTextStyle(.connectCardTitle)
                    Text(subtitle, bundle: .module).duriseoTextStyle(.connectCardBody)
                        .foregroundStyle(isBrand ? DuriseoColor.onBrand.opacity(DuriseoBoard.Couple.brandSubtitleOpacity) : DuriseoColor.ink600)
                }
                .foregroundStyle(foreground)
            }
            .padding(DuriseoBoard.Couple.connectCardPadding)
            .frame(maxWidth: .infinity, minHeight: DuriseoBoard.Couple.connectCardMinHeight, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: DuriseoRadius.xxl, style: .continuous).fill(isBrand ? DuriseoColor.brand500 : DuriseoColor.surface100))
            .contentShape(RoundedRectangle(cornerRadius: DuriseoRadius.xxl, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    /// 혼자 시작하기 행 (design-system "연결 방법 카드")
    private var soloRow: some View {
        Button { send(.tapSolo) } label: {
            HStack(spacing: DuriseoBoard.Menu.rowIconGap) {
                DuriseoIcon.person.image
                    .resizable()
                    .frame(width: DuriseoBoard.Menu.rowIcon, height: DuriseoBoard.Menu.rowIcon)
                    .foregroundStyle(DuriseoColor.ink700)
                    .frame(width: DuriseoBoard.Couple.soloCircle, height: DuriseoBoard.Couple.soloCircle)
                    .background(Circle().fill(DuriseoColor.surface100))
                VStack(alignment: .leading, spacing: DuriseoBoard.Couple.tightGap) {
                    Text("connect.solo", bundle: .module)
                        .duriseoTextStyle(.cardTitle)
                        .foregroundStyle(DuriseoColor.ink900)
                    Text("connect.solo.hint", bundle: .module)
                        .duriseoTextStyle(.footnote)
                        .foregroundStyle(DuriseoColor.ink600)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                DuriseoIcon.chevronRight.image
                    .resizable()
                    .frame(width: DuriseoBoard.Sheet.navIcon, height: DuriseoBoard.Sheet.navIcon)
                    .foregroundStyle(DuriseoColor.ink600)
            }
            .padding(.horizontal, DuriseoBoard.Couple.soloRowPadding)
            .padding(.vertical, DuriseoSpacing.space3)
            .frame(maxWidth: .infinity, minHeight: DuriseoBoard.Couple.soloRowMinHeight)
            .overlay(RoundedRectangle(cornerRadius: DuriseoRadius.xl, style: .continuous).strokeBorder(DuriseoColor.line200, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: DuriseoRadius.xl, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    private var guestContent: some View {
        VStack(spacing: DuriseoSpacing.space3) {
            DuriseoGuestBanner(
                title: String(localized: "connect.guest.title", bundle: .module),
                message: String(localized: "connect.guest.body", bundle: .module)
            )
            Button { send(.tapGuestLogin) } label: { Text("connect.guest.login", bundle: .module) }
                .buttonStyle(.duriseo(.filled))
            Button { send(.tapSolo) } label: { Text("connect.guest.solo", bundle: .module) }
                .buttonStyle(.duriseo(.outline))
        }
    }
}

#Preview("커플 연결 회원") {
    ConnectScreen(state: ConnectState(showsBack: false)) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("커플 연결 게스트") {
    ConnectScreen(state: ConnectState(showsBack: true, isGuest: true)) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("커플 연결 로그아웃 확인") {
    ConnectScreen(state: ConnectState(showsBack: false, isLogoutDialogOpen: true)) { _ in }.onAppear { DuriseoFonts.register() }
}
