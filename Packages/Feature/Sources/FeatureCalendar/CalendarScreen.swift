import CoreDesignSystem
import Domain
import SwiftUI

/// SCR-CAL-01 캘린더 홈의 탭 안쪽 (앱바, 월 제목, 요일, 달력, 날짜 목록, FAB, 스낵바). 시트와 요청 중 덮개는 하단 탭까지 덮어야 해서 `CalendarOverlays`가 그린다
struct CalendarScreen: View {
    let state: CalendarState
    let send: (CalendarIntent) -> Void
    let refresh: () async -> Void

    @Environment(\.personColors) private var personColors
    /// 펼침 진행도 0(접힘) ~ 1(펼침). 끄는 동안 손가락을 따라가고 손을 떼면 가까운 쪽으로 맞춘다 (D-163)
    @State private var fold: CGFloat
    @State private var dragStart: CGFloat?
    @State private var swipeAxis: Axis?

    init(state: CalendarState, send: @escaping (CalendarIntent) -> Void, refresh: @escaping () async -> Void = {}) {
        self.state = state
        self.send = send
        self.refresh = refresh
        _fold = State(initialValue: state.isExpanded ? 1 : 0)
    }

    private typealias Board = DuriseoBoard.CalendarHome

    var body: some View {
        VStack(spacing: 0) {
            appBar
            monthRow
            VStack(spacing: 0) {
                weekdayRow
                grid
            }
            .coachMarkTarget(CalendarTutorialTarget.calendar)
            daySection
        }
        .background(DuriseoColor.surface0.ignoresSafeArea(edges: .top))
        .overlay(alignment: .bottomTrailing) { fab }
        .overlay(alignment: .bottom) {
            if let snackbar = state.snackbar {
                DuriseoSnackbar(message: snackbar.text)
                    .padding(.bottom, Board.snackbarBottom)
                    .transition(.opacity)
                    .id(snackbar.id)
            }
        }
        .snackbarAutoDismiss(state.snackbar) { send(.snackbarDismissed) }
        .onChange(of: state.isExpanded) { _, expanded in
            guard dragStart == nil else { return }
            withAnimation(.spring) { fold = expanded ? 1 : 0 }
        }
    }

    // MARK: 앱바

    private var appBar: some View {
        HStack(spacing: 0) {
            if let me = state.me {
                if state.isCouple {
                    coupleTitle(me)
                } else {
                    soloTitle(me)
                }
            }
            Spacer(minLength: DuriseoSpacing.space2)
            iconButton(.bell, label: state.unreadNotifications > 0 ? "calendar.notifications.unread" : "calendar.notifications") { send(.tapNotifications) }
                .overlay(alignment: .topTrailing) {
                    // 안 읽음 점 (design-system "안 읽음 점": 지름 8, 위 11·오른쪽 12, surface-0 테두리 2)
                    if state.unreadNotifications > 0 {
                        Circle()
                            .fill(DuriseoColor.brand500)
                            .frame(width: DuriseoBoard.Notifications.dot, height: DuriseoBoard.Notifications.dot)
                            .overlay(Circle().stroke(DuriseoColor.surface0, lineWidth: DuriseoBoard.Notifications.bellDotBorder))
                            .padding(.top, DuriseoBoard.Notifications.bellDotTop)
                            .padding(.trailing, DuriseoBoard.Notifications.bellDotTrailing)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
            iconButton(.menu, label: "calendar.menu") { send(.tapMenu) }
                .coachMarkTarget(CalendarTutorialTarget.menu)
        }
        .padding(Board.appBarPadding)
        .frame(height: DuriseoSize.appBar)
    }

    private func coupleTitle(_ me: Me) -> some View {
        HStack(spacing: Board.titleGap) {
            HStack(spacing: -Board.avatarOverlap) {
                avatar("calendar.avatar.me", personColors.me, photo: .mine(me))
                avatar("calendar.avatar.partner", personColors.partner, photo: .partner(me))
            }
            if let days = state.daysTogether {
                titleLink(title: "calendar.title.couple", link: String(localized: "calendar.dday \(String(days))", bundle: .module)) {
                    send(.tapAnniversaries)
                }
                .accessibilityLabel(Text("calendar.dday.description \(String(days))", bundle: .module))
            } else if state.showsStartDatePrompt {
                titleLink(title: "calendar.title.couple", link: String(localized: "calendar.startDatePrompt", bundle: .module)) {
                    send(.tapStartDatePrompt)
                }
            }
        }
    }

    private func soloTitle(_ me: Me) -> some View {
        HStack(spacing: Board.titleGap) {
            avatar("calendar.avatar.me", personColors.me, photo: .mine(me))
            titleLink(title: "calendar.title.solo", link: String(localized: "calendar.anniversaryLink", bundle: .module)) {
                send(.tapAnniversaries)
            }
            .accessibilityLabel(Text("calendar.solo.description", bundle: .module))
        }
    }

    /// 사진이 있으면 사진으로 채운다 (FR-AUTH-07 AC3)
    private func avatar(_ letter: String.LocalizationValue, _ color: TokenColor, photo: ProfilePhotoKey?) -> some View {
        DuriseoAvatar(letter: String(localized: letter, bundle: .module), color: color, size: Board.avatar, fontSize: Board.avatarFont, photo: photo)
            .overlay(Circle().strokeBorder(DuriseoColor.surface0, lineWidth: Board.avatarRing).padding(-Board.avatarRing))
    }

    private func titleLink(title: LocalizedStringKey, link: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                Text(title, bundle: .module)
                    .duriseoTextStyle(.calendarTitle)
                    .foregroundStyle(DuriseoColor.ink900)
                HStack(spacing: Board.linkGap) {
                    Text(link)
                        .duriseoTextStyle(.calendarLink)
                    DuriseoIcon.chevronRight.image
                        .resizable()
                        .frame(width: Board.linkChevron, height: Board.linkChevron)
                }
                .foregroundStyle(DuriseoColor.brand700)
                // 튜토리얼 3단계는 링크 줄만 밝힌다 (design-system "튜토리얼" 대상 ③)
                .coachMarkTarget(CalendarTutorialTarget.appBarLink)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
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

    // MARK: 월 제목

    private var monthRow: some View {
        HStack(spacing: Board.monthButtonGap) {
            Button { send(.tapMonthTitle) } label: {
                Text(Self.monthTitle(state.month))
                    .duriseoTextStyle(.titleLarge)
                    .foregroundStyle(DuriseoColor.ink900)
            }
            .buttonStyle(.plain)
            .padding(.trailing, Board.monthTitleTrailing)
            monthButton(.chevronLeft, label: "calendar.previousMonth", enabled: state.canGoPrevious) { send(.previousMonth) }
            monthButton(.chevronRight, label: "calendar.nextMonth", enabled: state.canGoNext) { send(.nextMonth) }
            Spacer(minLength: 0)
        }
        .padding(Board.appBarPadding)
        .frame(height: Board.monthRowHeight)
    }

    private func monthButton(_ icon: DuriseoIcon, label: LocalizedStringKey, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            icon.image
                .resizable()
                .frame(width: Board.monthIcon, height: Board.monthIcon)
                .foregroundStyle(enabled ? DuriseoColor.ink600 : DuriseoColor.ink300)
                .frame(width: Board.monthButton, height: Board.monthButton)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(Text(label, bundle: .module))
    }

    static func monthTitle(_ month: CalendarMonth) -> String {
        String(localized: "calendar.month \(String(month.year)) \(String(month.month))", bundle: .module)
    }

    // MARK: 요일·달력

    private var weekdayRow: some View {
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { index in
                Text(Self.weekday(index))
                    .duriseoTextStyle(.weekday)
                    .foregroundStyle(index == 0 ? DuriseoColor.danger600 : DuriseoColor.ink500)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, Board.gridPadding)
        .frame(height: Board.weekdayRowHeight)
        .accessibilityHidden(true)
    }

    static func weekday(_ index: Int) -> String {
        Bundle.module.localizedString(forKey: "weekday.\(index)", value: nil, table: nil)
    }

    private var grid: some View {
        let days = state.month.gridDays
        let byDay = state.eventsByDay
        let annByDay = state.anniversariesByDay
        let weeks = days.count / 7
        return VStack(spacing: 0) {
            ForEach(0..<weeks, id: \.self) { week in
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { column in
                        let day = days[week * 7 + column]
                        dayCell(day, events: byDay[day] ?? [], anniversaries: annByDay[day] ?? [], column: column)
                    }
                }
            }
        }
        .padding(.horizontal, Board.gridPadding)
        .contentShape(Rectangle())
        .simultaneousGesture(gridDrag(weeks: weeks))
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: Text(state.isExpanded ? "calendar.collapse" : "calendar.expand", bundle: .module)) {
            send(.setExpanded(!state.isExpanded))
        }
    }

    private func dayCell(_ day: LocalDate, events: [Event], anniversaries: [AnniversaryOccurrence], column: Int) -> some View {
        let inMonth = CalendarMonth.containing(day) == state.month
        let circle = Board.circleCollapsed + (Board.circleExpanded - Board.circleCollapsed) * fold
        let dotsOpacity = max(0, 1 - 2 * fold)
        let barsOpacity = max(0, 2 * fold - 1)
        return Button { send(.selectDay(day)) } label: {
            VStack(spacing: Board.cellGapCollapsed + (Board.cellGapExpanded - Board.cellGapCollapsed) * fold) {
                dayNumber(day, inMonth: inMonth, column: column, size: circle)
                ZStack(alignment: .top) {
                    if inMonth {
                        dots(events, hasAnniversary: !anniversaries.isEmpty).opacity(dotsOpacity)
                        bars(events, anniversaries: anniversaries).opacity(barsOpacity)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .top)
                Spacer(minLength: 0)
            }
            .padding(.top, Board.cellTop)
            .frame(maxWidth: .infinity)
            .frame(height: Board.cellCollapsed + (Board.cellExpanded - Board.cellCollapsed) * fold, alignment: .top)
            .overlay(alignment: .top) {
                Rectangle().fill(DuriseoColor.line100).frame(height: 1).opacity(fold)
            }
            .clipped()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!inMonth)
        .accessibilityLabel(dayLabel(day, events: events, anniversaries: anniversaries))
        .accessibilityAddTraits(day == state.selected ? .isSelected : [])
        .accessibilityAction(named: Text("calendar.addAction", bundle: .module)) { send(.addOnDay(day)) }
        .accessibilityHidden(!inMonth)
    }

    private func dayNumber(_ day: LocalDate, inMonth: Bool, column: Int, size: CGFloat) -> some View {
        let isSelected = inMonth && day == state.selected
        let isToday = inMonth && day == state.today
        let color: Color = if !inMonth {
            DuriseoColor.ink300
        } else if isSelected {
            DuriseoColor.onBrand
        } else if column == 0 {
            DuriseoColor.danger600
        } else {
            DuriseoColor.ink900
        }
        let weight = !inMonth ? 400 : (isSelected || isToday ? 700 : 500)
        return Text(String(day.day))
            .duriseoTextStyle(DuriseoTextStyle.dayNumber.with(weight: weight))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(Circle().fill(isSelected ? DuriseoColor.brand500 : Color.clear))
            .overlay {
                if isToday, !isSelected {
                    Circle().strokeBorder(DuriseoColor.ink900, lineWidth: Board.todayRing)
                }
            }
    }

    /// 기념일이 있으면 `brand-500` 고리 하나 + 사람 색 점 2개 (D-65)
    private func dots(_ events: [Event], hasAnniversary: Bool) -> some View {
        HStack(spacing: Board.dotGap) {
            if hasAnniversary {
                Circle()
                    .strokeBorder(DuriseoColor.brand500, lineWidth: Board.ringWidth)
                    .frame(width: Board.ring, height: Board.ring)
            }
            ForEach(state.dotTargets(for: events, hasAnniversary: hasAnniversary), id: \.self) { target in
                DuriseoColorDot(color(of: target), size: Board.dot)
            }
        }
        .frame(height: Board.dotRow)
    }

    /// 펼친 칸 막대: 기념일 먼저, 모두 합쳐 2개 + "+N" (D-157)
    private func bars(_ events: [Event], anniversaries: [AnniversaryOccurrence]) -> some View {
        let total = anniversaries.count + events.count
        let shownAnniversaries = Array(anniversaries.prefix(Board.maxBars))
        let shownEvents = Array(events.prefix(Board.maxBars - shownAnniversaries.count))
        return VStack(alignment: .leading, spacing: Board.barGap) {
            ForEach(Array(shownAnniversaries.enumerated()), id: \.offset) { _, anniversary in
                Text(anniversary.name)
                    .duriseoTextStyle(DuriseoTextStyle.dayBar.with(weight: 700))
                    .foregroundStyle(DuriseoColor.brand700)
                    .lineLimit(1)
                    .padding(.horizontal, Board.barPadding)
                    .frame(maxWidth: .infinity, minHeight: Board.barHeight, maxHeight: Board.barHeight, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: Board.barRadius, style: .continuous).fill(DuriseoColor.brand50))
                    .overlay(RoundedRectangle(cornerRadius: Board.barRadius, style: .continuous).strokeBorder(DuriseoColor.brand500, lineWidth: 1))
            }
            ForEach(shownEvents) { event in
                let token = color(of: state.target(of: event))
                Text(event.title)
                    .duriseoTextStyle(.dayBar)
                    .foregroundStyle(onPersonColor(token))
                    .lineLimit(1)
                    .padding(.horizontal, Board.barPadding)
                    .frame(maxWidth: .infinity, minHeight: Board.barHeight, maxHeight: Board.barHeight, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: Board.barRadius, style: .continuous).fill(token.color))
            }
            if total > Board.maxBars {
                Text("calendar.more \(String(total - Board.maxBars))", bundle: .module)
                    .duriseoTextStyle(.dayBar)
                    .foregroundStyle(DuriseoColor.ink600)
                    .padding(.horizontal, Board.barPadding)
            }
        }
        .padding(.horizontal, Board.barInset)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func dayLabel(_ day: LocalDate, events: [Event], anniversaries: [AnniversaryOccurrence]) -> Text {
        var text = String(localized: "calendar.dayLabel \(String(day.month)) \(String(day.day))", bundle: .module)
        if !anniversaries.isEmpty {
            text += String(localized: "calendar.dayLabel.anniversaries \(anniversaries.map(\.name).joined(separator: ", "))", bundle: .module)
        }
        if !events.isEmpty {
            let summary = events.map { event in
                String(localized: "calendar.eventSummary \(targetLabel(state.target(of: event))) \(event.title)", bundle: .module)
            }
            .joined(separator: ", ")
            text += String(localized: "calendar.dayLabel.events \(String(events.count)) \(summary)", bundle: .module)
        }
        return Text(text)
    }

    // MARK: 끌기

    /// 달력: 위아래는 펼치기·접기(D-163), 옆은 달 바꾸기(D-166). 처음 크게 움직인 방향으로 정한다
    private func gridDrag(weeks: Int) -> some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { value in
                if swipeAxis == nil {
                    swipeAxis = abs(value.translation.width) > abs(value.translation.height) ? .horizontal : .vertical
                }
                if swipeAxis == .vertical { foldChanged(value, weeks: weeks) }
            }
            .onEnded { value in
                defer { swipeAxis = nil }
                if swipeAxis == .vertical {
                    foldEnded(value, weeks: weeks)
                } else if swipeAxis == .horizontal {
                    let dx = value.translation.width
                    let vx = value.velocity.width
                    if dx < -Board.swipeDistance || vx < -Board.flingVelocity {
                        send(.nextMonth)
                    } else if dx > Board.swipeDistance || vx > Board.flingVelocity {
                        send(.previousMonth)
                    }
                }
            }
    }

    /// 손잡이·날짜 제목·펼친 목록: 위아래 펼치기·접기만
    private func foldDrag(weeks: Int) -> some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { foldChanged($0, weeks: weeks) }
            .onEnded { foldEnded($0, weeks: weeks) }
    }

    private func foldChanged(_ value: DragGesture.Value, weeks: Int) {
        let start = dragStart ?? fold
        dragStart = start
        let range = CGFloat(weeks) * (Board.cellExpanded - Board.cellCollapsed)
        fold = min(1, max(0, start + value.translation.height / range))
    }

    private func foldEnded(_ value: DragGesture.Value, weeks: Int) {
        dragStart = nil
        let velocity = value.velocity.height
        let expanded = velocity >= Board.flingVelocity ? true : (velocity <= -Board.flingVelocity ? false : fold >= 0.5)
        withAnimation(.spring) { fold = expanded ? 1 : 0 }
        if expanded != state.isExpanded { send(.setExpanded(expanded)) }
    }

    // MARK: 선택한 날

    private var daySection: some View {
        let weeks = state.month.gridDays.count / 7
        let events = state.selectedEvents
        let anniversaries = state.selectedAnniversaries
        return VStack(spacing: 0) {
            VStack(spacing: 0) {
                Capsule()
                    .fill(DuriseoColor.line300)
                    .frame(width: DuriseoBoard.Sheet.handle.width, height: DuriseoBoard.Sheet.handle.height)
                    .frame(maxWidth: .infinity)
                    .frame(height: Board.handleArea)
                    .contentShape(Rectangle())
                    .accessibilityHidden(true)
                dayHeader(count: events.count + anniversaries.count)
            }
            .gesture(foldDrag(weeks: weeks))
            if state.isExpanded {
                ScrollView {
                    dayContent(events, anniversaries: anniversaries)
                }
                .scrollDisabled(true)
                .gesture(foldDrag(weeks: weeks))
            } else {
                ScrollView {
                    dayContent(events, anniversaries: anniversaries)
                }
                .refreshable { await refresh() }
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .overlay(alignment: .top) {
            Rectangle().fill(DuriseoColor.line100).frame(height: 1)
        }
    }

    private func dayHeader(count: Int) -> some View {
        let day = state.selected
        return HStack(spacing: DuriseoSpacing.space2) {
            Text("calendar.selectedDay \(String(day.month)) \(String(day.day)) \(Self.weekday(day.weekday))", bundle: .module)
                .duriseoTextStyle(.titleMedium)
                .foregroundStyle(DuriseoColor.ink900)
                .accessibilityAddTraits(.isHeader)
            if day == state.today {
                Text("calendar.today", bundle: .module)
                    .duriseoTextStyle(.micro)
                    .foregroundStyle(DuriseoColor.onBrand)
                    .padding(Board.badgePadding)
                    .background(Capsule().fill(DuriseoColor.ink900))
            }
            Spacer(minLength: 0)
            if count > 0 {
                Text("calendar.count \(String(count))", bundle: .module)
                    .duriseoTextStyle(.footnote)
                    .foregroundStyle(DuriseoColor.ink500)
            }
        }
        .padding(Board.dayHeaderPadding)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func dayContent(_ events: [Event], anniversaries: [AnniversaryOccurrence]) -> some View {
        if events.isEmpty, anniversaries.isEmpty {
            VStack(spacing: Board.emptyGap) {
                Text("calendar.empty", bundle: .module)
                    .duriseoTextStyle(.bodySmall)
                    .foregroundStyle(DuriseoColor.ink500)
                Button { send(.tapAdd) } label: {
                    Text("calendar.addOnDay", bundle: .module)
                        .duriseoTextStyle(.addOnDay)
                        .foregroundStyle(DuriseoColor.brand700)
                        .padding(Board.addLinkPadding)
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, Board.emptyPadding)
        } else if state.isExpanded {
            LazyVStack(spacing: Board.rowGap) {
                ForEach(Array(anniversaries.enumerated()), id: \.offset) { anniversaryRow($0.element) }
                ForEach(events) { eventRow($0) }
            }
            .padding(.horizontal, Board.listPadding)
            .padding(.bottom, Board.listBottomExpanded)
        } else {
            LazyVStack(spacing: Board.cardGap) {
                ForEach(Array(anniversaries.enumerated()), id: \.offset) { anniversaryCard($0.element) }
                ForEach(events) { eventCard($0) }
            }
            .padding(.horizontal, Board.listPadding)
            .padding(.bottom, Board.listBottom)
        }
    }

    /// 기념일 카드 (SCR-CAL-01 "기념일 카드", D-157): "기념일" 표시, 이름, 보조 줄, 자동은 그날의 D+N 알약·직접은 사람 태그. 누르면 SCR-ANNIV-01
    private func anniversaryCard(_ anniversary: AnniversaryOccurrence) -> some View {
        Button { send(.tapAnniversaries) } label: {
            HStack(alignment: .top, spacing: Board.cardSpacing) {
                Text("calendar.anniversary", bundle: .module)
                    .duriseoTextStyle(.eventTime)
                    .foregroundStyle(DuriseoColor.brand700)
                    .frame(width: Board.timeWidth, alignment: .leading)
                    .padding(.top, Board.timeTop)
                VStack(alignment: .leading, spacing: Board.cardTextGap) {
                    Text(anniversary.name)
                        .duriseoTextStyle(.eventTitle)
                        .foregroundStyle(DuriseoColor.ink900)
                    Text(anniversaryMeta(anniversary))
                        .duriseoTextStyle(.eventNote)
                        .foregroundStyle(DuriseoColor.ink600)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                anniversaryTag(anniversary)
            }
            .padding(Board.cardPadding)
            .background(RoundedRectangle(cornerRadius: DuriseoRadius.lg, style: .continuous).fill(DuriseoColor.brand50))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    private func anniversaryRow(_ anniversary: AnniversaryOccurrence) -> some View {
        Button { send(.tapAnniversaries) } label: {
            HStack(spacing: Board.rowSpacing) {
                Circle()
                    .strokeBorder(DuriseoColor.brand500, lineWidth: Board.rowRingWidth)
                    .frame(width: Board.rowMark, height: Board.rowMark)
                Text("calendar.anniversary", bundle: .module)
                    .duriseoTextStyle(.personTag)
                    .foregroundStyle(DuriseoColor.brand700)
                    .frame(width: Board.rowTimeWidth, alignment: .leading)
                Text(anniversary.name)
                    .duriseoTextStyle(.eventRowTitle)
                    .foregroundStyle(DuriseoColor.ink900)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(anniversaryTagText(anniversary))
                    .duriseoTextStyle(.personTag)
                    .foregroundStyle(DuriseoColor.ink600)
            }
            .padding(.horizontal, Board.rowPadding)
            .frame(height: Board.rowHeight)
            .background(RoundedRectangle(cornerRadius: Board.rowRadius, style: .continuous).fill(DuriseoColor.brand50))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    /// 보조 줄 (D-157): "자동 기념일" / "내가·상대가 만든 기념일", 매년이면 " · 매년"
    private func anniversaryMeta(_ anniversary: AnniversaryOccurrence) -> String {
        let base: String = switch state.target(of: anniversary) {
        case nil: String(localized: "anniversary.meta.auto", bundle: .module)
        case .me: String(localized: "anniversary.meta.mine", bundle: .module)
        default: String(localized: "anniversary.meta.partner", bundle: .module)
        }
        return anniversary.repeatsYearly ? String(localized: "anniversary.meta.yearly \(base)", bundle: .module) : base
    }

    private func anniversaryTagText(_ anniversary: AnniversaryOccurrence) -> String {
        if let target = state.target(of: anniversary) { return targetLabel(target) }
        if let number = state.dayNumber(of: anniversary) { return String(localized: "anniversary.dayNumber \(String(number))", bundle: .module) }
        return ""
    }

    @ViewBuilder
    private func anniversaryTag(_ anniversary: AnniversaryOccurrence) -> some View {
        if let target = state.target(of: anniversary) {
            personTag(target)
        } else if let number = state.dayNumber(of: anniversary) {
            Text("anniversary.dayNumber \(String(number))", bundle: .module)
                .duriseoTextStyle(.personTag)
                .foregroundStyle(DuriseoColor.ink900)
                .padding(Board.dayNumberTagPadding)
                .background(Capsule().fill(DuriseoColor.surface0))
                .overlay(Capsule().strokeBorder(DuriseoColor.line200, lineWidth: 1))
        }
    }

    private func eventCard(_ event: Event) -> some View {
        let target = state.target(of: event)
        return Button { send(.tapEvent(event.id)) } label: {
            HStack(alignment: .top, spacing: Board.cardSpacing) {
                Text(timeLabel(event))
                    .duriseoTextStyle(.eventTime)
                    .foregroundStyle(DuriseoColor.ink600)
                    .frame(width: Board.timeWidth, alignment: .leading)
                    .padding(.top, Board.timeTop)
                VStack(alignment: .leading, spacing: Board.cardTextGap) {
                    Text(event.title)
                        .duriseoTextStyle(.eventTitle)
                        .foregroundStyle(DuriseoColor.ink900)
                    if let note = event.note, !note.isEmpty {
                        Text(note)
                            .duriseoTextStyle(.eventNote)
                            .foregroundStyle(DuriseoColor.ink600)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                personTag(target)
            }
            .padding(Board.cardPadding)
            .background(RoundedRectangle(cornerRadius: DuriseoRadius.lg, style: .continuous).fill(DuriseoColor.surface50))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    private func personTag(_ target: EventTarget) -> some View {
        HStack(spacing: Board.tagGap) {
            DuriseoColorDot(color(of: target), size: Board.tagDot)
            Text(targetLabel(target))
                .duriseoTextStyle(.personTag)
                .foregroundStyle(DuriseoColor.ink900)
        }
        .padding(Board.tagPadding)
        .background(Capsule().fill(DuriseoColor.surface0))
        .overlay(Capsule().strokeBorder(DuriseoColor.line200, lineWidth: 1))
    }

    private func eventRow(_ event: Event) -> some View {
        let target = state.target(of: event)
        return Button { send(.tapEvent(event.id)) } label: {
            HStack(spacing: Board.rowSpacing) {
                DuriseoColorDot(color(of: target), size: Board.rowMark)
                Text(timeLabel(event))
                    .duriseoTextStyle(.personTag)
                    .foregroundStyle(DuriseoColor.ink600)
                    .frame(width: Board.rowTimeWidth, alignment: .leading)
                Text(event.title)
                    .duriseoTextStyle(.eventRowTitle)
                    .foregroundStyle(DuriseoColor.ink900)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(targetLabel(target))
                    .duriseoTextStyle(.personTag)
                    .foregroundStyle(DuriseoColor.ink600)
            }
            .padding(.horizontal, Board.rowPadding)
            .frame(height: Board.rowHeight)
            .background(RoundedRectangle(cornerRadius: Board.rowRadius, style: .continuous).fill(DuriseoColor.surface50))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    // MARK: FAB

    private var fab: some View {
        Button { send(.tapAdd) } label: {
            DuriseoIcon.plus.image
                .resizable()
                .frame(width: Board.fabIcon, height: Board.fabIcon)
                .foregroundStyle(DuriseoColor.onBrand)
                .frame(width: DuriseoSize.fab, height: DuriseoSize.fab)
                .background(RoundedRectangle(cornerRadius: DuriseoRadius.fab, style: .continuous).fill(DuriseoColor.brand500))
                .duriseoShadow(.fab)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("calendar.fab", bundle: .module))
        .coachMarkTarget(CalendarTutorialTarget.fab)
        .padding(.trailing, Board.fabTrailing)
        .padding(.bottom, state.snackbar == nil ? Board.fabBottom : Board.fabBottomWithSnackbar)
        .animation(.easeOut(duration: 0.2), value: state.snackbar == nil)
    }

    // MARK: 문구·색

    /// 일정 카드 시간 (D-113): 시간 일정은 24시간제 "HH:mm", 종일은 "종일"
    private func timeLabel(_ event: Event) -> String {
        guard let time = EventRules.startTime(of: event, in: state.timeZone) else {
            return String(localized: "calendar.allDay", bundle: .module)
        }
        return Self.clockText(hour: time.hour, minute: time.minute)
    }

    static func clockText(hour: Int, minute: Int) -> String {
        String(format: "%02d:%02d", hour, minute)
    }

    private func targetLabel(_ target: EventTarget) -> String {
        switch target {
        case .me: String(localized: "event.target.me", bundle: .module)
        case .partner: String(localized: "event.target.partner", bundle: .module)
        case .together: String(localized: "event.target.together", bundle: .module)
        }
    }

    private func color(of target: EventTarget) -> TokenColor {
        switch target {
        case .me: personColors.me
        case .partner: personColors.partner
        case .together: personColors.together
        }
    }
}

/// "연도와 월" 시트 (D-167). 휠은 iOS 기본(사용자 결정 3): 위아래 값을 누르면 그 값이 골라진다(D-165). [완료]에서만 그 달로 간다
struct MonthPickerSheet: View {
    let onDone: (CalendarMonth) -> Void
    let onDismiss: () -> Void
    @State private var year: Int
    @State private var month: Int

    init(month: CalendarMonth, onDone: @escaping (CalendarMonth) -> Void, onDismiss: @escaping () -> Void) {
        self.onDone = onDone
        self.onDismiss = onDismiss
        _year = State(initialValue: month.year)
        _month = State(initialValue: month.month)
    }

    var body: some View {
        DuriseoBottomSheet(spacing: DuriseoBoard.Sheet.dateSpacing, onDismiss: onDismiss) {
            Text("calendar.monthPicker.title", bundle: .module)
                .duriseoTextStyle(.sheetTitle)
                .foregroundStyle(DuriseoColor.ink900)
                .padding(.top, DuriseoSpacing.space1)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: DuriseoBoard.CalendarHome.wheelGap) {
                Picker(selection: $year) {
                    ForEach(CalendarMonth.minimum.year...CalendarMonth.maximum.year, id: \.self) { value in
                        Text("calendar.monthPicker.year \(String(value))", bundle: .module).tag(value)
                    }
                } label: {
                    Text("calendar.monthPicker.yearLabel", bundle: .module)
                }
                .pickerStyle(.wheel)
                .frame(maxWidth: .infinity)
                Picker(selection: $month) {
                    ForEach(1...12, id: \.self) { value in
                        Text("calendar.monthPicker.month \(String(value))", bundle: .module).tag(value)
                    }
                } label: {
                    Text("calendar.monthPicker.monthLabel", bundle: .module)
                }
                .pickerStyle(.wheel)
                .frame(maxWidth: .infinity)
            }
            .frame(height: DuriseoBoard.CalendarHome.wheelHeight)
            .clipped()
            Button {
                if let value = CalendarMonth(year: year, month: month) { onDone(value) }
            } label: {
                Text("calendar.monthPicker.done", bundle: .module)
            }
            .buttonStyle(.duriseoPrimary)
        }
    }
}

/// 하단 탭까지 덮는 것들: "연도와 월" 시트, 처음 만난 날 시트, 요청 중 덮개
struct CalendarOverlaysContent: View {
    let state: CalendarState
    let send: (CalendarIntent) -> Void

    var body: some View {
        ZStack {
            if state.isMonthPickerOpen {
                MonthPickerSheet(month: state.month, onDone: { send(.monthPicked($0)) }, onDismiss: { send(.dismissMonthPicker) })
            }
            if state.isStartDatePickerOpen {
                StartDatePickerSheet(selected: nil, today: state.today, onSave: { send(.startDateSaved($0)) }, onDismiss: { send(.dismissStartDate) })
            }
            if state.isLoading {
                DuriseoLoadingOverlay()
            }
        }
        .animation(.easeOut(duration: 0.2), value: state.isMonthPickerOpen)
        .animation(.easeOut(duration: 0.2), value: state.isStartDatePickerOpen)
    }
}

// MARK: - Preview

enum CalendarSample {
    static let today = LocalDate(year: 2026, month: 10, day: 12)!
    static let seoul = TimeZone(identifier: "Asia/Seoul")!

    static func me(couple: Bool = true, startDate: LocalDate? = LocalDate(year: 2024, month: 5, day: 1)) -> Me {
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

    private static func time(_ d: Int, _ h: Int, _ m: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = seoul
        return calendar.date(from: DateComponents(year: 2026, month: 10, day: d, hour: h, minute: m))!
    }

    private static func event(_ id: String, _ title: String, _ timing: EventTiming, author: String = "me", together: Bool = false, note: String? = nil) -> Event {
        Event(id: id, title: title, note: note, timing: timing, isTogether: together, authorId: author, updatedBy: nil, reminder: nil, createdAt: Date(timeIntervalSince1970: 0), updatedAt: Date(timeIntervalSince1970: 0))
    }

    static let events: [Event] = [
        event("1", "치과 검진", .timed(start: time(12, 10, 0), end: time(12, 11, 0))),
        event("2", "저녁 데이트", .timed(start: time(12, 19, 30), end: time(12, 21, 0)), together: true, note: "성수동 파스타집 예약했어요"),
        event("3", "필라테스", .timed(start: time(12, 7, 0), end: time(12, 8, 0)), author: "partner"),
        event("4", "1박 2일 여행", .allDay(start: LocalDate(year: 2026, month: 10, day: 17)!, end: LocalDate(year: 2026, month: 10, day: 18)!), together: true),
        event("5", "회식", .timed(start: time(21, 18, 0), end: time(21, 22, 0)), author: "partner"),
        event("6", "엄마 생신", .allDay(start: LocalDate(year: 2026, month: 10, day: 24)!, end: LocalDate(year: 2026, month: 10, day: 24)!)),
    ]

    /// 미리보기용 기념일: 자동 900일과 상대가 만든 매년 기념일이 같은 날
    static let anniversaries: [AnniversaryOccurrence] = [
        AnniversaryOccurrence(anniversaryId: nil, kind: .auto, name: "900일", date: LocalDate(year: 2026, month: 10, day: 17)!, daysLeft: 5, repeatsYearly: false, authorId: nil),
        AnniversaryOccurrence(anniversaryId: "a1", kind: .custom, name: "처음 여행 간 날", date: LocalDate(year: 2026, month: 10, day: 17)!, daysLeft: 5, repeatsYearly: true, authorId: "partner"),
        AnniversaryOccurrence(anniversaryId: "a2", kind: .custom, name: "엄마 생신", date: LocalDate(year: 2026, month: 10, day: 24)!, daysLeft: 12, repeatsYearly: true, authorId: "me"),
    ]

    static func state(me: Me = me(), expanded: Bool = false, selected: LocalDate = today, monthPicker: Bool = false, startDateSheet: Bool = false, snackbar: Bool = false, tutorial: Int? = nil, anniversaries: [AnniversaryOccurrence] = [], unread: Int = 0) -> CalendarState {
        var state = CalendarState(today: today, timeZone: seoul)
        state.me = me
        state.events = events
        state.anniversaries = anniversaries
        state.unreadNotifications = unread
        state.selected = selected
        state.isExpanded = expanded
        state.isMonthPickerOpen = monthPicker
        state.isStartDatePickerOpen = startDateSheet
        if snackbar { state.snackbar = SnackbarMessage(DataError.offline.message) }
        state.tutorialStep = tutorial
        return state
    }
}

private struct CalendarPreview: View {
    let state: CalendarState

    var body: some View {
        CalendarScreen(state: state) { _ in }
            .overlay { CalendarOverlaysContent(state: state) { _ in } }
            .overlayPreferenceValue(CoachMarkTargetKey.self) { anchors in
                if let step = state.tutorialStep {
                    GeometryReader { proxy in
                        let target = CalendarTutorialTarget.step(step, isSolo: !state.isCouple)
                        DuriseoCoachMark(step: step, total: 5, text: target.text, hole: target.id.flatMap { anchors[$0] }.map { proxy[$0] }, shape: target.shape, onNext: {}, onSkip: {})
                    }
                    .ignoresSafeArea()
                }
            }
            .environment(\.personColors, PersonColors(myKey: "pick-orange", partnerKey: "pick-blue", togetherKey: "pick-purple"))
            .onAppear { DuriseoFonts.register() }
    }
}

#Preview("캘린더 기본") { CalendarPreview(state: CalendarSample.state()) }
#Preview("캘린더 펼친 상태") { CalendarPreview(state: CalendarSample.state(expanded: true)) }
#Preview("캘린더 개인 공간") { CalendarPreview(state: CalendarSample.state(me: CalendarSample.me(couple: false))) }
#Preview("캘린더 처음 만난 날 없음") { CalendarPreview(state: CalendarSample.state(me: CalendarSample.me(startDate: nil))) }
#Preview("캘린더 안 읽은 알림") { CalendarPreview(state: CalendarSample.state(unread: 3)) }
#Preview("캘린더 기념일 있는 날") { CalendarPreview(state: CalendarSample.state(selected: LocalDate(year: 2026, month: 10, day: 17)!, anniversaries: CalendarSample.anniversaries)) }
#Preview("캘린더 기념일 펼친 상태") { CalendarPreview(state: CalendarSample.state(expanded: true, anniversaries: CalendarSample.anniversaries)) }
#Preview("캘린더 빈 날") { CalendarPreview(state: CalendarSample.state(selected: LocalDate(year: 2026, month: 10, day: 14)!)) }
#Preview("캘린더 연도와 월 시트") { CalendarPreview(state: CalendarSample.state(monthPicker: true)) }
#Preview("캘린더 처음 만난 날 시트") { CalendarPreview(state: CalendarSample.state(me: CalendarSample.me(startDate: nil), startDateSheet: true)) }
#Preview("캘린더 스낵바") { CalendarPreview(state: CalendarSample.state(snackbar: true)) }
#Preview("튜토리얼 1 달력") { CalendarPreview(state: CalendarSample.state(tutorial: 1)) }
#Preview("튜토리얼 2 추가 버튼") { CalendarPreview(state: CalendarSample.state(tutorial: 2)) }
#Preview("튜토리얼 3 D-day") { CalendarPreview(state: CalendarSample.state(tutorial: 3)) }
#Preview("튜토리얼 3 개인 공간") { CalendarPreview(state: CalendarSample.state(me: CalendarSample.me(couple: false), tutorial: 3)) }
#Preview("튜토리얼 4 메모 탭(탭은 MainView에)") { CalendarPreview(state: CalendarSample.state(tutorial: 4)) }
#Preview("튜토리얼 5 전체 메뉴") { CalendarPreview(state: CalendarSample.state(tutorial: 5)) }
