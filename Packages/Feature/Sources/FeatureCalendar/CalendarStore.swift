import CoreDesignSystem
import Domain
import Foundation
import Observation

/// SCR-CAL-01 캘린더 홈 상태 (FR-CAL-01, 단위 4-1)
public struct CalendarState: Equatable, Sendable {
    public var me: Me?
    /// 기기 시간대의 오늘 (FR-CAL-01 AC1, NFR-TIME-01)
    public var today: LocalDate
    public var month: CalendarMonth
    public var selected: LocalDate
    /// 달력 크게 보기 (D-163)
    public var isExpanded = false
    /// 기기에 저장된 그 달 근처의 일정 (앞뒤 하루 여유)
    public var events: [Event] = []
    /// 기기에 저장된 그 달 근처의 기념일 (서버 순서 그대로, 같은 날 순서 Q-15)
    public var anniversaries: [AnniversaryOccurrence] = []
    /// 안 읽은 알림 개수. 0보다 크면 알림 버튼에 점 (FR-CAL-01 AC4, FR-NOTI-05 AC7)
    public var unreadNotifications = 0
    public var timeZone: TimeZone
    public var isMonthPickerOpen = false
    public var isStartDatePickerOpen = false
    /// 처음 만난 날 저장 중 (요청 중 덮개)
    public var isLoading = false
    public var snackbar: SnackbarMessage?
    /// 튜토리얼 단계 1~5. nil이면 없음 (FR-CAL-06)
    public var tutorialStep: Int?

    public init(today: LocalDate, timeZone: TimeZone) {
        self.today = today
        self.timeZone = timeZone
        month = CalendarMonth.containing(today).clamped()
        selected = today
    }

    public var isCouple: Bool { me?.space.type == .couple }

    /// 함께한 지 D+N (최소 1, D-116). 커플이 아니거나 처음 만난 날이 없으면 nil
    public var daysTogether: Int? {
        guard isCouple, let start = me?.space.startDate else { return nil }
        return StartDateRules.daysTogether(since: start, today: today)
    }

    /// 커플인데 처음 만난 날이 없다: 앱바에 "처음 만난 날 입력하기 ›" (FR-COUPLE-04 AC2)
    public var showsStartDatePrompt: Bool { isCouple && me?.space.startDate == nil }

    public var canGoPrevious: Bool { month.previous != nil }
    public var canGoNext: Bool { month.next != nil }

    /// 보이는 달의 날짜별 일정 (기기 시간대, 정렬은 D-119). 이웃 달 칸에는 표시가 없다
    public var eventsByDay: [LocalDate: [Event]] {
        EventRules.eventsByDay(events, in: month.firstDay...month.lastDay, timeZone: timeZone)
    }

    /// 보이는 달의 날짜별 기념일 (서버 순서 그대로)
    public var anniversariesByDay: [LocalDate: [AnniversaryOccurrence]] {
        Dictionary(grouping: anniversaries.filter { CalendarMonth.containing($0.date) == month }, by: \.date)
    }

    public var selectedAnniversaries: [AnniversaryOccurrence] {
        anniversariesByDay[selected] ?? []
    }

    /// 기념일 카드의 그날 D+N (자동 기념일, 처음 만난 날이 있을 때. FR-ANNIV-02 AC6, D-117)
    public func dayNumber(of anniversary: AnniversaryOccurrence) -> Int? {
        guard anniversary.isAuto, let start = me?.space.startDate else { return nil }
        return AnniversaryRules.dayNumber(of: anniversary.date, startDate: start)
    }

    /// 직접 기념일의 대상 (나·상대). 자동은 nil
    public func target(of anniversary: AnniversaryOccurrence) -> EventTarget? {
        guard let author = anniversary.authorId else { return nil }
        return author == me?.id ? .me : .partner
    }

    public var selectedEvents: [Event] {
        eventsByDay[selected] ?? []
    }

    /// 일정의 대상 (보는 사람 기준)
    public func target(of event: Event) -> EventTarget {
        EventRules.target(of: event, myId: me?.id ?? "")
    }

    /// 날짜 칸의 사람 색 점: 서로 다른 색 최대 3개 (D-118). 기념일 고리는 단위 5에서 더한다
    /// 기념일이 있는 날은 고리 하나 + 점 2개, 없으면 점 3개 (한 날 표시 최대 3, D-65)
    public func dotTargets(for events: [Event], hasAnniversary: Bool = false) -> [EventTarget] {
        let space = me?.space
        return EventRules.dotTargets(events, myId: me?.id ?? "", limit: hasAnniversary ? 2 : 3) { target -> String in
            switch target {
            case .me: space?.myColor ?? "me"
            case .partner: space?.partner?.color ?? "partner"
            case .together: space?.togetherColor ?? "together"
            }
        }
    }
}

public enum CalendarIntent: Sendable {
    /// 화면에 들어왔다 (탭 선택, 전체 메뉴를 닫음 포함): 오늘을 다시 정하고 보이는 달을 다시 불러온다 (FR-CAL-01 AC7)
    case appeared
    /// 앱으로 돌아왔다: 보이는 달을 다시 불러온다 (Q-27 기본값)
    case becameActive
    /// 날짜 칸 누르기: 바로 고르고, 같은 칸을 빨리 한 번 더 누르면 그 날로 "새로 추가" (D-173)
    case selectDay(LocalDate)
    /// 날짜 칸의 접근성 동작 "새로 추가" (D-173)
    case addOnDay(LocalDate)
    case previousMonth
    case nextMonth
    /// 월 제목: "연도와 월" 시트 (D-167)
    case tapMonthTitle
    case monthPicked(CalendarMonth)
    case dismissMonthPicker
    case setExpanded(Bool)
    case tapStartDatePrompt
    case startDateSaved(LocalDate)
    case dismissStartDate
    case tapMenu
    /// 캘린더가 가려졌다 (다른 탭, 전체 메뉴, 일정 화면, 연결 완료 시트)
    case disappeared
    /// 튜토리얼: 아무 곳이나 누르면 다음, 5단계에서 닫힘 (FR-CAL-06 AC3)
    case tutorialNext
    /// 튜토리얼 [건너뛰기] (FR-CAL-06 AC3)
    case tutorialSkip
    /// 전체 메뉴 "튜토리얼 다시 보기": 본 기록과 상관없이 1단계부터 (FR-SET-02 AC5, D-169. 메뉴 행은 단위 8)
    case showTutorial
    /// 알림 버튼: SCR-NOTI-01은 단위 7 (사용자 결정 4: 지금은 동작 없음)
    case tapNotifications
    /// "함께한 지 D+N ›"·"기념일 ›"·기념일 카드: SCR-ANNIV-01
    case tapAnniversaries
    /// FAB·"이 날에 추가하기": 선택한 날로 SCR-CAL-03 (FR-CAL-02 AC9)
    case tapAdd
    /// 일정 카드: SCR-CAL-02
    case tapEvent(String)
    /// 위 화면(일정 상세·작성)이 닫히며 남긴 안내
    case showMessage(String)
    case snackbarDismissed
}

public enum CalendarEffect: Equatable, Sendable {
    case openMenu
    /// SCR-ANNIV-01 (앱바 D-day·"기념일" 링크, 기념일 카드)
    case openAnniversaries
    case openEvent(String)
    case newEvent(LocalDate)
    /// SCR-NOTI-01 (앱바 알림 버튼)
    case openNotifications
}

@MainActor @Observable
public final class CalendarStore {
    public private(set) var state: CalendarState
    public let effects: AsyncStream<CalendarEffect>

    private let meRepository: any MeRepository
    private let events: any EventRepository
    private let anniversaryRepository: any AnniversaryRepository
    private let notifications: any NotificationRepository
    private let couple: any CoupleRepository
    private let tutorial: any TutorialRepository
    private let clock: any AppClock
    private let timeZone: @Sendable () -> TimeZone
    private let effectContinuation: AsyncStream<CalendarEffect>.Continuation
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var meTask: Task<Void, Never>?
    @ObservationIgnored private var monthTask: Task<Void, Never>?
    @ObservationIgnored private var unreadTask: Task<Void, Never>?
    @ObservationIgnored private var anniversaryTask: Task<Void, Never>?
    /// 처음 만난 날이 바뀌면 자동 기념일이 바뀌어 다시 불러온다 (FR-ANNIV-02 AC3)
    @ObservationIgnored private var lastStartDate: LocalDate??
    /// 마지막으로 누른 날짜 칸과 시각 (두 번 누르기, D-173)
    @ObservationIgnored private var lastTap: (day: LocalDate, at: Date)?
    @ObservationIgnored private var isVisible = false
    @ObservationIgnored private var tutorialReplayRequested = false

    public init(me: any MeRepository, events: any EventRepository, anniversaries: any AnniversaryRepository, notifications: any NotificationRepository, couple: any CoupleRepository, tutorial: any TutorialRepository, clock: any AppClock, timeZone: @escaping @Sendable () -> TimeZone = { TimeZone.current }) {
        meRepository = me
        self.events = events
        anniversaryRepository = anniversaries
        self.notifications = notifications
        self.couple = couple
        self.tutorial = tutorial
        self.clock = clock
        self.timeZone = timeZone
        let zone = timeZone()
        state = CalendarState(today: LocalDate.on(clock.now, in: zone), timeZone: zone)
        (effects, effectContinuation) = AsyncStream.makeStream()
    }

    deinit {
        tasks.forEach { $0.cancel() }
        meTask?.cancel()
        monthTask?.cancel()
        anniversaryTask?.cancel()
        unreadTask?.cancel()
        effectContinuation.finish()
    }

    public func send(_ intent: CalendarIntent) {
        switch intent {
        case .appeared:
            updateToday()
            startObservingMe()
            if monthTask == nil { observeMonth() }
            refreshMonth()
            // 캘린더가 보일 때·앱으로 돌아올 때 안 읽은 개수를 다시 받는다 (Q-27, 알림 목록이 닫힐 때도)
            refreshUnreadCount()
            isVisible = true
            evaluateTutorial()
        case .becameActive:
            updateToday()
            refreshMonth()
            refreshUnreadCount()
        case .selectDay(let day):
            guard CalendarMonth.containing(day) == state.month else { return }
            state.selected = day
            let now = clock.now
            if let last = lastTap, last.day == day, now.timeIntervalSince(last.at) <= DuriseoBoard.EventEdit.doubleTapInterval {
                lastTap = nil
                effectContinuation.yield(.newEvent(day))
            } else {
                lastTap = (day, now)
            }
        case .addOnDay(let day):
            guard CalendarMonth.containing(day) == state.month else { return }
            state.selected = day
            effectContinuation.yield(.newEvent(day))
        case .previousMonth:
            if let month = state.month.previous { move(to: month) }
        case .nextMonth:
            if let month = state.month.next { move(to: month) }
        case .tapMonthTitle:
            state.isMonthPickerOpen = true
        case .monthPicked(let month):
            state.isMonthPickerOpen = false
            if month.isInSupportedRange, month != state.month { move(to: month) }
        case .dismissMonthPicker:
            state.isMonthPickerOpen = false
        case .setExpanded(let expanded):
            state.isExpanded = expanded
        case .tapStartDatePrompt:
            state.isStartDatePickerOpen = true
        case .startDateSaved(let date):
            saveStartDate(date)
        case .dismissStartDate:
            if !state.isLoading { state.isStartDatePickerOpen = false }
        case .tapMenu:
            effectContinuation.yield(.openMenu)
        case .disappeared:
            // 단계는 두고 가리기만 한다 (MainView가 보일 때만 그린다)
            isVisible = false
        case .tutorialNext:
            if let step = state.tutorialStep {
                state.tutorialStep = step < Self.tutorialSteps ? step + 1 : nil
            }
        case .tutorialSkip:
            state.tutorialStep = nil
        case .showTutorial:
            tutorialReplayRequested = true
            evaluateTutorial()
        case .tapAdd:
            effectContinuation.yield(.newEvent(state.selected))
        case .tapEvent(let id):
            effectContinuation.yield(.openEvent(id))
        case .showMessage(let text):
            state.snackbar = SnackbarMessage(text)
        case .tapAnniversaries:
            effectContinuation.yield(.openAnniversaries)
        case .tapNotifications:
            effectContinuation.yield(.openNotifications)
        case .snackbarDismissed:
            state.snackbar = nil
        }
    }

    static let tutorialSteps = 5

    /// 캘린더가 보이고 시트가 없을 때: 다시 보기 요청이 있으면, 아니면 이 기기에서 처음이면 1단계부터 (FR-CAL-06 AC1·AC4, D-169).
    /// 처음 띄울 때 본 것으로 저장한다
    private func evaluateTutorial() {
        guard isVisible, state.tutorialStep == nil, !state.isMonthPickerOpen, !state.isStartDatePickerOpen, !state.isLoading else { return }
        if tutorialReplayRequested {
            tutorialReplayRequested = false
            state.tutorialStep = 1
        } else if tutorial.markCalendarTutorialShownIfFirst() {
            state.tutorialStep = 1
        }
    }

    /// 당겨서 새로고침 (Q-16 기본값, iOS 기본 모양). 끝날 때까지 기다린다. 실패는 조용히 (D-112)
    public func refresh() async {
        let month = state.month
        let events = self.events
        let anniversaries = anniversaryRepository
        try? await events.refreshMonth(month)
        try? await anniversaries.refreshMonth(month)
    }

    private func updateToday() {
        let zone = timeZone()
        state.timeZone = zone
        state.today = LocalDate.on(clock.now, in: zone)
    }

    /// 다른 달로: 선택한 날은 새 달의 같은 날짜, 없으면 말일 (D-166, FR-CAL-01 AC6)
    private func move(to month: CalendarMonth) {
        state.month = month
        state.selected = month.day(keeping: state.selected.day)
        state.events = []
        state.anniversaries = []
        observeMonth()
        refreshMonth()
    }

    private func refreshUnreadCount() {
        if unreadTask == nil {
            let stream = notifications.observeUnreadCount()
            unreadTask = Task { [weak self] in
                for await count in stream {
                    self?.state.unreadNotifications = count
                }
            }
        }
        let notifications = self.notifications
        tasks.append(Task {
            await notifications.refreshUnreadCount()
        })
    }

    private func startObservingMe() {
        guard meTask == nil else { return }
        let stream = meRepository.observeMe()
        meTask = Task { [weak self] in
            for await me in stream {
                guard let self else { return }
                state.me = me
                let startDate = me?.space.type == .couple ? me?.space.startDate : nil
                if let last = lastStartDate, last != startDate { refreshAnniversaries() }
                lastStartDate = .some(startDate)
            }
        }
    }

    private func observeMonth() {
        monthTask?.cancel()
        let stream = events.observeMonth(state.month)
        let month = state.month
        monthTask = Task { [weak self] in
            for await events in stream {
                guard let self, state.month == month else { return }
                state.events = events
            }
        }
        anniversaryTask?.cancel()
        let anniversaryStream = anniversaryRepository.observeMonth(month)
        anniversaryTask = Task { [weak self] in
            for await items in anniversaryStream {
                guard let self, state.month == month else { return }
                state.anniversaries = items
            }
        }
    }

    /// 보이는 달을 서버에서 다시 불러온다. 불러오는 중 표시가 없고 실패·오프라인은 안내하지 않는다 (FR-CAL-01 AC7, D-112)
    private func refreshMonth() {
        let month = state.month
        let events = self.events
        tasks.append(Task {
            try? await events.refreshMonth(month)
        })
        refreshAnniversaries()
    }

    /// 보이는 달의 기념일을 다시 불러온다. 실패는 조용히 (D-112)
    private func refreshAnniversaries() {
        let month = state.month
        let anniversaries = anniversaryRepository
        tasks.append(Task {
            try? await anniversaries.refreshMonth(month)
        })
    }

    /// 앱바 "처음 만난 날 입력하기"의 시트는 [저장]에서 바로 서버에 저장한다 (FR-COUPLE-04 AC2, SCR-SET-01과 같은 시트)
    private func saveStartDate(_ date: LocalDate) {
        guard !state.isLoading else { return }
        state.isLoading = true
        let couple = self.couple
        tasks.append(Task { [weak self] in
            var failure: DataError?
            do throws(DataError) {
                try await couple.updateStartDate(date)
            } catch {
                failure = error
            }
            guard let self else { return }
            state.isLoading = false
            if let failure {
                // NOT_COUPLE은 앱 초기화가 화면을 옮긴다 (D-103)
                if case .api(let api) = failure, api.knownCode == .notCouple { return }
                if let message = failure.snackbarMessage { state.snackbar = SnackbarMessage(message) }
            } else {
                state.isStartDatePickerOpen = false
            }
        })
    }

    func waitForTasks() async {
        for task in tasks { await task.value }
    }
}
