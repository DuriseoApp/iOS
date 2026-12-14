import CoreDesignSystem
import Domain
import SwiftUI

/// SCR-CAL-03 일정 작성·수정 (`AddEvent.dc.html`). 탭이 없는 화면이라 스낵바는 위에서 40
struct EventEditScreen: View {
    let state: EventEditState
    let send: (EventEditIntent) -> Void

    @Environment(\.personColors) private var personColors
    private typealias Board = DuriseoBoard.EventEdit

    var body: some View {
        VStack(spacing: 0) {
            appBar
            ScrollView {
                if state.loaded {
                    form
                        .padding(Board.bodyPadding)
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(DuriseoColor.surface0.ignoresSafeArea())
        .overlay { sheets }
        .duriseoOverlays(
            dialog: nil,
            isLoading: state.isLoading,
            snackbar: state.snackbar?.text,
            onDialogCancel: {},
            onDialogConfirm: {}
        )
        .snackbarAutoDismiss(state.snackbar) { send(.snackbarDismissed) }
    }

    // MARK: 앱바

    private var appBar: some View {
        ZStack {
            Text(state.isEdit ? "event.edit.title.edit" : "event.edit.title.new", bundle: .module)
                .duriseoTextStyle(.titleMedium)
                .foregroundStyle(DuriseoColor.ink900)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 0) {
                EventIconButton(icon: .close, label: "event.close") { send(.tapClose) }
                Spacer()
                Button { send(.tapSave) } label: {
                    Text("event.edit.save", bundle: .module)
                        .duriseoTextStyle(.appBarAction)
                        .foregroundStyle(state.canSave ? DuriseoColor.brand700 : DuriseoColor.ink300)
                        .padding(.horizontal, DuriseoBoard.EventDetail.textButtonPadding)
                        .frame(height: DuriseoBoard.iconButton)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!state.canSave)
            }
        }
        .padding(.horizontal, DuriseoBoard.EventDetail.appBarPadding)
        .frame(height: DuriseoSize.appBar)
    }

    // MARK: 본문

    private var form: some View {
        VStack(alignment: .leading, spacing: Board.sectionGap) {
            titleField
            if state.showsTargetSelector {
                targetSelector
            } else if state.targetReadOnly {
                readOnlyTarget
            }
            eventBox
            noteField
            if state.showsNotify {
                notifyCard
            }
        }
    }

    private var titleField: some View {
        VStack(alignment: .leading, spacing: Board.labelGap) {
            Text("event.edit.titleLabel", bundle: .module)
                .duriseoTextStyle(.label)
                .foregroundStyle(DuriseoColor.ink600)
            TextField(text: Binding(get: { state.title }, set: { send(.titleChanged($0)) }), prompt: Text("event.edit.titlePlaceholder", bundle: .module)) {
                Text("event.edit.titleLabel", bundle: .module)
            }
            .duriseoTextStyle(.titleInput)
            .foregroundStyle(DuriseoColor.ink900)
            .padding(.horizontal, Board.inputPadding)
            .frame(height: Board.inputHeight)
            .overlay(RoundedRectangle(cornerRadius: Board.inputRadius, style: .continuous).strokeBorder(DuriseoColor.line300, lineWidth: 1))
            .accessibilityLabel(Text("event.edit.titleLabel", bundle: .module))
        }
    }

    private var targetSelector: some View {
        VStack(alignment: .leading, spacing: Board.labelGap) {
            HStack {
                Text("event.edit.who", bundle: .module)
                    .duriseoTextStyle(.label)
                    .foregroundStyle(DuriseoColor.ink600)
                Spacer()
                Button { send(.tapColors) } label: {
                    HStack(spacing: Board.colorLinkGap) {
                        DuriseoIcon.palette.image
                            .resizable()
                            .frame(width: Board.colorLinkIcon, height: Board.colorLinkIcon)
                            .accessibilityHidden(true)
                        Text("event.edit.colorChange", bundle: .module)
                            .duriseoTextStyle(.label)
                    }
                    .foregroundStyle(DuriseoColor.brand700)
                    .padding(.leading, Board.colorLinkLeading)
                    .frame(height: Board.colorLinkHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            HStack(spacing: Board.whoColumnGap) {
                whoBox(together: false)
                whoBox(together: true)
            }
            Text("event.edit.togetherNote", bundle: .module)
                .duriseoTextStyle(.note)
                .foregroundStyle(DuriseoColor.ink600)
        }
    }

    private func whoBox(together: Bool) -> some View {
        let isOn = state.together == together
        let target: EventTarget = together ? .together : .me
        return Button { send(.pickTogether(together)) } label: {
            HStack(spacing: Board.whoGap) {
                DuriseoColorDot(personColors.color(of: target), size: Board.whoDot)
                Text(EventFormat.target(target))
                    .duriseoTextStyle(DuriseoTextStyle.whoBox.with(weight: isOn ? 700 : 500))
                    .foregroundStyle(isOn ? DuriseoColor.ink900 : DuriseoColor.ink600)
                if isOn {
                    DuriseoIcon.check.image
                        .resizable()
                        .frame(width: Board.whoCheck, height: Board.whoCheck)
                        .foregroundStyle(DuriseoColor.ink900)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: Board.whoHeight)
            .background(RoundedRectangle(cornerRadius: Board.whoRadius, style: .continuous).fill(DuriseoColor.surface0))
            .overlay(
                RoundedRectangle(cornerRadius: Board.whoRadius, style: .continuous)
                    .strokeBorder(isOn ? DuriseoColor.ink900 : DuriseoColor.line200, lineWidth: isOn ? Board.whoSelectedBorder : 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? [.isSelected] : [])
    }

    /// 상대가 만든 '함께' 일정: 읽기 전용 "누구의 일정 · 함께" (D-77)
    private var readOnlyTarget: some View {
        VStack(alignment: .leading, spacing: Board.labelGap) {
            Text("event.edit.whoReadOnly", bundle: .module)
                .duriseoTextStyle(.label)
                .foregroundStyle(DuriseoColor.ink600)
            HStack(spacing: Board.readOnlyNoteGap) {
                HStack(spacing: Board.readOnlyGap) {
                    DuriseoColorDot(personColors.together, size: Board.readOnlyDot)
                    Text(EventFormat.target(.together))
                        .duriseoTextStyle(.smallButton)
                        .foregroundStyle(DuriseoColor.ink900)
                }
                .padding(.horizontal, Board.readOnlyPadding)
                .frame(height: Board.readOnlyHeight)
                .overlay(RoundedRectangle(cornerRadius: Board.readOnlyRadius, style: .continuous).strokeBorder(DuriseoColor.line200, lineWidth: 1))
                Text("event.edit.whoReadOnlyNote", bundle: .module)
                    .duriseoTextStyle(.note)
                    .foregroundStyle(DuriseoColor.ink600)
            }
        }
    }

    // MARK: 일시·알림

    private var eventBox: some View {
        VStack(spacing: 0) {
            HStack {
                rowLabel(icon: .clock, "event.edit.allDay")
                Spacer()
                Toggle(isOn: Binding(get: { state.isAllDay }, set: { send(.allDayChanged($0)) })) {
                    Text("event.edit.allDay", bundle: .module)
                }
                .labelsHidden()
                .tint(DuriseoColor.brand500)
            }
            .padding(.horizontal, Board.rowLeading)
            .frame(height: Board.rowHeight)
            divider
            dateRow(.start)
            divider
            dateRow(.end)
            if state.endError {
                HStack(spacing: Board.errorGap) {
                    DuriseoIcon.errorCircle.image
                        .resizable()
                        .frame(width: Board.errorIcon, height: Board.errorIcon)
                        .accessibilityHidden(true)
                    Text("event.edit.endError", bundle: .module)
                        .duriseoTextStyle(.errorLine)
                }
                .foregroundStyle(DuriseoColor.danger600)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Board.errorPadding)
            }
            divider
            Button { send(.tapReminder) } label: {
                HStack {
                    rowLabel(icon: .bell, "event.edit.reminder")
                    Spacer()
                    Text(EventFormat.reminder(state.reminder))
                        .duriseoTextStyle(DuriseoTextStyle.formRow.with(weight: 600))
                        .foregroundStyle(DuriseoColor.ink600)
                }
                .padding(.horizontal, Board.rowLeading)
                .frame(height: Board.rowHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
        }
        .overlay(RoundedRectangle(cornerRadius: Board.boxRadius, style: .continuous).strokeBorder(DuriseoColor.line100, lineWidth: 1))
    }

    private var divider: some View {
        Rectangle().fill(DuriseoColor.line100).frame(height: 1)
    }

    private func rowLabel(icon: DuriseoIcon, _ title: LocalizedStringKey) -> some View {
        HStack(spacing: Board.rowIconGap) {
            icon.image
                .resizable()
                .frame(width: Board.rowIcon, height: Board.rowIcon)
                .accessibilityHidden(true)
            Text(title, bundle: .module)
                .duriseoTextStyle(.formRow)
        }
        .foregroundStyle(DuriseoColor.ink600)
    }

    private func dateRow(_ field: EventEditState.Field) -> some View {
        let isStart = field == .start
        let date = isStart ? state.startDate : state.endDate
        let time = isStart ? state.startTime : state.endTime
        let dateText = EventFormat.date(date)
        let timeText = EventFormat.time(hour: time.hour, minute: time.minute)
        let hasError = !isStart && state.endError && !state.isAllDay
        return HStack {
            if isStart {
                rowLabel(icon: .calendar, "event.edit.start")
            } else {
                Text("event.edit.end", bundle: .module)
                    .duriseoTextStyle(.formRow)
                    .foregroundStyle(DuriseoColor.ink600)
                    .padding(.leading, Board.endLabelLeading)
            }
            Spacer()
            HStack(spacing: Board.chipGap) {
                chip(dateText, hasError: false) { send(.tapDate(field)) }
                    .accessibilityLabel(isStart ? String(localized: "event.edit.startDate \(dateText)", bundle: .module) : String(localized: "event.edit.endDate \(dateText)", bundle: .module))
                if !state.isAllDay {
                    chip(timeText, hasError: hasError) { send(.tapTime(field)) }
                        .accessibilityLabel(isStart ? String(localized: "event.edit.startTime \(timeText)", bundle: .module) : String(localized: "event.edit.endTime \(timeText)", bundle: .module))
                }
            }
        }
        .padding(.leading, Board.rowLeading)
        .padding(.trailing, Board.dateRowTrailing)
        .frame(minHeight: Board.rowHeight)
    }

    private func chip(_ text: String, hasError: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .duriseoTextStyle(.dateChip)
                .foregroundStyle(hasError ? DuriseoColor.danger600 : DuriseoColor.ink900)
                .padding(.horizontal, Board.chipPadding)
                .frame(height: Board.chipHeight)
                .background(RoundedRectangle(cornerRadius: Board.chipRadius, style: .continuous).fill(hasError ? DuriseoColor.surface0 : DuriseoColor.surface100))
                .overlay {
                    if hasError {
                        RoundedRectangle(cornerRadius: Board.chipRadius, style: .continuous).strokeBorder(DuriseoColor.danger600, lineWidth: Board.chipErrorBorder)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: 메모·알림 보내기

    private var noteField: some View {
        VStack(alignment: .leading, spacing: Board.labelGap) {
            Text("event.edit.noteLabel", bundle: .module)
                .duriseoTextStyle(.label)
                .foregroundStyle(DuriseoColor.ink600)
            TextField(text: Binding(get: { state.note }, set: { send(.noteChanged($0)) }), prompt: Text("event.edit.notePlaceholder", bundle: .module), axis: .vertical) {
                Text("event.edit.noteLabel", bundle: .module)
            }
            .lineLimit(2...)
            .duriseoTextStyle(.eventMemo)
            .foregroundStyle(DuriseoColor.ink900)
            .padding(Board.memoPadding)
            .frame(minHeight: Board.memoMinHeight, alignment: .topLeading)
            .overlay(RoundedRectangle(cornerRadius: Board.inputRadius, style: .continuous).strokeBorder(DuriseoColor.line300, lineWidth: 1))
            .accessibilityLabel(Text("event.edit.noteLabel", bundle: .module))
        }
    }

    private var notifyCard: some View {
        HStack(spacing: Board.notifyGap) {
            VStack(alignment: .leading, spacing: Board.notifyTextGap) {
                Text("event.edit.notify", bundle: .module)
                    .duriseoTextStyle(.actionText)
                    .foregroundStyle(DuriseoColor.ink900)
                Text("event.edit.notifyDescription", bundle: .module)
                    .duriseoTextStyle(.footnote)
                    .foregroundStyle(DuriseoColor.ink600)
            }
            Spacer(minLength: 0)
            Toggle(isOn: Binding(get: { state.notifyPartner }, set: { send(.notifyChanged($0)) })) {
                Text("event.edit.notify", bundle: .module)
            }
            .labelsHidden()
            .tint(DuriseoColor.brand500)
        }
        .padding(Board.notifyPadding)
        .overlay(RoundedRectangle(cornerRadius: Board.notifyRadius, style: .continuous).strokeBorder(DuriseoColor.line100, lineWidth: 1))
    }

    // MARK: 시트

    @ViewBuilder
    private var sheets: some View {
        switch state.sheet {
        case .date(let field):
            StartDatePickerSheet(
                selected: field == .start ? state.startDate : state.endDate,
                today: state.startDate,
                kind: .eventDate(title: field == .start ? String(localized: "event.edit.startDateSheet", bundle: .module) : String(localized: "event.edit.endDateSheet", bundle: .module)),
                onSave: { send(.dateConfirmed($0)) },
                onDismiss: { send(.dismissSheet) }
            )
        case .time(let field):
            TimeWheelSheet(
                title: field == .start ? String(localized: "event.edit.startTimeSheet", bundle: .module) : String(localized: "event.edit.endTimeSheet", bundle: .module),
                time: field == .start ? state.startTime : state.endTime,
                timeZone: state.timeZone,
                onDone: { send(.timeConfirmed(hour: $0.hour, minute: $0.minute)) },
                onDismiss: { send(.dismissSheet) }
            )
        case .reminder:
            DuriseoBottomSheet(spacing: DuriseoBoard.Sheet.dateSpacing, onDismiss: { send(.dismissSheet) }) {
                VStack(alignment: .leading, spacing: Board.sheetTitleGap) {
                    Text("event.edit.reminder", bundle: .module)
                        .duriseoTextStyle(.sheetTitle)
                        .foregroundStyle(DuriseoColor.ink900)
                        .padding(.top, DuriseoSpacing.space1)
                        .accessibilityAddTraits(.isHeader)
                    Text("event.detail.reminderHint", bundle: .module)
                        .duriseoTextStyle(.statusNote)
                        .foregroundStyle(DuriseoColor.ink600)
                }
                ReminderChips(isAllDay: state.isAllDay, selected: state.reminder) { send(.pickReminder($0)) }
                    .padding(Board.sheetChipsPadding)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button { send(.dismissSheet) } label: {
                    Text("event.edit.done", bundle: .module)
                }
                .buttonStyle(.duriseoPrimary)
            }
        case nil:
            EmptyView()
        }
    }
}

/// 시간 시트 (design-system "시간 휠"). 휠은 iOS 기본(사용자 결정 2026-12-13): 오전·오후, 시, 분(1분 단위). [완료]에서만 정한다
struct TimeWheelSheet: View {
    let title: String
    let timeZone: TimeZone
    let onDone: (EventEditState.Clock) -> Void
    let onDismiss: () -> Void
    @State private var date: Date

    init(title: String, time: EventEditState.Clock, timeZone: TimeZone, onDone: @escaping (EventEditState.Clock) -> Void, onDismiss: @escaping () -> Void) {
        self.title = title
        self.timeZone = timeZone
        self.onDone = onDone
        self.onDismiss = onDismiss
        _date = State(initialValue: EventRules.date(LocalDate(year: 2026, month: 1, day: 1)!, hour: time.hour, minute: time.minute, in: timeZone))
    }

    var body: some View {
        DuriseoBottomSheet(spacing: DuriseoBoard.Sheet.dateSpacing, onDismiss: onDismiss) {
            Text(title)
                .duriseoTextStyle(.sheetTitle)
                .foregroundStyle(DuriseoColor.ink900)
                .padding(.top, DuriseoSpacing.space1)
                .accessibilityAddTraits(.isHeader)
            DatePicker(selection: $date, displayedComponents: .hourAndMinute) {
                Text(title)
            }
            .datePickerStyle(.wheel)
            .labelsHidden()
            .environment(\.locale, Locale(identifier: "ko_KR"))
            .environment(\.timeZone, timeZone)
            .frame(maxWidth: .infinity)
            .frame(height: DuriseoBoard.CalendarHome.wheelHeight)
            .clipped()
            Button {
                var calendar = Calendar(identifier: .gregorian)
                calendar.timeZone = timeZone
                let parts = calendar.dateComponents([.hour, .minute], from: date)
                onDone(EventEditState.Clock(hour: parts.hour ?? 0, minute: parts.minute ?? 0))
            } label: {
                Text("event.edit.done", bundle: .module)
            }
            .buttonStyle(.duriseoPrimary)
        }
    }
}

// MARK: - Preview

private struct EventEditPreview: View {
    let state: EventEditState
    var body: some View {
        EventEditScreen(state: state) { _ in }
            .environment(\.personColors, PersonColors(myKey: "pick-orange", partnerKey: "pick-blue", togetherKey: "pick-purple"))
            .onAppear { DuriseoFonts.register() }
    }
}

extension CalendarSample {
    static func edit(couple: Bool = true, edit: Bool = false, readOnly: Bool = false, allDay: Bool = false, endError: Bool = false, loading: Bool = false, sheet: EventEditState.Sheet? = nil) -> EventEditState {
        var state = EventEditState(mode: edit || readOnly ? .edit("e") : .new(today), today: today, timeZone: seoul)
        state.loaded = true
        state.isCouple = couple
        state.targetReadOnly = readOnly
        state.title = edit || readOnly || endError || loading ? "저녁 데이트" : ""
        state.note = readOnly ? "[식당 이름] 예약 완료 · 7시 20분 역 앞에서" : ""
        state.together = readOnly
        state.isAllDay = allDay
        state.startTime = .init(hour: 19, minute: 30)
        state.endTime = endError ? .init(hour: 18, minute: 0) : .init(hour: 21, minute: 30)
        state.isLoading = loading
        state.sheet = sheet
        return state
    }
}

#Preview("일정 작성") { EventEditPreview(state: CalendarSample.edit()) }
#Preview("일정 작성 개인 공간") { EventEditPreview(state: CalendarSample.edit(couple: false)) }
#Preview("일정 작성 하루 종일") { EventEditPreview(state: CalendarSample.edit(allDay: true)) }
#Preview("일정 수정") { EventEditPreview(state: CalendarSample.edit(edit: true)) }
#Preview("일정 수정 상대의 함께 일정") { EventEditPreview(state: CalendarSample.edit(readOnly: true)) }
#Preview("일정 작성 오류") { EventEditPreview(state: CalendarSample.edit(endError: true)) }
#Preview("일정 작성 요청 중") { EventEditPreview(state: CalendarSample.edit(loading: true)) }
#Preview("일정 작성 날짜 시트") { EventEditPreview(state: CalendarSample.edit(sheet: .date(.start))) }
#Preview("일정 작성 시간 시트") { EventEditPreview(state: CalendarSample.edit(sheet: .time(.start))) }
#Preview("일정 작성 내 알림 시트") { EventEditPreview(state: CalendarSample.edit(sheet: .reminder)) }
