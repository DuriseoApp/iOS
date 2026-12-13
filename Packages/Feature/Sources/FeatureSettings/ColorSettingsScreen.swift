import CoreDesignSystem
import Domain
import SwiftUI

/// SCR-SET-03 우리 색상 (보드 `ColorSettings.dc.html`)
public struct ColorSettingsScreen: View {
    private let state: ColorSettingsState
    private let send: (ColorSettingsIntent) -> Void

    public init(state: ColorSettingsState, send: @escaping (ColorSettingsIntent) -> Void) {
        self.state = state
        self.send = send
    }

    public var body: some View {
        VStack(spacing: 0) {
            appBar
            ScrollView {
                if let selection = state.selection {
                    VStack(alignment: .leading, spacing: DuriseoBoard.Colors.sectionSpacing) {
                        preview
                        targets(selection)
                        palette(selection)
                        VStack(alignment: .leading, spacing: DuriseoBoard.Colors.eventSpacing) {
                            Text(state.isCouple ? "colors.note.couple" : "colors.note.solo", bundle: .module)
                                .duriseoTextStyle(.statusNote)
                                .foregroundStyle(DuriseoColor.ink600)
                            Button { send(.tapReset) } label: {
                                Text("colors.reset", bundle: .module)
                                    .duriseoTextStyle(.smallButton)
                                    .underline()
                                    .foregroundStyle(DuriseoColor.ink600)
                                    .frame(minHeight: DuriseoSize.touch)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(DuriseoBoard.Colors.pagePadding)
                }
            }
        }
        .background(DuriseoColor.surface0.ignoresSafeArea())
        .duriseoOverlays(dialog: nil, isLoading: state.isLoading, snackbar: state.snackbar?.text, onDialogCancel: {}, onDialogConfirm: {})
    }

    /// 앱바: 뒤로, "우리 색상", 완료 (`brand-700` 16 / 700)
    private var appBar: some View {
        ZStack {
            Text("colors.title", bundle: .module)
                .duriseoTextStyle(.titleMedium)
                .foregroundStyle(DuriseoColor.ink900)
                .accessibilityAddTraits(.isHeader)
            HStack {
                Button { send(.tapBack) } label: {
                    DuriseoIcon.back.image.resizable().frame(width: DuriseoSize.icon, height: DuriseoSize.icon)
                        .foregroundStyle(DuriseoColor.ink900)
                        .frame(width: DuriseoBoard.iconButton, height: DuriseoBoard.iconButton)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("nav.back", bundle: .module))
                Spacer(minLength: 0)
                Button { send(.tapDone) } label: {
                    Text("colors.done", bundle: .module)
                        .duriseoTextStyle(.primaryButton)
                        .foregroundStyle(DuriseoColor.brand700)
                        .padding(.horizontal, DuriseoBoard.Menu.rowIconGap)
                        .frame(height: DuriseoBoard.iconButton)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, DuriseoSpacing.space2)
        .frame(height: DuriseoSize.appBar)
    }

    // MARK: 미리보기 (오늘이 든 주, 보드 샘플)

    private var colors: PersonColors { state.personColors }

    private func tokenColor(_ who: ColorSettingsState.Target) -> TokenColor {
        switch who {
        case .me: colors.me
        case .partner: colors.partner
        case .together: colors.together
        }
    }

    private var preview: some View {
        VStack(spacing: DuriseoBoard.Colors.previewSpacing) {
            HStack {
                Text("colors.preview", bundle: .module).duriseoTextStyle(.tag).foregroundStyle(DuriseoColor.ink600)
                Spacer(minLength: 0)
                HStack(spacing: DuriseoBoard.Colors.previewAvatarOverlap) {
                    previewAvatar("profile.letter.me", colors.me)
                    if state.isCouple { previewAvatar("profile.letter.partner", colors.partner) }
                }
            }
            HStack(spacing: 0) {
                ForEach(PreviewWeek.days(containing: state.today), id: \.self) { date in
                    previewDay(date)
                }
            }
            .padding(.vertical, DuriseoSpacing.space2)
            .background(RoundedRectangle(cornerRadius: DuriseoRadius.md, style: .continuous).fill(DuriseoColor.surface0))
            VStack(spacing: DuriseoBoard.Colors.eventSpacing) {
                ForEach(Array(PreviewWeek.events(couple: state.isCouple).enumerated()), id: \.offset) { _, event in
                    previewEvent(event)
                }
            }
        }
        .padding(DuriseoBoard.Colors.previewPadding)
        .background(RoundedRectangle(cornerRadius: DuriseoRadius.xl, style: .continuous).fill(DuriseoColor.surface100))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("colors.preview", bundle: .module))
    }

    private func previewAvatar(_ key: String.LocalizationValue, _ color: TokenColor) -> some View {
        DuriseoAvatar(letter: String(localized: key, bundle: .module), color: color, size: DuriseoBoard.Colors.previewAvatar, fontSize: DuriseoBoard.Colors.previewAvatarFont)
            .overlay(Circle().strokeBorder(DuriseoColor.surface100, lineWidth: DuriseoBoard.Colors.ringOuter).padding(-DuriseoBoard.Colors.ringOuter))
    }

    private func previewDay(_ date: LocalDate) -> some View {
        let column = date.days(since: PreviewWeek.days(containing: state.today)[0])
        return VStack(spacing: DuriseoSpacing.space1) {
            Text(Self.weekdays[column], bundle: .module)
                .duriseoTextStyle(.previewWeekday)
                .foregroundStyle(DuriseoColor.ink500)
            Text(String(date.day))
                .duriseoTextStyle(date == state.today ? DuriseoTextStyle.previewDay.with(weight: 700) : .previewDay)
                .foregroundStyle(column == 0 ? DuriseoColor.danger600 : DuriseoColor.ink900)
            HStack(spacing: DuriseoBoard.Colors.previewDotGap) {
                ForEach(Array(PreviewWeek.dots(column: column, couple: state.isCouple).enumerated()), id: \.offset) { _, who in
                    DuriseoColorDot(tokenColor(who), size: DuriseoBoard.Colors.previewDot)
                }
            }
            .frame(height: DuriseoBoard.Colors.previewDot)
        }
        .frame(maxWidth: .infinity)
    }

    private func previewEvent(_ event: PreviewWeek.Event) -> some View {
        HStack(spacing: DuriseoBoard.Profile.colorDotsTrailing) {
            Group {
                if let time = event.time { Text(verbatim: time) } else { Text("colors.sample.memo", bundle: .module) }
            }
            .duriseoTextStyle(.tag)
            .foregroundStyle(DuriseoColor.ink600)
            .frame(width: DuriseoBoard.Colors.eventTimeWidth, alignment: .leading)
            Text(event.title, bundle: .module)
                .duriseoTextStyle(DuriseoTextStyle.bodySmall.with(weight: 600))
                .foregroundStyle(DuriseoColor.ink900)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: DuriseoBoard.Profile.tagGap) {
                DuriseoColorDot(tokenColor(event.who), size: DuriseoBoard.Profile.tagDot)
                Text(Self.targetLabel(event.who), bundle: .module).duriseoTextStyle(.tag)
            }
            .foregroundStyle(DuriseoColor.ink900)
            .padding(DuriseoBoard.Colors.whoPadding)
            .overlay(Capsule().strokeBorder(DuriseoColor.line200, lineWidth: 1))
        }
        .padding(.horizontal, DuriseoSpacing.space3)
        .frame(height: DuriseoBoard.Colors.eventHeight)
        .background(RoundedRectangle(cornerRadius: DuriseoRadius.sm, style: .continuous).fill(DuriseoColor.surface0))
    }

    private static let weekdays: [LocalizedStringKey] = ["colors.weekday.0", "colors.weekday.1", "colors.weekday.2", "colors.weekday.3", "colors.weekday.4", "colors.weekday.5", "colors.weekday.6"]

    static func targetLabel(_ target: ColorSettingsState.Target) -> LocalizedStringKey {
        switch target {
        case .me: "colors.target.me"
        case .partner: "colors.target.partner"
        case .together: "colors.target.together"
        }
    }

    // MARK: 바꿀 대상

    private func targets(_ selection: ColorSettingsState.Selection) -> some View {
        VStack(alignment: .leading, spacing: DuriseoBoard.Profile.colorDotsTrailing) {
            Text("colors.target.title", bundle: .module).duriseoTextStyle(.label).foregroundStyle(DuriseoColor.ink600)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: DuriseoSpacing.space2) {
                ForEach(state.targets, id: \.self) { target in
                    targetCard(target, key: selection[target])
                }
            }
        }
    }

    private func targetCard(_ target: ColorSettingsState.Target, key: String) -> some View {
        let isOn = state.target == target
        let letter: String.LocalizationValue = switch target {
        case .me: "profile.letter.me"
        case .partner: "profile.letter.partner"
        case .together: "profile.letter.together"
        }
        let circle = DuriseoAvatar(letter: String(localized: letter, bundle: .module), color: tokenColor(target), size: DuriseoBoard.Colors.targetCircle, fontSize: DuriseoBoard.Colors.targetCircleFont)
        let texts = VStack(alignment: state.isCouple ? .center : .leading, spacing: DuriseoBoard.Couple.tightGap) {
            Text(Self.targetLabel(target), bundle: .module).duriseoTextStyle(DuriseoTextStyle.bodySmall.with(weight: 700)).foregroundStyle(DuriseoColor.ink900)
            Text(Self.colorName(key)).duriseoTextStyle(DuriseoTextStyle.caption.with(weight: 400)).foregroundStyle(DuriseoColor.ink600)
        }
        return Button { send(.pickTarget(target)) } label: {
            Group {
                if state.isCouple {
                    VStack(spacing: DuriseoSpacing.space1) { circle; texts }
                        .frame(maxWidth: .infinity)
                        .frame(height: DuriseoBoard.Colors.targetHeight)
                } else {
                    HStack(spacing: DuriseoSpacing.space3) { circle; texts; Spacer(minLength: 0) }
                        .padding(.horizontal, DuriseoSpacing.space4)
                        .frame(maxWidth: .infinity)
                        .frame(height: DuriseoBoard.Colors.soloTargetHeight)
                }
            }
            .background(RoundedRectangle(cornerRadius: DuriseoRadius.lg, style: .continuous).fill(DuriseoColor.surface0))
            .overlay(RoundedRectangle(cornerRadius: DuriseoRadius.lg, style: .continuous).strokeBorder(isOn ? DuriseoColor.ink900 : DuriseoColor.line200, lineWidth: isOn ? 2 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    /// 팔레트 이름 (모르는 키는 키 그대로)
    static func colorName(_ key: String) -> String {
        PickPalette.colors.first { $0.key == key }?.label ?? key
    }

    // MARK: 색 고르기

    private func palette(_ selection: ColorSettingsState.Selection) -> some View {
        VStack(alignment: .leading, spacing: DuriseoSpacing.space3) {
            Text("colors.palette.title \(String(localized: Self.targetLabelValue(state.target), bundle: .module))", bundle: .module)
                .duriseoTextStyle(.label)
                .foregroundStyle(DuriseoColor.ink600)
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 6), spacing: DuriseoBoard.Colors.swatchRowGap) {
                ForEach(PickPalette.colors) { pick in
                    swatch(pick, isOn: selection[state.target] == pick.key)
                }
            }
            if state.hasDuplicate {
                Text("colors.duplicate", bundle: .module)
                    .duriseoTextStyle(.statusNote)
                    .foregroundStyle(DuriseoColor.warning800)
                    .padding(DuriseoBoard.Menu.statusPadding)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: DuriseoRadius.sm, style: .continuous).fill(DuriseoColor.warning50))
            }
        }
    }

    static func targetLabelValue(_ target: ColorSettingsState.Target) -> String.LocalizationValue {
        switch target {
        case .me: "colors.target.me"
        case .partner: "colors.target.partner"
        case .together: "colors.target.together"
        }
    }

    /// 색 원 44, 선택은 흰 링 3 + `ink-900` 링 2 + 체크 20 (design-system "우리 색상")
    private func swatch(_ pick: PickColor, isOn: Bool) -> some View {
        Button { send(.pickColor(pick.key)) } label: {
            ZStack {
                Circle().fill(pick.color)
                if isOn {
                    DuriseoIcon.check.image.resizable()
                        .frame(width: DuriseoBoard.Colors.swatchCheck, height: DuriseoBoard.Colors.swatchCheck)
                        .foregroundStyle(onPersonColor(pick.token))
                }
            }
            .frame(width: DuriseoBoard.Colors.swatch, height: DuriseoBoard.Colors.swatch)
            .background {
                if isOn {
                    Circle().fill(DuriseoColor.ink900)
                        .padding(-(DuriseoBoard.Colors.ringInner + DuriseoBoard.Colors.ringOuter))
                        .overlay(Circle().fill(DuriseoColor.surface0).padding(-DuriseoBoard.Colors.ringInner))
                }
            }
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isOn ? String(localized: "colors.swatch.selected \(pick.label)", bundle: .module) : pick.label)
    }
}

/// 미리보기 한 주와 샘플 (보드 `ColorSettings.dc.html` 141~155행). 한 주는 오늘이 든 주 (SCREENS SCR-SET-03)
enum PreviewWeek {
    struct Event {
        let time: String?
        let title: LocalizedStringKey
        let who: ColorSettingsState.Target
    }

    /// 일요일부터 토요일
    static func days(containing today: LocalDate) -> [LocalDate] {
        let weekday = ((today.daysSince1970 % 7) + 7 + 4) % 7
        let sunday = today.daysSince1970 - weekday
        return (0..<7).map { date(fromDays: sunday + $0) }
    }

    /// 요일별 점 (보드는 11~17일 고정: 월·수·금·토)
    static func dots(column: Int, couple: Bool) -> [ColorSettingsState.Target] {
        if couple {
            switch column {
            case 1: [.partner, .together, .me]
            case 3: [.partner]
            case 5: [.me]
            case 6: [.together]
            default: []
            }
        } else {
            switch column {
            case 1: [.me, .me]
            case 4, 5: [.me]
            default: []
            }
        }
    }

    static func events(couple: Bool) -> [Event] {
        couple ? [
            Event(time: "14:00", title: "colors.sample.dentist", who: .partner),
            Event(time: "19:30", title: "colors.sample.dinner", who: .together),
            Event(time: nil, title: "colors.sample.gifts", who: .me),
        ] : [
            Event(time: "07:30", title: "colors.sample.pilates", who: .me),
            Event(time: nil, title: "colors.sample.gifts", who: .me),
        ]
    }

    private static func date(fromDays days: Int) -> LocalDate {
        // civil_from_days (Howard Hinnant)
        let z = days + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let day = doy - (153 * mp + 2) / 5 + 1
        let month = mp < 10 ? mp + 3 : mp - 9
        let year = yoe + era * 400 + (month <= 2 ? 1 : 0)
        return LocalDate(year: year, month: month, day: day) ?? .minimum
    }
}

#Preview("우리 색상 커플") {
    ColorSettingsScreen(state: ColorSettingsState(isCouple: true, original: .defaults, selection: .defaults, today: LocalDate(year: 2026, month: 10, day: 12)!)) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("우리 색상 같은 색") {
    ColorSettingsScreen(state: ColorSettingsState(isCouple: true, original: .defaults, selection: .init(me: "pick-blue", partner: "pick-blue", together: "pick-purple"), today: LocalDate(year: 2026, month: 10, day: 12)!)) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("우리 색상 개인") {
    ColorSettingsScreen(state: ColorSettingsState(isCouple: false, original: .defaults, selection: .defaults, today: LocalDate(year: 2026, month: 10, day: 12)!)) { _ in }.onAppear { DuriseoFonts.register() }
}
