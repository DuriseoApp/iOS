import Domain
import SwiftUI

/// 처음 만난 날 선택 시트 (design-system "처음 만난 날 선택 시트"·"연도·월 선택", 보드 `StartDateSheet.dc.html`).
/// 1950-01-01 ~ 오늘만 고를 수 있다 (FR-COUPLE-04 AC3, D-74). 지우기 버튼은 없다 (D-84).
/// 저장은 부르는 쪽이 정한다: 연결 완료 시트는 칸만 채우고(D-98), 전체 메뉴는 서버에 저장한다
public struct StartDatePickerSheet: View {
    /// 처음 만난 날(기본), 또는 일정 날짜 시트 (design-system "일정 날짜 시트": 제목만 다르고 설명·안내 줄이 없고 [완료], 2050-12-31까지 미래도 고른다)
    public enum Kind: Equatable, Sendable {
        case startDate
        case eventDate(title: String)
    }

    /// 고를 수 있는 마지막 날 (처음 만난 날은 오늘, 일정은 2050-12-31)
    private let today: LocalDate
    private let kind: Kind
    private let onSave: (LocalDate) -> Void
    private let onDismiss: (() -> Void)?

    @State private var model: StartDatePickerModel

    public init(selected: LocalDate?, today: LocalDate, kind: Kind = .startDate, onSave: @escaping (LocalDate) -> Void, onDismiss: (() -> Void)?) {
        let latest = kind == .startDate ? today : LocalDate.maximum
        self.today = latest
        self.kind = kind
        self.onSave = onSave
        self.onDismiss = onDismiss
        _model = State(initialValue: StartDatePickerModel(selected: selected, today: latest))
    }

    public var body: some View {
        DuriseoBottomSheet(spacing: DuriseoBoard.Sheet.dateSpacing, onDismiss: onDismiss) {
            VStack(alignment: .leading, spacing: 6) {
                title
                    .duriseoTextStyle(.sheetTitle)
                    .foregroundStyle(DuriseoColor.ink900)
                    .padding(.top, DuriseoSpacing.space1)
                    .accessibilityAddTraits(.isHeader)
                if kind == .startDate {
                    Text("startDate.description", bundle: .module)
                        .duriseoTextStyle(.statusNote)
                        .foregroundStyle(DuriseoColor.ink600)
                }
            }
            monthHeader
            if model.isYearMonthOpen {
                yearMonthPicker
            } else {
                dayGrid
            }
            if kind == .startDate {
                Text("startDate.rangeNote", bundle: .module)
                    .duriseoTextStyle(.caption.with(weight: 400))
                    .foregroundStyle(DuriseoColor.ink600)
                    .padding(.top, -6)
            }
            Button {
                if let selected = model.selected { onSave(selected) }
            } label: {
                if kind == .startDate {
                    Text("startDate.save", bundle: .module)
                } else {
                    Text("startDate.done", bundle: .module)
                }
            }
            .buttonStyle(.duriseoPrimary)
            .disabled(model.selected == nil)
        }
    }

    private var title: Text {
        switch kind {
        case .startDate: Text("startDate.title", bundle: .module)
        case .eventDate(let title): Text(title)
        }
    }

    // MARK: 월 제목 줄

    private var monthLabel: String {
        String(localized: "startDate.month \(String(model.displayedYear)) \(String(model.displayedMonth))", bundle: .module)
    }

    private var monthHeader: some View {
        HStack(spacing: 0) {
            Button { model.isYearMonthOpen.toggle() } label: {
                HStack(spacing: DuriseoSpacing.space1) {
                    Text(monthLabel)
                        .duriseoTextStyle(.titleMedium)
                        .foregroundStyle(DuriseoColor.ink900)
                    (model.isYearMonthOpen ? DuriseoIcon.chevronUp : DuriseoIcon.chevronDown).image
                        .resizable()
                        .frame(width: DuriseoBoard.Sheet.smallIcon, height: DuriseoBoard.Sheet.smallIcon)
                        .foregroundStyle(DuriseoColor.ink900)
                }
                .frame(height: DuriseoSize.touch)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "startDate.pickYearMonth \(monthLabel)", bundle: .module))
            Spacer(minLength: 0)
            if !model.isYearMonthOpen {
                navButton(.chevronLeft, label: "startDate.previousMonth", enabled: model.canGoToPreviousMonth) { model.moveMonth(by: -1) }
                navButton(.chevronRight, label: "startDate.nextMonth", enabled: model.canGoToNextMonth) { model.moveMonth(by: 1) }
            }
        }
    }

    private func navButton(_ icon: DuriseoIcon, label: LocalizedStringKey, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            icon.image
                .resizable()
                .frame(width: DuriseoBoard.Sheet.navIcon, height: DuriseoBoard.Sheet.navIcon)
                .foregroundStyle(enabled ? DuriseoColor.ink600 : DuriseoColor.ink300)
                .frame(width: DuriseoSize.touch, height: DuriseoSize.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(Text(label, bundle: .module))
    }

    // MARK: 달력

    private static let weekdayKeys: [LocalizedStringKey] = ["weekday.sun", "weekday.mon", "weekday.tue", "weekday.wed", "weekday.thu", "weekday.fri", "weekday.sat"]

    private var dayGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
        return LazyVGrid(columns: columns, spacing: 2) {
            ForEach(0..<7, id: \.self) { index in
                Text(Self.weekdayKeys[index], bundle: .module)
                    .duriseoTextStyle(.weekdayHeader)
                    .foregroundStyle(index == 0 ? DuriseoColor.danger600 : DuriseoColor.ink500)
                    .frame(height: DuriseoBoard.Sheet.weekdayRowHeight)
            }
            ForEach(model.cells) { cell in
                dayCell(cell)
            }
        }
    }

    @ViewBuilder
    private func dayCell(_ cell: StartDatePickerModel.Cell) -> some View {
        if let date = cell.date {
            let isSelected = model.selected == date
            let enabled = StartDateRules.isSelectable(date, today: today)
            let dayLabel = String(localized: "startDate.day \(String(date.month)) \(String(date.day))", bundle: .module)
            Button { model.selected = date } label: {
                Text(String(date.day))
                    .duriseoTextStyle(isSelected ? .calendarDay.with(weight: 700) : .calendarDay)
                    .foregroundStyle(isSelected ? DuriseoColor.onBrand : (!enabled ? DuriseoColor.ink300 : (cell.column == 0 ? DuriseoColor.danger600 : DuriseoColor.ink900)))
                    .frame(width: DuriseoBoard.Sheet.dayCircle, height: DuriseoBoard.Sheet.dayCircle)
                    .background(Circle().fill(isSelected ? DuriseoColor.brand500 : Color.clear))
                    .frame(maxWidth: .infinity)
                    .frame(height: DuriseoBoard.Sheet.dayRowHeight)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!enabled)
            .accessibilityLabel(isSelected ? String(localized: "startDate.selected \(dayLabel)", bundle: .module) : dayLabel)
        } else {
            Color.clear.frame(height: DuriseoBoard.Sheet.dayRowHeight).accessibilityHidden(true)
        }
    }

    // MARK: 연도·월 선택

    private var yearMonthPicker: some View {
        VStack(spacing: DuriseoSpacing.space3) {
            HStack(spacing: DuriseoSpacing.space2) {
                navButton(.chevronLeft, label: "startDate.previousYear", enabled: model.pickerYear > LocalDate.minimum.year) { model.pickerYear -= 1 }
                Text("startDate.year \(String(model.pickerYear))", bundle: .module)
                    .duriseoTextStyle(.titleMedium)
                    .foregroundStyle(DuriseoColor.ink900)
                    .frame(minWidth: DuriseoBoard.Sheet.yearMinWidth)
                    .accessibilityAddTraits(.updatesFrequently)
                navButton(.chevronRight, label: "startDate.nextYear", enabled: model.pickerYear < today.year) { model.pickerYear += 1 }
            }
            .frame(maxWidth: .infinity)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DuriseoSpacing.space2), count: 3), spacing: DuriseoSpacing.space2) {
                ForEach(1...12, id: \.self) { month in
                    monthChip(month)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("startDate.yearMonthGroup", bundle: .module))
    }

    private func monthChip(_ month: Int) -> some View {
        let enabled = StartDateRules.isMonthSelectable(year: model.pickerYear, month: month, today: today)
        let isOn = model.pickerYear == model.displayedYear && month == model.displayedMonth
        return Button { model.pickMonth(month) } label: {
            Text("startDate.monthChip \(String(month))", bundle: .module)
                .duriseoTextStyle(isOn ? .monthChip.with(weight: 600) : .monthChip)
                .foregroundStyle(isOn ? DuriseoColor.onBrand : (enabled ? DuriseoColor.ink700 : DuriseoColor.ink300))
                .frame(maxWidth: .infinity)
                .frame(height: DuriseoBoard.Sheet.monthChipHeight)
                .background(Capsule().fill(isOn ? DuriseoColor.brand500 : DuriseoColor.surface0))
                .overlay { if !isOn { Capsule().strokeBorder(DuriseoColor.line200, lineWidth: 1) } }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// 시트 안 상태 (보여 주는 달, 고른 날, 연도·월 선택). 범위 계산은 `StartDateRules`
struct StartDatePickerModel: Equatable {
    struct Cell: Identifiable, Equatable {
        let id: Int
        let date: LocalDate?
        let column: Int
    }

    let today: LocalDate
    var selected: LocalDate?
    private(set) var displayedYear: Int
    private(set) var displayedMonth: Int
    var isYearMonthOpen = false {
        didSet { if isYearMonthOpen { pickerYear = displayedYear } }
    }
    var pickerYear: Int

    init(selected: LocalDate?, today: LocalDate) {
        self.today = today
        self.selected = selected
        let shown = selected ?? today
        displayedYear = shown.year
        displayedMonth = shown.month
        pickerYear = shown.year
    }

    var canGoToPreviousMonth: Bool {
        StartDateRules.isMonthSelectable(year: displayedMonth == 1 ? displayedYear - 1 : displayedYear, month: displayedMonth == 1 ? 12 : displayedMonth - 1, today: today)
    }

    var canGoToNextMonth: Bool {
        StartDateRules.isMonthSelectable(year: displayedMonth == 12 ? displayedYear + 1 : displayedYear, month: displayedMonth == 12 ? 1 : displayedMonth + 1, today: today)
    }

    mutating func moveMonth(by delta: Int) {
        let index = displayedYear * 12 + (displayedMonth - 1) + delta
        let year = index / 12, month = index % 12 + 1
        guard StartDateRules.isMonthSelectable(year: year, month: month, today: today) else { return }
        displayedYear = year
        displayedMonth = month
    }

    /// 월 칩을 누르면 그 달로 가고 연도·월 선택을 닫는다 (보드 동작)
    mutating func pickMonth(_ month: Int) {
        guard StartDateRules.isMonthSelectable(year: pickerYear, month: month, today: today) else { return }
        displayedYear = pickerYear
        displayedMonth = month
        isYearMonthOpen = false
    }

    var cells: [Cell] {
        let first = LocalDate.firstWeekday(year: displayedYear, month: displayedMonth)
        let count = LocalDate.numberOfDays(year: displayedYear, month: displayedMonth)
        var cells = (0..<first).map { Cell(id: -1 - $0, date: nil, column: $0) }
        for day in 1...count {
            cells.append(Cell(id: day, date: LocalDate(year: displayedYear, month: displayedMonth, day: day), column: (first + day - 1) % 7))
        }
        return cells
    }
}

#Preview("처음 만난 날 시트") {
    StartDatePickerSheet(selected: LocalDate(year: 2026, month: 4, day: 7), today: LocalDate(year: 2026, month: 4, day: 20)!, onSave: { _ in }, onDismiss: {})
        .onAppear { DuriseoFonts.register() }
}
