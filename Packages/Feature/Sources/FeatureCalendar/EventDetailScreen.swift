import CoreDesignSystem
import Domain
import SwiftUI

/// SCR-CAL-02 일정 상세 (`EventDetail.dc.html`). 탭이 없는 화면이라 스낵바는 위에서 40
struct EventDetailScreen: View {
    let state: EventDetailState
    let send: (EventDetailIntent) -> Void

    @Environment(\.personColors) private var personColors
    private typealias Board = DuriseoBoard.EventDetail

    var body: some View {
        VStack(spacing: 0) {
            appBar
            if let event = state.event {
                ScrollView {
                    content(event)
                        .padding(Board.bodyPadding)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if state.canEdit {
                    deleteBar
                }
            } else {
                Spacer()
            }
        }
        .background(DuriseoColor.surface0.ignoresSafeArea())
        .duriseoOverlays(
            dialog: state.isDeleteDialogOpen ? Self.deleteDialog(isCouple: state.isCouple) : nil,
            isLoading: state.isLoading,
            snackbar: state.snackbar?.text,
            onDialogCancel: { send(.cancelDelete) },
            onDialogConfirm: { send(.confirmDelete) }
        )
        .snackbarAutoDismiss(state.snackbar) { send(.snackbarDismissed) }
    }

    /// 삭제 확인 (FR-CAL-03 AC6, D-109). 본문은 커플·개인 공간이 다르다
    static func deleteDialog(isCouple: Bool) -> DuriseoDialogContent {
        DuriseoDialogContent(
            title: String(localized: "event.delete.title", bundle: .module),
            message: isCouple ? String(localized: "event.delete.body", bundle: .module) : String(localized: "event.delete.body.personal", bundle: .module),
            confirmTitle: String(localized: "event.delete.confirm", bundle: .module),
            role: .destructive
        )
    }

    private var appBar: some View {
        ZStack {
            Text("event.detail.title", bundle: .module)
                .duriseoTextStyle(.titleMedium)
                .foregroundStyle(DuriseoColor.ink900)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 0) {
                EventIconButton(icon: .back, label: "event.back") { send(.tapBack) }
                Spacer()
                if state.canEdit {
                    Button { send(.tapEdit) } label: {
                        Text("event.detail.edit", bundle: .module)
                            .duriseoTextStyle(.appBarAction)
                            .foregroundStyle(DuriseoColor.brand700)
                            .padding(.horizontal, Board.textButtonPadding)
                            .frame(height: DuriseoBoard.iconButton)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } else {
                    Color.clear.frame(width: DuriseoBoard.iconButton, height: DuriseoBoard.iconButton)
                }
            }
        }
        .padding(.horizontal, Board.appBarPadding)
        .frame(height: DuriseoSize.appBar)
    }

    private func content(_ event: Event) -> some View {
        let target = state.target ?? .me
        let lines = EventFormat.lines(of: event, in: state.timeZone)
        return VStack(alignment: .leading, spacing: Board.sectionGap) {
            VStack(alignment: .leading, spacing: Board.titleGap) {
                HStack(spacing: Board.whoGap) {
                    DuriseoColorDot(personColors.color(of: target), size: Board.whoDot)
                    Text(EventFormat.target(target))
                        .duriseoTextStyle(.personTag)
                        .foregroundStyle(DuriseoColor.ink900)
                }
                .padding(Board.whoPadding)
                .overlay(Capsule().strokeBorder(DuriseoColor.line200, lineWidth: 1))
                Text(event.title)
                    .duriseoTextStyle(.eventDetailTitle)
                    .foregroundStyle(DuriseoColor.ink900)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(spacing: 0) {
                infoRow(icon: .calendar, label: "event.detail.start", value: lines.start, padding: Board.rowPadding, minHeight: Board.rowMinHeight)
                divider
                infoRow(icon: nil, label: "event.detail.end", value: lines.end, padding: Board.rowPadding, minHeight: Board.rowMinHeight)
                divider
                infoRow(icon: .person, label: "event.detail.author", value: state.authorName, padding: Board.authorRowPadding, minHeight: Board.authorRowMinHeight)
            }
            .overlay(RoundedRectangle(cornerRadius: Board.infoRadius, style: .continuous).strokeBorder(DuriseoColor.line100, lineWidth: 1))
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("event.detail.info", bundle: .module))
            if let note = event.note, !note.isEmpty {
                VStack(alignment: .leading, spacing: Board.memoGap) {
                    Text("event.detail.note", bundle: .module)
                        .duriseoTextStyle(.label)
                        .foregroundStyle(DuriseoColor.ink600)
                        .accessibilityAddTraits(.isHeader)
                    Text(note)
                        .duriseoTextStyle(.eventMemo)
                        .foregroundStyle(DuriseoColor.ink900)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(Board.memoPadding)
                        .background(RoundedRectangle(cornerRadius: Board.memoRadius, style: .continuous).fill(DuriseoColor.surface50))
                }
            }
            reminderSection(event)
            if !state.canEdit {
                Text("event.detail.readOnly", bundle: .module)
                    .duriseoTextStyle(.statusNote)
                    .foregroundStyle(DuriseoColor.ink600)
            }
        }
    }

    private var divider: some View {
        Rectangle().fill(DuriseoColor.line100).frame(height: 1)
    }

    private func infoRow(icon: DuriseoIcon?, label: LocalizedStringKey, value: String, padding: EdgeInsets, minHeight: CGFloat) -> some View {
        HStack(alignment: .top, spacing: Board.rowSpacing) {
            Group {
                if let icon {
                    icon.image.resizable().frame(width: Board.rowIcon, height: Board.rowIcon)
                } else {
                    Color.clear.frame(width: Board.rowIcon, height: Board.rowIcon)
                }
            }
            .foregroundStyle(DuriseoColor.ink600)
            .padding(.top, 1)
            .accessibilityHidden(true)
            Text(label, bundle: .module)
                .duriseoTextStyle(.infoLabel)
                .foregroundStyle(DuriseoColor.ink600)
                .frame(width: Board.labelWidth, alignment: .leading)
            Text(value)
                .duriseoTextStyle(.infoValue)
                .foregroundStyle(DuriseoColor.ink900)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(padding)
        .frame(minHeight: minHeight)
        .accessibilityElement(children: .combine)
    }

    private func reminderSection(_ event: Event) -> some View {
        VStack(alignment: .leading, spacing: Board.reminderGap) {
            HStack(alignment: .firstTextBaseline) {
                HStack(spacing: Board.reminderIconGap) {
                    DuriseoIcon.bell.image
                        .resizable()
                        .frame(width: Board.reminderIcon, height: Board.reminderIcon)
                        .accessibilityHidden(true)
                    Text("event.detail.reminder", bundle: .module)
                        .duriseoTextStyle(.label)
                }
                .foregroundStyle(DuriseoColor.ink600)
                .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("event.detail.reminderHint", bundle: .module)
                    .duriseoTextStyle(.caption.with(weight: 400))
                    .foregroundStyle(DuriseoColor.ink500)
            }
            ReminderChips(isAllDay: event.isAllDay, selected: state.reminder) { send(.pickReminder($0)) }
        }
    }

    private var deleteBar: some View {
        Button { send(.tapDelete) } label: {
            Text("event.detail.delete", bundle: .module)
                .duriseoTextStyle(.actionText)
                .foregroundStyle(DuriseoColor.danger700)
                .frame(maxWidth: .infinity)
                .frame(height: Board.deleteHeight)
                .overlay(RoundedRectangle(cornerRadius: Board.deleteRadius, style: .continuous).strokeBorder(DuriseoColor.line200, lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(Board.deleteBarPadding)
        .overlay(alignment: .top) { divider }
    }
}

/// 내 알림 칩 줄 (SCR-CAL-02 본문, SCR-CAL-03 알림 시트). 고른 칩은 `ink-900` 채움
struct ReminderChips: View {
    let isAllDay: Bool
    let selected: ReminderOption?
    let onPick: (ReminderOption?) -> Void

    private typealias Board = DuriseoBoard.EventDetail

    var body: some View {
        FlowLayout(spacing: Board.chipGap) {
            ForEach(Array(EventFormat.reminderChoices(isAllDay: isAllDay).enumerated()), id: \.offset) { _, option in
                let isOn = option == selected
                Button { onPick(option) } label: {
                    Text(EventFormat.reminder(option))
                        .duriseoTextStyle(DuriseoTextStyle.reminderChip.with(weight: isOn ? 600 : 500))
                        .foregroundStyle(isOn ? DuriseoColor.onBrand : DuriseoColor.ink700)
                        .padding(.horizontal, Board.chipPadding)
                        .frame(height: Board.chipHeight)
                        .background(Capsule().fill(isOn ? DuriseoColor.ink900 : DuriseoColor.surface0))
                        .overlay {
                            if !isOn { Capsule().strokeBorder(DuriseoColor.line200, lineWidth: 1) }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? [.isSelected] : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("event.detail.reminder", bundle: .module))
    }
}

/// 줄이 넘치면 다음 줄로 넘기는 가로 배치 (칩 줄)
struct FlowLayout: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, maxX: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            maxX = max(maxX, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: min(maxX, width), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

/// 앱바 아이콘 버튼 48 (아이콘 24)
struct EventIconButton: View {
    let icon: DuriseoIcon
    let label: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            icon.image
                .resizable()
                .frame(width: DuriseoSize.icon, height: DuriseoSize.icon)
                .foregroundStyle(DuriseoColor.ink900)
                .frame(width: DuriseoBoard.iconButton, height: DuriseoBoard.iconButton)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label, bundle: .module))
    }
}

extension PersonColors {
    func color(of target: EventTarget) -> TokenColor {
        switch target {
        case .me: me
        case .partner: partner
        case .together: together
        }
    }
}

// MARK: - Preview

private struct EventDetailPreview: View {
    let state: EventDetailState
    var body: some View {
        EventDetailScreen(state: state) { _ in }
            .environment(\.personColors, PersonColors(myKey: "pick-orange", partnerKey: "pick-blue", togetherKey: "pick-purple"))
            .onAppear { DuriseoFonts.register() }
    }
}

extension CalendarSample {
    static func detail(_ event: Event, me: Me = me(), dialog: Bool = false) -> EventDetailState {
        var state = EventDetailState(id: event.id, timeZone: seoul)
        state.me = me
        state.event = event
        state.isDeleteDialogOpen = dialog
        return state
    }

    static var dinner: Event { events[1] }
    static var partnerEvent: Event { events[2] }
    static var trip: Event { events[3] }
}

#Preview("일정 상세") { EventDetailPreview(state: CalendarSample.detail(CalendarSample.dinner)) }
#Preview("일정 상세 상대 일정") { EventDetailPreview(state: CalendarSample.detail(CalendarSample.partnerEvent)) }
#Preview("일정 상세 여러 날") { EventDetailPreview(state: CalendarSample.detail(CalendarSample.trip)) }
#Preview("일정 상세 개인 공간") { EventDetailPreview(state: CalendarSample.detail(CalendarSample.events[0], me: CalendarSample.me(couple: false))) }
#Preview("일정 상세 삭제 다이얼로그") { EventDetailPreview(state: CalendarSample.detail(CalendarSample.dinner, dialog: true)) }
#Preview("일정 상세 개인 공간 삭제") { EventDetailPreview(state: CalendarSample.detail(CalendarSample.events[0], me: CalendarSample.me(couple: false), dialog: true)) }
