import CoreDesignSystem
import Domain
import SwiftUI

/// SCR-SET-01 연결 정보 (커플·혼자 사용 중)
public struct ConnectionInfoScreen: View {
    private let state: ConnectionInfoState
    private let send: (ConnectionInfoIntent) -> Void
    @Environment(\.personColors) private var personColors

    public init(state: ConnectionInfoState, send: @escaping (ConnectionInfoIntent) -> Void) {
        self.state = state
        self.send = send
    }

    public var body: some View {
        VStack(spacing: 0) {
            DuriseoAppBar(title: String(localized: "connection.title", bundle: .module), style: .backCenteredTitle) { send(.tapBack) }
            GeometryReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: DuriseoSpacing.space5) {
                        if let me = state.me {
                            statusCard(me)
                            if state.isCouple {
                                coupleContent(me)
                            } else {
                                soloContent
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
            dialog: state.isUnlinkDialogOpen ? Self.unlinkDialog(partnerName: state.me?.space.partner?.nickname ?? "") : nil,
            isLoading: state.isLoading,
            snackbar: state.snackbar?.text,
            onDialogCancel: { send(.cancelDialog) },
            onDialogConfirm: { send(.confirmUnlink) }
        )
    }

    // MARK: 연결 상태 카드

    private func statusCard(_ me: Me) -> some View {
        VStack(spacing: DuriseoSpacing.space4) {
            HStack(alignment: .top, spacing: 0) {
                VStack(spacing: DuriseoSpacing.space2) {
                    DuriseoAvatar(letter: String(localized: "profile.letter.me", bundle: .module), color: personColors.me, size: DuriseoBoard.Profile.statusAvatar, fontSize: DuriseoBoard.Profile.statusAvatarFont)
                    Text(me.nickname).duriseoTextStyle(.statusName).foregroundStyle(DuriseoColor.ink900).lineLimit(1)
                }
                .frame(maxWidth: .infinity)
                Group {
                    if state.isCouple {
                        DuriseoLogo.mark.resizable().frame(width: DuriseoBoard.Profile.statusMark.width, height: DuriseoBoard.Profile.statusMark.height)
                    } else {
                        DuriseoDashedGap()
                    }
                }
                .frame(width: DuriseoBoard.Profile.statusMiddle, height: DuriseoBoard.Profile.statusAvatar)
                .accessibilityHidden(true)
                VStack(spacing: DuriseoSpacing.space2) {
                    if state.isCouple {
                        DuriseoAvatar(letter: String(localized: "profile.letter.partner", bundle: .module), color: personColors.partner, size: DuriseoBoard.Profile.statusAvatar, fontSize: DuriseoBoard.Profile.statusAvatarFont)
                        Text(me.space.partner?.nickname ?? "").duriseoTextStyle(.statusName).foregroundStyle(DuriseoColor.ink900).lineLimit(1)
                    } else {
                        DuriseoEmptyAvatar(size: DuriseoBoard.Profile.statusAvatar)
                        Text("profile.partnerEmpty", bundle: .module).duriseoTextStyle(DuriseoTextStyle.statusName.with(weight: 600)).foregroundStyle(DuriseoColor.ink600)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            if state.isCouple {
                HStack(spacing: DuriseoBoard.Profile.tagGap) {
                    DuriseoIcon.check.image.resizable().frame(width: DuriseoBoard.Profile.pillCheck, height: DuriseoBoard.Profile.pillCheck)
                    Text("settings.connection.connected", bundle: .module)
                }
                .duriseoTextStyle(.pill)
                .foregroundStyle(DuriseoColor.brand700)
                .padding(DuriseoBoard.Profile.pillPadding)
                .background(Capsule().fill(DuriseoColor.brand100))
            } else {
                Text("settings.connection.alone", bundle: .module)
                    .duriseoTextStyle(DuriseoTextStyle.pill.with(weight: 600))
                    .foregroundStyle(DuriseoColor.ink600)
                    .padding(DuriseoBoard.Profile.pillPadding)
                    .background(Capsule().fill(DuriseoColor.surface0))
            }
        }
        .padding(DuriseoBoard.Profile.statusPadding)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: DuriseoRadius.xxl, style: .continuous).fill(DuriseoColor.surface100))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("connection.status", bundle: .module))
    }

    // MARK: 커플

    @ViewBuilder
    private func coupleContent(_ me: Me) -> some View {
        VStack(spacing: 0) {
            // 연결한 날: 서버가 주지 않으면(null) 그 행만 숨긴다 (D-94, Android 확인 필요 2)
            if let linkedAt = me.space.linkedAt {
                let date = LocalDate.on(linkedAt)
                infoRow("connection.row.linked", DuriseoDateText.yearMonthDay(year: date.year, month: date.month, day: date.day))
                divider
            }
            // 처음 만난 날이 없으면 두 행을 통째로 숨긴다 (D-99)
            if let start = me.space.startDate, let days = state.daysTogether {
                infoRow("connection.row.startDate", DuriseoDateText.yearMonthDay(year: start.year, month: start.month, day: start.day))
                divider
                infoRow("connection.row.days", String(localized: "profile.dday \(days)", bundle: .module), valueColor: DuriseoColor.brand700)
                divider
            }
            infoRow("connection.row.shared", String(localized: "connection.sharedValue", bundle: .module))
        }
        Spacer(minLength: 0)
        VStack(alignment: .leading, spacing: DuriseoSpacing.space3) {
            Text("connection.unlinkNote", bundle: .module)
                .duriseoTextStyle(.statusNote)
                .foregroundStyle(DuriseoColor.ink600)
                .fixedSize(horizontal: false, vertical: true)
            Button { send(.tapUnlink) } label: {
                Text("connection.unlink", bundle: .module)
                    .duriseoTextStyle(.primaryButton)
                    .foregroundStyle(DuriseoColor.danger700)
                    .frame(maxWidth: .infinity)
                    .frame(height: DuriseoBoard.Profile.unlinkHeight)
                    .overlay(RoundedRectangle(cornerRadius: DuriseoBoard.Couple.bigButtonRadius, style: .continuous).strokeBorder(DuriseoColor.line200, lineWidth: 1))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private var divider: some View {
        Rectangle().fill(DuriseoColor.line100).frame(height: 1)
    }

    private func infoRow(_ label: LocalizedStringKey, _ value: String, valueColor: Color = DuriseoColor.ink900) -> some View {
        HStack {
            Text(label, bundle: .module).duriseoTextStyle(.infoLabel).foregroundStyle(DuriseoColor.ink600)
            Spacer(minLength: DuriseoSpacing.space3)
            Text(value).duriseoTextStyle(.infoValue).foregroundStyle(valueColor)
        }
        .frame(height: DuriseoBoard.Menu.rowHeight)
        .accessibilityElement(children: .combine)
    }

    // MARK: 혼자 사용 중 (D-97)

    private var soloContent: some View {
        VStack(spacing: DuriseoSpacing.space5) {
            Text("connection.solo.intro", bundle: .module)
                .duriseoTextStyle(.soloIntro)
                .foregroundStyle(DuriseoColor.ink600)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .fixedSize(horizontal: false, vertical: true)
            Button { send(.tapMakeCode) } label: {
                HStack(spacing: DuriseoBoard.Menu.rowIconGap) {
                    DuriseoIcon.ticketPlus.image
                        .resizable()
                        .frame(width: DuriseoSize.icon, height: DuriseoSize.icon)
                        .frame(width: DuriseoBoard.Profile.inviteTile, height: DuriseoBoard.Profile.inviteTile)
                        .background(RoundedRectangle(cornerRadius: DuriseoRadius.md, style: .continuous).fill(DuriseoColor.onBrand.opacity(DuriseoBoard.Couple.brandTileOpacity)))
                    VStack(alignment: .leading, spacing: DuriseoBoard.Couple.tightGap) {
                        Text("connection.makeCode", bundle: .module).duriseoTextStyle(.inviteCardTitle)
                        Text("connection.makeCode.subtitle", bundle: .module).duriseoTextStyle(.footnote)
                            .foregroundStyle(DuriseoColor.onBrand.opacity(DuriseoBoard.Couple.brandSubtitleOpacity))
                    }
                    Spacer(minLength: 0)
                }
                .foregroundStyle(DuriseoColor.onBrand)
                .padding(DuriseoBoard.Profile.inviteCardPadding)
                .frame(maxWidth: .infinity, minHeight: DuriseoBoard.Profile.inviteCardMinHeight)
                .background(RoundedRectangle(cornerRadius: DuriseoRadius.xl, style: .continuous).fill(DuriseoColor.brand500))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            Button { send(.tapEnterCode) } label: {
                HStack(spacing: DuriseoBoard.Menu.rowIconGap) {
                    DuriseoIcon.keyboard.image.resizable().frame(width: DuriseoSize.icon, height: DuriseoSize.icon)
                    Text("connection.enterCode", bundle: .module).duriseoTextStyle(DuriseoTextStyle.menuRow.with(weight: 600))
                    Spacer(minLength: 0)
                    DuriseoIcon.chevronRight.image.resizable().frame(width: DuriseoBoard.Sheet.navIcon, height: DuriseoBoard.Sheet.navIcon)
                        .foregroundStyle(DuriseoColor.ink600)
                }
                .foregroundStyle(DuriseoColor.ink900)
                .padding(.horizontal, DuriseoBoard.Couple.soloRowPadding)
                .frame(maxWidth: .infinity, minHeight: DuriseoBoard.Profile.enterRowMinHeight)
                .overlay(RoundedRectangle(cornerRadius: DuriseoRadius.xl, style: .continuous).strokeBorder(DuriseoColor.line200, lineWidth: 1))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    /// 연결 해제 확인 (FR-COUPLE-05 AC1): 본문에 상대 이름
    static func unlinkDialog(partnerName: String) -> DuriseoDialogContent {
        DuriseoDialogContent(
            title: String(localized: "connection.unlink.dialog.title", bundle: .module),
            message: String(localized: "connection.unlink.dialog.body \(partnerName)", bundle: .module),
            confirmTitle: String(localized: "connection.unlink", bundle: .module),
            role: .destructive
        )
    }
}

#Preview("연결 정보 커플") {
    ConnectionInfoScreen(state: ConnectionInfoState(me: SampleMe.make(guest: false, couple: true, startDate: LocalDate(year: 2024, month: 5, day: 1)), today: LocalDate(year: 2026, month: 10, day: 17)!)) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("연결 정보 처음 만난 날 없음") {
    ConnectionInfoScreen(state: ConnectionInfoState(me: SampleMe.make(guest: false, couple: true), today: LocalDate(year: 2026, month: 10, day: 17)!)) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("연결 정보 혼자") {
    ConnectionInfoScreen(state: ConnectionInfoState(me: SampleMe.make(guest: false), today: LocalDate(year: 2026, month: 10, day: 17)!)) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("연결 정보 해제 확인") {
    ConnectionInfoScreen(state: ConnectionInfoState(me: SampleMe.make(guest: false, couple: true), today: LocalDate(year: 2026, month: 10, day: 17)!, isUnlinkDialogOpen: true)) { _ in }.onAppear { DuriseoFonts.register() }
}
