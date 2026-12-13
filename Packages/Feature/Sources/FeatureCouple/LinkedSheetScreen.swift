import CoreDesignSystem
import Domain
import SwiftUI

/// SCR-COUPLE-04 연결 완료 시트 (캘린더 위 하단 시트, D-49)
public struct LinkedSheetScreen: View {
    private let state: LinkedSheetState
    private let today: LocalDate
    private let send: (LinkedSheetIntent) -> Void

    public init(state: LinkedSheetState, today: LocalDate, send: @escaping (LinkedSheetIntent) -> Void) {
        self.state = state
        self.today = today
        self.send = send
    }

    public var body: some View {
        ZStack {
            // 기록이 있으면 [시작하기] 전에는 닫을 수 없다 (FR-COUPLE-03 AC4). 뒤 막은 기록이 없을 때만 닫는다
            DuriseoBottomSheet(spacing: DuriseoBoard.Sheet.linkedSpacing, onDismiss: state.hasRecords ? nil : { send(.tapClose) }) {
                header
                dateSection
                if state.hasRecords {
                    recordsSection
                }
                Button { send(.tapStart) } label: { Text("linked.start", bundle: .module) }
                    .buttonStyle(.duriseoPrimary)
            }
            if state.isDatePickerOpen {
                // 이 시트 위에 한 겹 더 (D-98). [저장]은 칸만 채운다
                StartDatePickerSheet(
                    selected: state.shownDate,
                    today: today,
                    onSave: { send(.dateSaved($0)) },
                    onDismiss: { send(.dismissDatePicker) }
                )
            }
        }
        .duriseoOverlays(
            dialog: state.isDropDialogOpen ? Self.dropDialog(state.counts) : nil,
            isLoading: state.isLoading,
            snackbar: state.snackbar?.text,
            onDialogCancel: { send(.cancelDrop) },
            onDialogConfirm: { send(.confirmDrop) }
        )
    }

    private var header: some View {
        HStack(alignment: .top, spacing: DuriseoSpacing.space2) {
            Text("linked.title \(state.partnerName)", bundle: .module)
                .duriseoTextStyle(.sheetTitle)
                .foregroundStyle(DuriseoColor.ink900)
                .padding(.top, DuriseoSpacing.space1)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)
            if !state.hasRecords {
                Button { send(.tapClose) } label: {
                    DuriseoIcon.close.image
                        .resizable()
                        .frame(width: DuriseoBoard.Menu.rowIcon, height: DuriseoBoard.Menu.rowIcon)
                        .foregroundStyle(DuriseoColor.ink900)
                        .frame(width: DuriseoSize.touch, height: DuriseoSize.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("nav.close", bundle: .module))
            }
        }
    }

    private var dateSection: some View {
        VStack(alignment: .leading, spacing: DuriseoSpacing.space2) {
            HStack {
                Text("linked.date.label", bundle: .module)
                    .duriseoTextStyle(.label)
                    .foregroundStyle(DuriseoColor.ink600)
                Spacer(minLength: 0)
                if state.showsLater {
                    Button { send(.tapLater) } label: {
                        Text("linked.date.later", bundle: .module)
                            .duriseoTextStyle(.label)
                            .foregroundStyle(DuriseoColor.brand700)
                            .frame(minHeight: DuriseoSize.touch)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            Button { send(.tapDateField) } label: {
                HStack {
                    if let date = state.shownDate {
                        Text(DuriseoDateText.yearMonthDay(year: date.year, month: date.month, day: date.day))
                            .foregroundStyle(DuriseoColor.ink900)
                    } else {
                        Text("linked.date.placeholder", bundle: .module)
                            .foregroundStyle(DuriseoColor.ink500)
                    }
                    Spacer(minLength: 0)
                    DuriseoIcon.calendar.image
                        .resizable()
                        .frame(width: DuriseoBoard.Sheet.navIcon, height: DuriseoBoard.Sheet.navIcon)
                        .foregroundStyle(DuriseoColor.ink600)
                }
                .duriseoTextStyle(.bodyLarge)
                .padding(.horizontal, DuriseoSpacing.space4)
                .frame(height: DuriseoSize.input)
                .overlay(RoundedRectangle(cornerRadius: DuriseoRadius.md, style: .continuous).strokeBorder(DuriseoColor.line300, lineWidth: 1))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Text("linked.date.hint", bundle: .module)
                .duriseoTextStyle(DuriseoTextStyle.caption.with(weight: 400))
                .foregroundStyle(DuriseoColor.ink600)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var recordsSection: some View {
        VStack(alignment: .leading, spacing: DuriseoSpacing.space2) {
            VStack(alignment: .leading, spacing: DuriseoBoard.Couple.tightGap) {
                Text("linked.records.label", bundle: .module)
                    .duriseoTextStyle(.label)
                    .foregroundStyle(DuriseoColor.ink600)
                Text("linked.records.counts \(state.counts.events) \(state.counts.anniversaries) \(state.counts.memos)", bundle: .module)
                    .duriseoTextStyle(.bodySmall)
                    .foregroundStyle(DuriseoColor.ink900)
            }
            HStack(spacing: DuriseoSpacing.space2) {
                choiceCard(.keep, title: "linked.keep", hint: "linked.keep.hint")
                choiceCard(.drop, title: "linked.drop", hint: "linked.drop.hint")
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("linked.records.group", bundle: .module))
            Text("linked.records.note", bundle: .module)
                .duriseoTextStyle(DuriseoTextStyle.caption.with(weight: 400))
                .foregroundStyle(DuriseoColor.ink600)
        }
    }

    private func choiceCard(_ choice: LinkedSheetState.Choice, title: LocalizedStringKey, hint: LocalizedStringKey) -> some View {
        let isOn = state.choice == choice
        return Button { send(.choose(choice)) } label: {
            VStack(alignment: .leading, spacing: DuriseoBoard.Couple.tightGap) {
                Text(title, bundle: .module)
                    .duriseoTextStyle(.titleSmall)
                    .foregroundStyle(DuriseoColor.ink900)
                Text(hint, bundle: .module)
                    .duriseoTextStyle(.footnote)
                    .foregroundStyle(DuriseoColor.ink600)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(DuriseoSpacing.space4)
            .overlay(RoundedRectangle(cornerRadius: DuriseoRadius.md, style: .continuous).strokeBorder(isOn ? DuriseoColor.ink900 : DuriseoColor.line200, lineWidth: isOn ? 2 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// 가져오지 않기 확인 (FR-COUPLE-03 AC2): [N]은 시트의 개수와 같다
    static func dropDialog(_ counts: ImportCounts) -> DuriseoDialogContent {
        DuriseoDialogContent(
            title: String(localized: "linked.drop.dialog.title", bundle: .module),
            message: String(localized: "linked.drop.dialog.body \(counts.events) \(counts.anniversaries) \(counts.memos)", bundle: .module),
            confirmTitle: String(localized: "linked.drop.dialog.confirm", bundle: .module),
            role: .destructive
        )
    }
}

private enum Sample {
    static func me(records: Bool, startDate: LocalDate? = nil) -> Me {
        Me(
            id: "u1", accountType: .member, nickname: "주코", timeZone: "Asia/Seoul", providers: [.google], hasProfileImage: false, profileImageVersion: nil,
            createdAt: Date(timeIntervalSince1970: 1_792_218_600),
            space: MeSpace(
                id: "c1", type: .couple, myColor: "pick-orange",
                partner: MePartner(id: "u2", nickname: "민지", color: "pick-blue", hasProfileImage: false, profileImageVersion: nil),
                togetherColor: "pick-purple", startDate: startDate, linkedAt: nil,
                importPending: records, importCounts: records ? ImportCounts(events: 3, anniversaries: 0, memos: 2) : nil
            )
        )
    }

    static let today = LocalDate(year: 2026, month: 10, day: 17)!
}

#Preview("연결 완료 시트") {
    LinkedSheetScreen(state: LinkedSheetState(me: Sample.me(records: true)), today: Sample.today) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("연결 완료 시트 기록 없음") {
    LinkedSheetScreen(state: LinkedSheetState(me: Sample.me(records: false)), today: Sample.today) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("연결 완료 시트 날짜") {
    LinkedSheetScreen(state: LinkedSheetState(me: Sample.me(records: true, startDate: LocalDate(year: 2026, month: 3, day: 14))), today: Sample.today) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("연결 완료 시트 가져오지 않기") {
    LinkedSheetScreen(state: LinkedSheetState(me: Sample.me(records: true), choice: .drop, isDropDialogOpen: true), today: Sample.today) { _ in }.onAppear { DuriseoFonts.register() }
}
