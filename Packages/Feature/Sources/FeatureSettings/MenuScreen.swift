import CoreDesignSystem
import Domain
import SwiftUI

/// SCR-SET-01 전체 메뉴 그림 (단위 2: 계정 부분만. 프로필 카드·우리 색상·연결 정보·정보·앱 정보는 각 단위).
/// iOS에는 알림 설정 행이 없다 (FR-SET-01 AC3)
public struct MenuScreen: View {
    private let state: MenuState
    private let send: (MenuIntent) -> Void

    public init(state: MenuState, send: @escaping (MenuIntent) -> Void) {
        self.state = state
        self.send = send
    }

    public var body: some View {
        VStack(spacing: 0) {
            DuriseoAppBar(title: String(localized: "settings.title", bundle: .module), style: .leadingTitleClose) { send(.tapClose) }
            ScrollView {
                VStack(alignment: .leading, spacing: DuriseoSpacing.space6) {
                    if state.showsGuestBanner {
                        DuriseoGuestBanner(
                            title: String(localized: "settings.guestBanner.title", bundle: .module),
                            message: String(localized: "settings.guestBanner.body", bundle: .module),
                            actionTitle: String(localized: "settings.guestBanner.action", bundle: .module)
                        ) { send(.tapAccount) }
                    }
                    if state.me != nil {
                        settingsSection
                    }
                    if state.showsLogout {
                        logoutRow
                    }
                }
                .padding(EdgeInsets(top: DuriseoSpacing.space1, leading: DuriseoSpacing.space5, bottom: DuriseoSpacing.space6, trailing: DuriseoSpacing.space5))
            }
        }
        .background(DuriseoColor.surface0.ignoresSafeArea())
        .duriseoOverlays(
            dialog: state.isLogoutDialogOpen ? LogoutDialog.content : nil,
            isLoading: state.isLoading,
            snackbar: state.snackbar?.text,
            onDialogCancel: { send(.cancelDialog) },
            onDialogConfirm: { send(.confirmLogout) }
        )
    }

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("settings.section.settings", bundle: .module)
                .duriseoTextStyle(.label)
                .foregroundStyle(DuriseoColor.ink500)
                .padding(.bottom, DuriseoBoard.Menu.sectionTitleGap)
                .accessibilityAddTraits(.isHeader)
            Button { send(.tapAccount) } label: {
                HStack(spacing: DuriseoSpacing.space2) {
                    HStack(spacing: DuriseoBoard.Menu.rowIconGap) {
                        DuriseoIcon.person.image
                            .resizable()
                            .frame(width: DuriseoBoard.Menu.rowIcon, height: DuriseoBoard.Menu.rowIcon)
                            .accessibilityHidden(true)
                        Text("settings.account", bundle: .module)
                            .duriseoTextStyle(.menuRow)
                    }
                    .foregroundStyle(DuriseoColor.ink900)
                    Spacer(minLength: 0)
                    accountValue
                    DuriseoIcon.chevronRight.image
                        .resizable()
                        .frame(width: DuriseoBoard.Menu.chevron, height: DuriseoBoard.Menu.chevron)
                        .foregroundStyle(DuriseoColor.ink400)
                        .accessibilityHidden(true)
                }
                .frame(height: DuriseoBoard.Menu.mainRowHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var accountValue: some View {
        if let me = state.me {
            if me.isGuest {
                Text("settings.account.guest", bundle: .module)
                    .duriseoTextStyle(DuriseoTextStyle.footnote.with(weight: 600))
                    .foregroundStyle(DuriseoColor.brand700)
            } else if let provider = me.providers.first {
                Text(provider == .google ? "settings.account.google" : "settings.account.kakao", bundle: .module)
                    .duriseoTextStyle(.footnote)
                    .foregroundStyle(DuriseoColor.ink500)
            }
        }
    }

    private var logoutRow: some View {
        VStack(spacing: 0) {
            Rectangle().fill(DuriseoColor.line100).frame(height: 1)
            Button { send(.tapLogout) } label: {
                Text("action.logout", bundle: .module)
                    .duriseoTextStyle(.actionText)
                    .foregroundStyle(DuriseoColor.danger700)
                    .frame(maxWidth: .infinity, minHeight: DuriseoBoard.Menu.rowHeight, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}

/// 로그아웃 확인 (FR-AUTH-05). 전체 메뉴와 계정 화면이 같이 쓴다
enum LogoutDialog {
    static var content: DuriseoDialogContent {
        DuriseoDialogContent(
            title: String(localized: "logout.dialog.title", bundle: .module),
            message: String(localized: "logout.dialog.body", bundle: .module),
            confirmTitle: String(localized: "action.logout", bundle: .module),
            role: .destructive
        )
    }
}

/// Preview·테스트용 내 정보
enum SampleMe {
    static func make(guest: Bool, provider: SocialProvider = .google, couple: Bool = false) -> Me {
        Me(
            id: "0192f3a1-7c2e-7b8d-9a41-3f5e6d7c8b9a",
            accountType: guest ? .guest : .member,
            nickname: guest ? "게스트" : "주코",
            timeZone: "Asia/Seoul",
            providers: guest ? [] : [provider],
            hasProfileImage: false,
            profileImageVersion: nil,
            createdAt: Date(timeIntervalSince1970: 1_792_218_600),
            space: MeSpace(
                id: "s1", type: couple ? .couple : .personal, myColor: "pick-orange",
                partner: couple ? MePartner(id: "u2", nickname: "민지", color: "pick-blue", hasProfileImage: false, profileImageVersion: nil) : nil,
                togetherColor: couple ? "pick-purple" : nil, startDate: nil, linkedAt: nil, importPending: false, importCounts: nil
            )
        )
    }
}

#Preview("전체 메뉴 게스트") {
    MenuScreen(state: MenuState(me: SampleMe.make(guest: true))) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("전체 메뉴 회원") {
    MenuScreen(state: MenuState(me: SampleMe.make(guest: false))) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("전체 메뉴 로그아웃 확인") {
    MenuScreen(state: MenuState(me: SampleMe.make(guest: false), isLogoutDialogOpen: true)) { _ in }.onAppear { DuriseoFonts.register() }
}
