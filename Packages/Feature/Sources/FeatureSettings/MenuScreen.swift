import CoreAds
import CoreDesignSystem
import Domain
import SwiftUI

/// SCR-SET-01 전체 메뉴 그림 (`Menu.dc.html`).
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
            GeometryReader { viewport in
            ScrollView {
                VStack(alignment: .leading, spacing: DuriseoSpacing.space6) {
                    if state.showsGuestBanner {
                        DuriseoGuestBanner(
                            title: String(localized: "settings.guestBanner.title", bundle: .module),
                            message: String(localized: "settings.guestBanner.body", bundle: .module),
                            actionTitle: String(localized: "settings.guestBanner.action", bundle: .module)
                        ) { send(.tapAccount) }
                    }
                    if let me = state.me {
                        profileCard(me)
                        decoSection
                        settingsSection
                    }
                    infoSection
                    // 앱 정보 카드는 목록 맨 끝(로그아웃 아래, 위 8)에서 함께 스크롤되고, 목록이 짧으면 화면 맨 아래에 붙는다 (D-170)
                    VStack(spacing: 0) {
                        if state.showsLogout {
                            logoutRow
                        }
                        Spacer(minLength: DuriseoSpacing.space2)
                        appInfoCard
                    }
                }
                .padding(EdgeInsets(top: DuriseoSpacing.space1, leading: DuriseoSpacing.space5, bottom: DuriseoBoard.Menu.accountBottomPadding, trailing: DuriseoSpacing.space5))
                .frame(minHeight: viewport.size.height, alignment: .top)
            }
            }
            // 아래 고정 적응형 배너 (FR-AD-03). 목록은 배너 위에서 스크롤되고, 받지 못하면 자리가 없다. 하위 화면에는 두지 않는다
            BannerAdBar()
        }
        .background(DuriseoColor.surface0.ignoresSafeArea())
        .overlay {
            if state.isStartDatePickerOpen {
                StartDatePickerSheet(
                    selected: state.me?.space.startDate,
                    today: state.today,
                    onSave: { send(.startDateSaved($0)) },
                    onDismiss: { send(.dismissStartDate) }
                )
            }
        }
        .duriseoOverlays(
            dialog: state.isMailDialogOpen ? MailDialog.content : (state.isLogoutDialogOpen ? LogoutDialog.content : nil),
            isLoading: state.isLoading,
            snackbar: state.snackbar?.text,
            onDialogCancel: { send(state.isMailDialogOpen ? .dismissMailDialog : .cancelDialog) },
            onDialogConfirm: { send(state.isMailDialogOpen ? .copyMailAddress : .confirmLogout) }
        )
    }

    private func sectionTitle(_ key: LocalizedStringKey) -> some View {
        Text(key, bundle: .module)
            .duriseoTextStyle(.label)
            .foregroundStyle(DuriseoColor.ink500)
            .padding(.bottom, DuriseoBoard.Menu.sectionTitleGap)
            .accessibilityAddTraits(.isHeader)
    }

    /// 메뉴 행 (design-system "메뉴 행": 높이 56, 아이콘 22 + 글자 16 / 500, 오른쪽 값과 화살표)
    private func menuRow<Value: View>(_ icon: DuriseoIcon, _ title: LocalizedStringKey, action: @escaping () -> Void, @ViewBuilder value: () -> Value) -> some View {
        Button(action: action) {
            HStack(spacing: DuriseoSpacing.space2) {
                HStack(spacing: DuriseoBoard.Menu.rowIconGap) {
                    icon.image
                        .resizable()
                        .frame(width: DuriseoBoard.Menu.rowIcon, height: DuriseoBoard.Menu.rowIcon)
                        .accessibilityHidden(true)
                    Text(title, bundle: .module)
                        .duriseoTextStyle(.menuRow)
                }
                .foregroundStyle(DuriseoColor.ink900)
                Spacer(minLength: 0)
                value()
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

    private var decoSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionTitle("settings.section.deco")
            menuRow(.palette, "settings.colors", action: { send(.tapColors) }) {
                HStack(spacing: DuriseoBoard.Profile.colorDotGap) {
                    DuriseoColorDot(personColors.me, size: DuriseoBoard.Profile.colorDot)
                    DuriseoColorDot(personColors.partner, size: DuriseoBoard.Profile.colorDot)
                    DuriseoColorDot(personColors.together, size: DuriseoBoard.Profile.colorDot)
                }
                .padding(.trailing, DuriseoBoard.Profile.colorDotsTrailing - DuriseoSpacing.space2)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("settings.colors.description", bundle: .module))
            }
        }
    }

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionTitle("settings.section.settings")
            // iOS에는 알림 설정 행이 없다 (FR-SET-01 AC3)
            menuRow(.link, "settings.connection", action: { send(.tapConnection) }) {
                Text(state.isCouple ? "settings.connection.connected" : "settings.connection.alone", bundle: .module)
                    .duriseoTextStyle(.footnote)
                    .foregroundStyle(DuriseoColor.ink500)
            }
            menuRow(.person, "settings.account", action: { send(.tapAccount) }) {
                accountValue
            }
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

    // MARK: 프로필 카드 (design-system "프로필 카드·연결 상태 카드")

    @Environment(\.personColors) private var personColors

    private func profileCard(_ me: Me) -> some View {
        VStack(spacing: DuriseoBoard.Profile.cardSpacing) {
            HStack(alignment: .top, spacing: 0) {
                // 내 아바타는 [내 프로필 수정]처럼 SCR-SET-04로 간다 (D-149)
                Button { send(.tapEditProfile) } label: {
                    person(letter: String(localized: "profile.letter.me", bundle: .module), name: me.nickname, tag: "profile.tag.me", color: personColors.me, photo: .mine(me), editBadge: true)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("profile.editProfile.avatar \(me.nickname)", bundle: .module))
                .accessibilityAddTraits(.isButton)
                middle
                if state.isCouple {
                    person(letter: String(localized: "profile.letter.partner", bundle: .module), name: me.space.partner?.nickname ?? "", tag: "profile.tag.partner", color: personColors.partner, photo: .partner(me))
                        .frame(maxWidth: .infinity)
                } else {
                    VStack(spacing: DuriseoSpacing.space2) {
                        DuriseoEmptyAvatar(size: DuriseoBoard.Profile.avatar)
                        Text("profile.partnerEmpty", bundle: .module)
                            .duriseoTextStyle(DuriseoTextStyle.profileName.with(weight: 600))
                            .foregroundStyle(DuriseoColor.ink600)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            if let start = me.space.startDate, state.isCouple {
                Text("profile.togetherSince \(DuriseoDateText.yearMonthDay(year: start.year, month: start.month, day: start.day))", bundle: .module)
                    .duriseoTextStyle(.footnote)
                    .foregroundStyle(DuriseoColor.ink600)
                    .multilineTextAlignment(.center)
            }
            // 두 칸 (`Menu.dc.html` 70·99행): [내 프로필 수정] + 커플 [처음 만난 날 수정] / 혼자 [상대와 연결하기]
            HStack(spacing: DuriseoBoard.ProfileEdit.cardButtonGap) {
                Button { send(.tapEditProfile) } label: { Text("profile.editProfile", bundle: .module) }
                    .buttonStyle(ProfileCardButtonStyle(filled: false))
                if state.isCouple {
                    Button { send(.tapEditStartDate) } label: { Text("profile.editStartDate", bundle: .module) }
                        .buttonStyle(ProfileCardButtonStyle(filled: false))
                } else {
                    Button { send(.tapConnectPartner) } label: { Text("profile.connectPartner", bundle: .module) }
                        .buttonStyle(ProfileCardButtonStyle(filled: true))
                }
            }
        }
        .padding(DuriseoBoard.Profile.cardPadding)
        .background(RoundedRectangle(cornerRadius: DuriseoRadius.xxl, style: .continuous).fill(DuriseoColor.surface100))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(state.isCouple ? "profile.label.couple" : "profile.label.alone", bundle: .module))
    }

    @ViewBuilder
    private var middle: some View {
        if state.isCouple {
            if let days = state.daysTogether {
                VStack(spacing: DuriseoBoard.Profile.middleGap) {
                    DuriseoLogo.mark.resizable().frame(width: DuriseoBoard.Profile.mark.width, height: DuriseoBoard.Profile.mark.height)
                    Text("profile.dday \(days)", bundle: .module)
                        .duriseoTextStyle(.dday)
                        .foregroundStyle(DuriseoColor.brand700)
                }
                .padding(.top, DuriseoBoard.Profile.middleTop)
                .frame(minWidth: DuriseoBoard.Profile.middleMinWidth)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("profile.dday.description \(days)", bundle: .module))
            } else {
                // 처음 만난 날 없는 커플 (D-99): 마크만 아바타 높이 가운데
                DuriseoLogo.mark.resizable().frame(width: DuriseoBoard.Profile.mark.width, height: DuriseoBoard.Profile.mark.height)
                    .frame(minWidth: DuriseoBoard.Profile.middleMinWidth, minHeight: DuriseoBoard.Profile.avatar)
                    .accessibilityHidden(true)
            }
        } else {
            DuriseoDashedGap()
                .frame(width: DuriseoBoard.Profile.middleMinWidth, height: DuriseoBoard.Profile.avatar)
        }
    }

    private func person(letter: String, name: String, tag: LocalizedStringKey, color: TokenColor, photo: ProfilePhotoKey?, editBadge: Bool = false) -> some View {
        VStack(spacing: DuriseoSpacing.space2) {
            DuriseoAvatar(letter: letter, color: color, size: DuriseoBoard.Profile.avatar, fontSize: DuriseoBoard.Profile.avatarFont, photo: photo)
                .overlay(alignment: .bottomTrailing) {
                    if editBadge { pencilBadge }
                }
            Text(name)
                .duriseoTextStyle(.profileName)
                .foregroundStyle(DuriseoColor.ink900)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: DuriseoBoard.Profile.nameMaxWidth)
            HStack(spacing: DuriseoBoard.Profile.tagGap) {
                DuriseoColorDot(color, size: DuriseoBoard.Profile.tagDot)
                Text(tag, bundle: .module).duriseoTextStyle(.tag)
            }
            .foregroundStyle(DuriseoColor.ink600)
        }
    }

    /// 연필 배지 (`Menu.dc.html` 44~46행): 흰 28 원, 카드 면 색 링 2
    private var pencilBadge: some View {
        DuriseoIcon.pencil.image
            .resizable()
            .frame(width: DuriseoBoard.ProfileEdit.pencilIcon, height: DuriseoBoard.ProfileEdit.pencilIcon)
            .foregroundStyle(DuriseoColor.ink900)
            .frame(width: DuriseoBoard.ProfileEdit.pencilBadge, height: DuriseoBoard.ProfileEdit.pencilBadge)
            .background(Circle().fill(DuriseoColor.surface0))
            .background(Circle().fill(DuriseoColor.surface100).padding(-DuriseoBoard.ProfileEdit.pencilRing))
            .duriseoShadow(.sm)
            .offset(x: DuriseoBoard.ProfileEdit.pencilOffset, y: DuriseoBoard.ProfileEdit.pencilOffset)
            .accessibilityHidden(true)
    }

    // MARK: 정보 (FR-SET-02)

    private var infoSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionTitle("settings.section.info")
            infoRow("settings.tutorial") { send(.tapTutorial) }
            infoRow("settings.contact") { send(.tapContact) }
            infoRow("settings.terms") { send(.tapTerms) }
            infoRow("settings.licenses") { send(.tapLicenses) }
        }
    }

    /// 정보 행: 높이 52, 아이콘 없이 16 / 500, 오른쪽 화살표 (`Menu.dc.html` 132~135행)
    private func infoRow(_ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: DuriseoSpacing.space2) {
                Text(title, bundle: .module)
                    .duriseoTextStyle(.menuRow)
                    .foregroundStyle(DuriseoColor.ink900)
                Spacer(minLength: 0)
                DuriseoIcon.chevronRight.image
                    .resizable()
                    .frame(width: DuriseoBoard.Menu.chevron, height: DuriseoBoard.Menu.chevron)
                    .foregroundStyle(DuriseoColor.ink400)
                    .accessibilityHidden(true)
            }
            .frame(height: DuriseoBoard.Menu.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// 앱 정보 카드 (`Menu.dc.html` 144~147행). iOS는 버전만 보이고 최신 여부 줄과 [업데이트]는 없다 (FR-SET-02 AC6, D-151 "확인할 수 없음")
    private var appInfoCard: some View {
        VStack(spacing: DuriseoBoard.Menu.appInfoGap) {
            DuriseoLogo.mark
                .resizable()
                .frame(width: DuriseoBoard.Menu.appInfoMark.width, height: DuriseoBoard.Menu.appInfoMark.height)
                .accessibilityHidden(true)
            Text("appInfo.name", bundle: .module)
                .duriseoTextStyle(DuriseoTextStyle.smallButton.with(weight: 700))
                .foregroundStyle(DuriseoColor.ink900)
            Text(verbatim: state.appInfo.versionLine)
                .duriseoTextStyle(.footnote)
                .foregroundStyle(DuriseoColor.ink600)
        }
        .frame(maxWidth: .infinity)
        .padding(DuriseoBoard.Menu.appInfoPadding)
        .background(RoundedRectangle(cornerRadius: DuriseoRadius.xl, style: .continuous).fill(DuriseoColor.surface50))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("appInfo.label", bundle: .module))
        .accessibilityValue(Text(verbatim: state.appInfo.versionLine))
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

/// 프로필 카드 버튼: 높이 44, 모서리 12, 14 / 600 (`Menu.dc.html` 62~64행). 채움은 `brand-500` + 흰 글자 700
struct ProfileCardButtonStyle: ButtonStyle {
    let filled: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .duriseoTextStyle(filled ? DuriseoTextStyle.smallButton.with(weight: 700) : .smallButton)
            .foregroundStyle(filled ? DuriseoColor.onBrand : DuriseoColor.ink900)
            .frame(maxWidth: .infinity)
            .frame(height: DuriseoSize.buttonSmall)
            .background(RoundedRectangle(cornerRadius: DuriseoRadius.sm, style: .continuous).fill(filled ? DuriseoColor.brand500 : DuriseoColor.surface0))
            .overlay { if !filled { RoundedRectangle(cornerRadius: DuriseoRadius.sm, style: .continuous).strokeBorder(DuriseoColor.line200, lineWidth: 1) } }
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

/// 메일 앱 없음 (D-150, `Menu.dc.html` 196~205행). [닫기] [복사]
enum MailDialog {
    static var content: DuriseoDialogContent {
        DuriseoDialogContent(
            title: String(localized: "contact.dialog.title", bundle: .module),
            message: String(localized: "contact.dialog.body", bundle: .module),
            confirmTitle: String(localized: "contact.dialog.copy", bundle: .module),
            role: .normal,
            detail: ContactMail.address,
            cancelTitle: String(localized: "contact.dialog.close", bundle: .module)
        )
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
    static func make(guest: Bool, provider: SocialProvider = .google, couple: Bool = false, startDate: LocalDate? = nil) -> Me {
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
                togetherColor: couple ? "pick-purple" : nil, startDate: startDate, linkedAt: couple ? Date(timeIntervalSince1970: 1_792_218_600) : nil, importPending: false, importCounts: nil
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

#Preview("전체 메뉴 커플") {
    MenuScreen(state: MenuState(me: SampleMe.make(guest: false, couple: true, startDate: LocalDate(year: 2024, month: 5, day: 1)), today: LocalDate(year: 2026, month: 10, day: 17)!)) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("전체 메뉴 처음 만난 날 없음") {
    MenuScreen(state: MenuState(me: SampleMe.make(guest: false, couple: true))) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("전체 메뉴 처음 만난 날 시트") {
    MenuScreen(state: MenuState(me: SampleMe.make(guest: false, couple: true), isStartDatePickerOpen: true)) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("전체 메뉴 로그아웃 확인") {
    MenuScreen(state: MenuState(me: SampleMe.make(guest: false), isLogoutDialogOpen: true)) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("전체 메뉴 메일 앱 없음") {
    MenuScreen(state: MenuState(me: SampleMe.make(guest: false), isMailDialogOpen: true)) { _ in }.onAppear { DuriseoFonts.register() }
}
