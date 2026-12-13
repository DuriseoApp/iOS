import CoreDesignSystem
import Domain
import SwiftUI
import UIKit

/// SCR-SET-01 계정 화면 그림 (게스트·회원)
public struct AccountScreen: View {
    private let state: AccountState
    private let send: (AccountIntent) -> Void

    public init(state: AccountState, send: @escaping (AccountIntent) -> Void) {
        self.state = state
        self.send = send
    }

    public var body: some View {
        VStack(spacing: 0) {
            DuriseoAppBar(title: String(localized: "account.title", bundle: .module), style: .backCenteredTitle) { send(.tapBack) }
            GeometryReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: DuriseoSpacing.space6) {
                        if let me = state.me {
                            if me.isGuest {
                                guestContent(me)
                            } else {
                                memberContent(me)
                            }
                        }
                    }
                    .padding(EdgeInsets(top: DuriseoBoard.Menu.accountTopPadding, leading: DuriseoSpacing.space5, bottom: DuriseoBoard.Menu.accountBottomPadding, trailing: DuriseoSpacing.space5))
                    .frame(minHeight: proxy.size.height, alignment: .top)
                }
            }
        }
        .background(DuriseoColor.surface0.ignoresSafeArea())
        .duriseoOverlays(
            dialog: dialogContent,
            isLoading: state.isLoading,
            snackbar: state.snackbar?.text,
            onDialogCancel: { send(.cancelDialog) },
            onDialogConfirm: { send(.confirmDialog) }
        )
    }

    // MARK: 게스트

    @ViewBuilder
    private func guestContent(_ me: Me) -> some View {
        DuriseoGuestBanner(
            title: String(localized: "account.guestBanner.title", bundle: .module),
            message: String(localized: "account.guestBanner.body", bundle: .module)
        )
        VStack(alignment: .leading, spacing: DuriseoSpacing.space3) {
            sectionTitle("account.section.login")
            Button { send(.tapLink(.google)) } label: { Text("account.link.google", bundle: .module) }
                .buttonStyle(.duriseo(.filled, height: .social))
            Button { send(.tapLink(.kakao)) } label: { Text("account.link.kakao", bundle: .module) }
                .buttonStyle(.duriseo(.outline, height: .social))
            Text("account.existingNote", bundle: .module)
                .duriseoTextStyle(.note)
                .foregroundStyle(DuriseoColor.ink600)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, DuriseoSpacing.space1)
        }
        Spacer(minLength: 0)
        VStack(alignment: .leading, spacing: DuriseoSpacing.space1) {
            Text("account.guestID.label", bundle: .module)
                .duriseoTextStyle(.divider)
                .foregroundStyle(DuriseoColor.ink500)
            Text(me.id)
                .duriseoTextStyle(.guestID)
                .foregroundStyle(DuriseoColor.ink600)
                .fixedSize(horizontal: false, vertical: true)
                .onLongPressGesture { UIPasteboard.general.string = me.id }
                .accessibilityAction(named: Text("account.guestID.copy", bundle: .module)) { UIPasteboard.general.string = me.id }
            withdrawButton
        }
        .padding(.top, DuriseoSpacing.space3)
        .overlay(alignment: .top) { Rectangle().fill(DuriseoColor.line100).frame(height: 1) }
    }

    // MARK: 회원

    @ViewBuilder
    private func memberContent(_ me: Me) -> some View {
        let provider = me.providers.first ?? .google
        if state.justLinked {
            Text("account.justLinked", bundle: .module)
                .duriseoTextStyle(.statusNote)
                .foregroundStyle(DuriseoColor.ink900)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(DuriseoBoard.Menu.statusPadding)
                .background(RoundedRectangle(cornerRadius: DuriseoRadius.sm, style: .continuous).fill(DuriseoColor.surface100))
                .onAppear { AccessibilityNotification.Announcement(String(localized: "account.justLinked", bundle: .module)).post() }
        }
        HStack(spacing: DuriseoBoard.Menu.cardSpacing) {
            DuriseoIcon.check.image
                .resizable()
                .frame(width: DuriseoBoard.Menu.cardIcon, height: DuriseoBoard.Menu.cardIcon)
                .foregroundStyle(DuriseoColor.brand700)
                .frame(width: DuriseoSize.avatarLarge, height: DuriseoSize.avatarLarge)
                .background(Circle().fill(DuriseoColor.surface0))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(provider == .google ? "account.signedIn.google" : "account.signedIn.kakao", bundle: .module)
                    .duriseoTextStyle(.cardTitle)
                    .foregroundStyle(DuriseoColor.ink900)
                Text(me.nickname)
                    .duriseoTextStyle(.footnote)
                    .foregroundStyle(DuriseoColor.ink600)
            }
            Spacer(minLength: 0)
        }
        .padding(DuriseoSpacing.space5)
        .background(RoundedRectangle(cornerRadius: DuriseoRadius.xl, style: .continuous).fill(DuriseoColor.surface100))
        .accessibilityElement(children: .combine)
        VStack(spacing: 0) {
            infoRow("account.method.label", value: String(localized: provider == .google ? "account.method.google" : "account.method.kakao", bundle: .module))
            Rectangle().fill(DuriseoColor.line100).frame(height: 1)
            infoRow("account.joined.label", value: Self.joinedDate(me.createdAt))
        }
        Spacer(minLength: 0)
        VStack(alignment: .leading, spacing: 0) {
            Button { send(.tapLogout) } label: {
                Text("action.logout", bundle: .module)
                    .duriseoTextStyle(.actionText)
                    .foregroundStyle(DuriseoColor.danger700)
                    .frame(maxWidth: .infinity, minHeight: DuriseoBoard.Menu.rowHeight, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            withdrawButton
        }
        .overlay(alignment: .top) { Rectangle().fill(DuriseoColor.line100).frame(height: 1) }
    }

    private func infoRow(_ label: LocalizedStringKey, value: String) -> some View {
        HStack {
            Text(label, bundle: .module)
                .duriseoTextStyle(.infoLabel)
                .foregroundStyle(DuriseoColor.ink600)
            Spacer(minLength: DuriseoSpacing.space3)
            Text(value)
                .duriseoTextStyle(.infoValue)
                .foregroundStyle(DuriseoColor.ink900)
        }
        .frame(height: DuriseoBoard.Menu.rowHeight)
        .accessibilityElement(children: .combine)
    }

    private var withdrawButton: some View {
        Button { send(.tapWithdraw) } label: {
            Text("account.withdraw", bundle: .module)
                .duriseoTextStyle(.subtleAction)
                .foregroundStyle(DuriseoColor.ink500)
                .frame(minHeight: DuriseoBoard.Menu.subtleActionHeight, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func sectionTitle(_ key: LocalizedStringKey) -> some View {
        Text(key, bundle: .module)
            .duriseoTextStyle(.label)
            .foregroundStyle(DuriseoColor.ink600)
            .padding(.bottom, DuriseoBoard.Menu.sectionTitleGap)
            .accessibilityAddTraits(.isHeader)
    }

    /// 가입일: 기기 시간대의 날짜 "2026년 10월 12일" (SCREENS "가입일 형식")
    static func joinedDate(_ date: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let year = String(parts.year ?? 0), month = String(parts.month ?? 0), day = String(parts.day ?? 0)
        return String(localized: "account.joined.date \(year) \(month) \(day)", bundle: .module)
    }

    /// 탈퇴 확인 (FR-AUTH-06 AC2): 커플 공간이면 상대 이름
    static func withdrawDialog(me: Me?) -> DuriseoDialogContent {
        let body: String
        if me?.space.type == .couple, let partner = me?.space.partner {
            body = String(localized: "withdraw.dialog.body.couple \(partner.nickname)", bundle: .module)
        } else {
            body = String(localized: "withdraw.dialog.body.personal", bundle: .module)
        }
        return DuriseoDialogContent(title: String(localized: "withdraw.dialog.title", bundle: .module), message: body, confirmTitle: String(localized: "account.withdraw", bundle: .module), role: .destructive)
    }

    private var dialogContent: DuriseoDialogContent? {
        switch state.dialog {
        case .logout:
            return LogoutDialog.content
        case .withdraw:
            return Self.withdrawDialog(me: state.me)
        case .alreadyUsed:
            return DuriseoDialogContent(title: String(localized: "alreadyUsed.dialog.title", bundle: .module), message: String(localized: "alreadyUsed.dialog.body", bundle: .module), confirmTitle: String(localized: "alreadyUsed.dialog.confirm", bundle: .module), role: .normal)
        case .switchConfirm:
            return DuriseoDialogContent(title: String(localized: "switch.dialog.title", bundle: .module), message: String(localized: "switch.dialog.body", bundle: .module), confirmTitle: String(localized: "switch.dialog.confirm", bundle: .module), role: .destructive)
        case nil:
            return nil
        }
    }
}

#Preview("계정 게스트") {
    AccountScreen(state: AccountState(me: SampleMe.make(guest: true))) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("계정 이미 가입") {
    AccountScreen(state: AccountState(me: SampleMe.make(guest: true), dialog: .alreadyUsed)) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("계정 로그인 확인") {
    AccountScreen(state: AccountState(me: SampleMe.make(guest: true), dialog: .switchConfirm)) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("계정 회원 Google") {
    AccountScreen(state: AccountState(me: SampleMe.make(guest: false, provider: .google))) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("계정 회원 카카오") {
    AccountScreen(state: AccountState(me: SampleMe.make(guest: false, provider: .kakao), justLinked: true)) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("계정 탈퇴 커플") {
    AccountScreen(state: AccountState(me: SampleMe.make(guest: false, couple: true), dialog: .withdraw)) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("계정 탈퇴 개인") {
    AccountScreen(state: AccountState(me: SampleMe.make(guest: false), dialog: .withdraw)) { _ in }.onAppear { DuriseoFonts.register() }
}
