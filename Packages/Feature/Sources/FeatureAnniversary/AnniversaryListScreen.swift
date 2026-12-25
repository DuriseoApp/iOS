import CoreAds
import CoreDesignSystem
import Domain
import SwiftUI

/// SCR-ANNIV-01 기념일 목록 (`Anniversaries.dc.html`). 탭이 없는 화면이라 스낵바는 위에서 40
struct AnniversaryListScreen: View {
    let state: AnniversaryListState
    let send: (AnniversaryListIntent) -> Void
    let refresh: () async -> Void

    @Environment(\.personColors) private var personColors
    /// 광고 자리 (FR-AD-02). 화면에 있는 동안 받은 광고를 바꾸지 않는다
    @State private var ads = NativeAdSlots(placement: .anniversaryList)
    private typealias Board = DuriseoBoard.Anniversary

    init(state: AnniversaryListState, send: @escaping (AnniversaryListIntent) -> Void, refresh: @escaping () async -> Void = {}) {
        self.state = state
        self.send = send
        self.refresh = refresh
    }

    var body: some View {
        VStack(spacing: 0) {
            appBar
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Board.sectionGap) {
                    if state.showsTogether { togetherCard }
                    if state.showsNoStartDate { noStartDateCard }
                    if !state.upcoming.items.isEmpty {
                        // 다가오는 목록 아래, 지난 기념일 위 큰 광고 카드 (FR-AD-02). 다가오는 목록이 없으면 광고도 없다
                        VStack(alignment: .leading, spacing: 0) {
                            upcomingSection
                            NativeAdLargeCard(slots: ads, spacingBefore: Board.sectionGap)
                        }
                    }
                    if state.isEmpty { emptyView }
                    if state.showsPast { pastSection }
                    if !state.upcoming.items.isEmpty {
                        Text(state.isCouple ? "anniversary.foot.couple" : "anniversary.foot.solo", bundle: .module)
                            .duriseoTextStyle(.note)
                            .foregroundStyle(DuriseoColor.ink600)
                    }
                }
                .padding(Board.bodyPadding)
            }
            .refreshable { await refresh() }
        }
        .background(DuriseoColor.surface0.ignoresSafeArea())
        .overlay {
            if state.isStartDatePickerOpen {
                StartDatePickerSheet(selected: nil, today: state.today, onSave: { send(.startDateSaved($0)) }, onDismiss: { send(.dismissStartDate) })
            }
        }
        .duriseoOverlays(dialog: nil, isLoading: state.isLoading, snackbar: state.snackbar?.text, onDialogCancel: {}, onDialogConfirm: {})
        .snackbarAutoDismiss(state.snackbar) { send(.snackbarDismissed) }
    }

    // MARK: 앱바

    private var appBar: some View {
        ZStack {
            Text("anniversary.title", bundle: .module)
                .duriseoTextStyle(.titleMedium)
                .foregroundStyle(DuriseoColor.ink900)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 0) {
                iconButton(.back, label: "anniversary.back") { send(.tapBack) }
                Spacer()
                iconButton(.plus, label: "anniversary.add") { send(.tapAdd) }
            }
        }
        .padding(.horizontal, DuriseoBoard.EventDetail.appBarPadding)
        .frame(height: DuriseoSize.appBar)
    }

    private func iconButton(_ icon: DuriseoIcon, label: LocalizedStringKey, action: @escaping () -> Void) -> some View {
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

    // MARK: 카드

    private var togetherCard: some View {
        HStack(spacing: Board.cardGap) {
            TogetherMarks(me: personColors.me, partner: personColors.partner, together: personColors.together)
                .frame(width: Board.marks.width, height: Board.marks.height)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Board.cardTextGap) {
                Text("anniversary.together.label", bundle: .module)
                    .duriseoTextStyle(.label)
                    .foregroundStyle(DuriseoColor.ink600)
                if let days = state.daysTogether {
                    Text("anniversary.together.day \(String(days))", bundle: .module)
                        .duriseoTextStyle(.togetherDay)
                        .foregroundStyle(DuriseoColor.brand700)
                }
                if let start = state.me?.space.startDate {
                    Text("anniversary.together.startDate \(Self.fullDate(start))", bundle: .module)
                        .duriseoTextStyle(.footnote)
                        .foregroundStyle(DuriseoColor.ink600)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(Board.cardPadding)
        .background(RoundedRectangle(cornerRadius: Board.cardRadius, style: .continuous).fill(DuriseoColor.surface100))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("anniversary.together", bundle: .module))
    }

    private var noStartDateCard: some View {
        VStack(alignment: .leading, spacing: Board.noticeGap) {
            VStack(alignment: .leading, spacing: Board.noticeTextGap) {
                Text("anniversary.noStart.title", bundle: .module)
                    .duriseoTextStyle(.titleMedium)
                    .foregroundStyle(DuriseoColor.ink900)
                    .accessibilityAddTraits(.isHeader)
                Text("anniversary.noStart.description", bundle: .module)
                    .duriseoTextStyle(.statusNote)
                    .foregroundStyle(DuriseoColor.ink600)
            }
            actionButton("anniversary.noStart.action") { send(.tapStartDate) }
        }
        .padding(Board.noticePadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Board.cardRadius, style: .continuous).fill(DuriseoColor.brand50))
    }

    private func actionButton(_ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title, bundle: .module)
                .duriseoTextStyle(DuriseoTextStyle.smallButton.with(weight: 700))
                .foregroundStyle(DuriseoColor.onBrand)
                .padding(.horizontal, Board.actionPadding)
                .frame(height: Board.actionHeight)
                .background(RoundedRectangle(cornerRadius: Board.actionRadius, style: .continuous).fill(DuriseoColor.brand500))
        }
        .buttonStyle(.plain)
    }

    // MARK: 다가오는 기념일

    private var upcomingSection: some View {
        VStack(alignment: .leading, spacing: Board.listGap) {
            HStack {
                Text("anniversary.upcoming.title", bundle: .module)
                    .duriseoTextStyle(DuriseoTextStyle.actionText.with(weight: 700))
                    .foregroundStyle(DuriseoColor.ink900)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("anniversary.upcoming.sort", bundle: .module)
                    .duriseoTextStyle(.footnote)
                    .foregroundStyle(DuriseoColor.ink500)
            }
            VStack(spacing: 0) {
                ForEach(Array(state.upcoming.items.enumerated()), id: \.offset) { index, item in
                    upcomingRow(item)
                        .onAppear {
                            if index == state.upcoming.items.count - 1 { send(.reachedUpcomingEnd) }
                        }
                }
            }
        }
    }

    private func upcomingRow(_ item: AnniversaryOccurrence) -> some View {
        let canEdit = state.canEdit(item)
        let near = AnniversaryRules.isNear(item.daysLeft)
        return Button { send(.tapItem(item)) } label: {
            HStack(spacing: Board.rowSpacing) {
                dateBlock(month: item.date.month, day: item.date.day, past: false)
                VStack(alignment: .leading, spacing: Board.rowTextGap) {
                    Text(item.name)
                        .duriseoTextStyle(DuriseoTextStyle.actionText.with(weight: 700))
                        .foregroundStyle(DuriseoColor.ink900)
                        .lineLimit(1)
                    meta(target: state.target(of: item), repeatsYearly: item.repeatsYearly)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(item.daysLeft == 0 ? String(localized: "anniversary.dday.today", bundle: .module) : String(localized: "anniversary.dday \(String(item.daysLeft))", bundle: .module))
                    .duriseoTextStyle(DuriseoTextStyle.label.with(weight: 700))
                    .foregroundStyle(near ? DuriseoColor.brand700 : DuriseoColor.ink600)
                    .padding(Board.badgePadding)
                    .background(Capsule().fill(near ? DuriseoColor.brand100 : DuriseoColor.surface100))
            }
            .padding(.vertical, Board.rowPadding)
            .overlay(alignment: .bottom) { Rectangle().fill(DuriseoColor.line100).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!canEdit)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(itemLabel(item.name, item.date, editable: canEdit))
    }

    private func dateBlock(month: Int, day: Int, past: Bool) -> some View {
        VStack(spacing: 0) {
            Text("anniversary.date.month \(String(month))", bundle: .module)
                .duriseoTextStyle(.dateBlockMonth)
                .foregroundStyle(past ? DuriseoColor.ink500 : DuriseoColor.ink600)
            Text(String(day))
                .duriseoTextStyle(.dateBlockDay)
                .foregroundStyle(past ? DuriseoColor.ink600 : DuriseoColor.ink900)
        }
        .frame(width: Board.dateBlock.width, height: Board.dateBlock.height)
        .background(RoundedRectangle(cornerRadius: Board.dateBlockRadius, style: .continuous).fill(DuriseoColor.surface50))
    }

    /// 보조 줄 (D-157): 직접 기념일은 색 점 + "내가·상대가 만든 기념일"(+ " · 매년"), 자동은 "자동 기념일"
    private func meta(target: EventTarget?, repeatsYearly: Bool) -> some View {
        HStack(spacing: Board.metaGap) {
            if let target {
                DuriseoColorDot(target == .me ? personColors.me : personColors.partner, size: Board.metaDot)
            }
            Text(Self.metaText(target: target, repeatsYearly: repeatsYearly))
                .duriseoTextStyle(.caption.with(weight: 400))
                .foregroundStyle(DuriseoColor.ink500)
                .lineLimit(1)
        }
    }

    static func metaText(target: EventTarget?, repeatsYearly: Bool) -> String {
        let base: String = switch target {
        case nil: String(localized: "anniversary.meta.auto", bundle: .module)
        case .me: String(localized: "anniversary.meta.mine", bundle: .module)
        default: String(localized: "anniversary.meta.partner", bundle: .module)
        }
        return repeatsYearly ? String(localized: "anniversary.meta.yearly \(base)", bundle: .module) : base
    }

    private func itemLabel(_ name: String, _ date: LocalDate, editable: Bool) -> Text {
        let base = String(localized: "anniversary.item \(name) \(String(date.month)) \(String(date.day))", bundle: .module)
        return Text(editable ? String(localized: "anniversary.item.edit \(base)", bundle: .module) : base)
    }

    // MARK: 빈 화면

    private var emptyView: some View {
        VStack(spacing: Board.emptyGap) {
            DuriseoIcon.calendar.image
                .resizable()
                .frame(width: Board.emptyIcon, height: Board.emptyIcon)
                .foregroundStyle(DuriseoColor.ink400)
                .frame(width: Board.emptyCircle, height: Board.emptyCircle)
                .background(Circle().fill(DuriseoColor.surface100))
                .accessibilityHidden(true)
            Text("anniversary.empty", bundle: .module)
                .duriseoTextStyle(.formRow)
                .foregroundStyle(DuriseoColor.ink600)
            actionButton("anniversary.add") { send(.tapAdd) }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, Board.emptyTop)
        .padding(.bottom, Board.emptyBottom)
    }

    // MARK: 지난 기념일

    private var pastSection: some View {
        VStack(spacing: 0) {
            Button { send(.togglePast) } label: {
                HStack {
                    HStack(spacing: DuriseoSpacing.space1) {
                        Text("anniversary.past.title", bundle: .module)
                            .duriseoTextStyle(DuriseoTextStyle.actionText.with(weight: 700))
                            .foregroundStyle(DuriseoColor.ink900)
                        Text("anniversary.past.count \(String(state.past.totalCount))", bundle: .module)
                            .duriseoTextStyle(.actionText)
                            .foregroundStyle(DuriseoColor.ink500)
                    }
                    Spacer()
                    DuriseoIcon.chevronRight.image
                        .resizable()
                        .frame(width: Board.pastChevron, height: Board.pastChevron)
                        .rotationEffect(.degrees(state.isPastOpen ? -90 : 90))
                        .foregroundStyle(DuriseoColor.ink600)
                }
                .frame(height: Board.pastRowHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("anniversary.past.description \(String(state.past.totalCount))", bundle: .module))
            if state.isPastOpen {
                ForEach(Array(state.past.items.enumerated()), id: \.offset) { index, item in
                    pastRow(item)
                        .onAppear {
                            if index == state.past.items.count - 1 { send(.reachedPastEnd) }
                        }
                }
            }
        }
    }

    private func pastRow(_ item: PastAnniversary) -> some View {
        let mine = state.isMine(item)
        return Button { send(.tapPastItem(item)) } label: {
            HStack(spacing: Board.rowSpacing) {
                dateBlock(month: item.date.month, day: item.date.day, past: true)
                VStack(alignment: .leading, spacing: Board.rowTextGap) {
                    Text(item.name)
                        .duriseoTextStyle(.actionText)
                        .foregroundStyle(DuriseoColor.ink700)
                        .lineLimit(1)
                    meta(target: mine ? .me : .partner, repeatsYearly: false)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if mine {
                    DuriseoIcon.chevronRight.image
                        .resizable()
                        .frame(width: Board.itemChevron, height: Board.itemChevron)
                        .foregroundStyle(DuriseoColor.ink400)
                }
            }
            .padding(.vertical, Board.rowPadding)
            .overlay(alignment: .bottom) { Rectangle().fill(DuriseoColor.line100).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!mine)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(itemLabel(item.name, item.date, editable: mine))
    }

    /// "2026년 4월 7일 (화)"
    static func fullDate(_ date: LocalDate) -> String {
        let weekday = Bundle.module.localizedString(forKey: "weekday.\(date.weekday)", value: nil, table: nil)
        return String(localized: "anniversary.date.full \(String(date.year)) \(String(date.month)) \(String(date.day)) \(weekday)", bundle: .module)
    }
}

/// 함께한 날 카드의 겹친 원 (`Anniversaries.dc.html` 31행): 나·상대 원과 겹친 부분은 함께 색
struct TogetherMarks: View {
    let me: TokenColor
    let partner: TokenColor
    let together: TokenColor

    var body: some View {
        Canvas { context, size in
            // 보드 viewBox 22 32 64 44
            let scale = size.width / 64
            let radius = 20 * scale
            let left = CGRect(x: (44 - 22) * scale - radius, y: (54 - 32) * scale - radius, width: radius * 2, height: radius * 2)
            let right = CGRect(x: (64 - 22) * scale - radius, y: (54 - 32) * scale - radius, width: radius * 2, height: radius * 2)
            context.fill(Path(ellipseIn: left), with: .color(me.color))
            context.fill(Path(ellipseIn: right), with: .color(partner.color))
            var lens = context
            lens.clip(to: Path(ellipseIn: left))
            lens.fill(Path(ellipseIn: right), with: .color(together.color))
        }
    }
}

// MARK: - Preview

enum AnniversarySample {
    static let today = LocalDate(year: 2026, month: 10, day: 12)!

    static func me(couple: Bool = true, startDate: LocalDate? = LocalDate(year: 2026, month: 4, day: 7)) -> Me {
        Me(
            id: "me", accountType: .member, nickname: "주코", timeZone: "Asia/Seoul", providers: [.google], hasProfileImage: false, profileImageVersion: nil,
            createdAt: Date(timeIntervalSince1970: 0),
            space: MeSpace(
                id: couple ? "c1" : "p1", type: couple ? .couple : .personal, myColor: "pick-orange",
                partner: couple ? MePartner(id: "partner", nickname: "민지", color: "pick-blue", hasProfileImage: false, profileImageVersion: nil) : nil,
                togetherColor: couple ? "pick-purple" : nil, startDate: couple ? startDate : nil, linkedAt: nil, importPending: false, importCounts: nil
            )
        )
    }

    private static func item(_ name: String, _ m: Int, _ d: Int, _ y: Int = 2026, days: Int, by author: String? = nil, yearly: Bool = false) -> AnniversaryOccurrence {
        AnniversaryOccurrence(anniversaryId: author == nil ? nil : name, kind: author == nil ? .auto : .custom, name: name, date: LocalDate(year: y, month: m, day: d)!, daysLeft: days, repeatsYearly: yearly, authorId: author)
    }

    static let couple: [AnniversaryOccurrence] = [
        item("200일", 10, 23, days: 11),
        item("[상대 이름] 생일", 11, 20, days: 39, by: "me", yearly: true),
        item("처음 여행 간 날", 12, 5, days: 54, by: "partner", yearly: true),
        item("300일", 1, 31, 2027, days: 111),
        item("1주년", 4, 7, 2027, days: 177),
    ]

    static let solo: [AnniversaryOccurrence] = [
        item("엄마 생신", 11, 12, days: 31, by: "me", yearly: true),
        item("첫 출근한 날", 3, 2, 2027, days: 141, by: "me", yearly: true),
    ]

    static let past: [PastAnniversary] = [
        PastAnniversary(anniversaryId: "p1", name: "제주 여행 출발", date: LocalDate(year: 2026, month: 8, day: 1)!, authorId: "partner"),
        PastAnniversary(anniversaryId: "p2", name: "처음 같이 본 영화", date: LocalDate(year: 2026, month: 6, day: 14)!, authorId: "me"),
    ]

    static func state(me: Me = me(), items: [AnniversaryOccurrence] = couple, past: [PastAnniversary] = past, pastOpen: Bool = false) -> AnniversaryListState {
        var state = AnniversaryListState(today: today)
        state.me = me
        state.upcoming = UpcomingAnniversaries(items: items, hasMore: false)
        state.past = PastAnniversaries(items: past, totalCount: past.count, hasMore: false)
        state.loaded = true
        state.isPastOpen = pastOpen
        return state
    }
}

private struct AnniversaryPreview: View {
    let state: AnniversaryListState
    var body: some View {
        AnniversaryListScreen(state: state) { _ in }
            .environment(\.personColors, PersonColors(myKey: "pick-orange", partnerKey: "pick-blue", togetherKey: "pick-purple"))
            .onAppear { DuriseoFonts.register() }
    }
}

#Preview("기념일 커플") { AnniversaryPreview(state: AnniversarySample.state()) }
#Preview("기념일 개인 공간") { AnniversaryPreview(state: AnniversarySample.state(me: AnniversarySample.me(couple: false), items: AnniversarySample.solo, past: [AnniversarySample.past[1]])) }
#Preview("기념일 개인 빈 화면") { AnniversaryPreview(state: AnniversarySample.state(me: AnniversarySample.me(couple: false), items: [], past: [])) }
#Preview("기념일 지난 펼침") { AnniversaryPreview(state: AnniversarySample.state(pastOpen: true)) }
#Preview("기념일 처음 만난 날 없음") { AnniversaryPreview(state: AnniversarySample.state(me: AnniversarySample.me(startDate: nil), items: AnniversarySample.couple.filter { !$0.isAuto })) }
