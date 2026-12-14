import CoreDesignSystem
import Domain
import Foundation
import Observation

/// SCR-ANNIV-01 기념일 목록 상태 (FR-ANNIV-01·02·04)
public struct AnniversaryListState: Equatable, Sendable {
    public var me: Me?
    public var today: LocalDate
    public var upcoming = UpcomingAnniversaries(items: [], hasMore: false)
    public var past = PastAnniversaries(items: [], totalCount: 0, hasMore: false)
    /// 저장된 목록이 있거나 첫 불러오기가 끝났다 (그 전에는 빈 화면을 보이지 않는다)
    public var loaded = false
    /// "지난 기념일"은 처음에 접혀 있다 (D-71)
    public var isPastOpen = false
    public var isStartDatePickerOpen = false
    public var isLoading = false
    public var snackbar: SnackbarMessage?

    public init(today: LocalDate) {
        self.today = today
    }

    var myId: String { me?.id ?? "" }
    public var isCouple: Bool { me?.space.type == .couple }
    var startDate: LocalDate? { isCouple ? me?.space.startDate : nil }

    /// 함께한 날 카드: 커플이고 처음 만난 날이 있을 때 (FR-ANNIV-04 AC2)
    public var showsTogether: Bool { startDate != nil }
    /// 처음 만난 날 안내 카드: 커플이고 처음 만난 날이 없을 때 (FR-ANNIV-04 AC4)
    public var showsNoStartDate: Bool { isCouple && me?.space.startDate == nil }

    /// 함께한 지 D+N (최소 1, FR-ANNIV-01 AC1·AC3)
    public var daysTogether: Int? {
        startDate.map { StartDateRules.daysTogether(since: $0, today: today) }
    }

    /// 다가오는 기념일이 없을 때의 빈 화면 (개인 공간, 처음 만난 날이 없는 커플)
    public var isEmpty: Bool { loaded && upcoming.items.isEmpty }

    /// 지난 기념일 행: 0이면 숨긴다 (D-71)
    public var showsPast: Bool { past.totalCount > 0 }

    /// 직접 기념일의 대상 (나·상대). 자동은 nil
    public func target(of occurrence: AnniversaryOccurrence) -> EventTarget? {
        guard let author = occurrence.authorId else { return nil }
        return author == myId ? .me : .partner
    }

    public func canEdit(_ occurrence: AnniversaryOccurrence) -> Bool {
        AnniversaryRules.canEdit(occurrence, myId: myId)
    }

    public func isMine(_ past: PastAnniversary) -> Bool {
        past.authorId == myId
    }
}

public enum AnniversaryListIntent: Sendable {
    case appeared
    /// 앱으로 돌아왔다 (Q-27)
    case becameActive
    case tapBack
    /// 앱바 추가 버튼·빈 화면 [기념일 추가]: SCR-ANNIV-02
    case tapAdd
    /// 다가오는 기념일 항목: 내가 만든 직접 기념일만 SCR-ANNIV-02. 자동·상대 것은 반응 없음 (FR-ANNIV-02 AC3, FR-ANNIV-03 AC2)
    case tapItem(AnniversaryOccurrence)
    /// 지난 기념일 항목: 내가 만든 것만 (D-71)
    case tapPastItem(PastAnniversary)
    case togglePast
    /// 다가오는 목록 끝까지 내렸다: 다음 페이지
    case reachedUpcomingEnd
    case reachedPastEnd
    case tapStartDate
    case startDateSaved(LocalDate)
    case dismissStartDate
    case snackbarDismissed
    /// 위 작성·수정 화면이 닫히며 남긴 문구 (D-121)
    case showMessage(String)
}

public enum AnniversaryListEffect: Equatable, Sendable {
    case close
    /// SCR-ANNIV-02 새로 만들기
    case openNew
    /// SCR-ANNIV-02 고치기 (내가 만든 직접 기념일만)
    case openEdit(AnniversaryEditTarget)
}

@MainActor @Observable
public final class AnniversaryListStore {
    public private(set) var state: AnniversaryListState
    public let effects: AsyncStream<AnniversaryListEffect>

    private let meRepository: any MeRepository
    private let anniversaries: any AnniversaryRepository
    private let couple: any CoupleRepository
    private let clock: any AppClock
    private let timeZone: TimeZone
    private let effectContinuation: AsyncStream<AnniversaryListEffect>.Continuation
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var observers: [Task<Void, Never>] = []
    @ObservationIgnored private var observing = false
    @ObservationIgnored private var loadingUpcoming = false
    @ObservationIgnored private var loadingPast = false
    /// 처음 만난 날이 바뀌면 자동 기념일이 바뀌어 다시 불러온다 (FR-ANNIV-02 AC3)
    @ObservationIgnored private var lastStartDate: LocalDate??

    public init(me: any MeRepository, anniversaries: any AnniversaryRepository, couple: any CoupleRepository, clock: any AppClock, timeZone: TimeZone = .current) {
        meRepository = me
        self.anniversaries = anniversaries
        self.couple = couple
        self.clock = clock
        self.timeZone = timeZone
        state = AnniversaryListState(today: LocalDate.on(clock.now, in: timeZone))
        (effects, effectContinuation) = AsyncStream.makeStream()
    }

    deinit {
        tasks.forEach { $0.cancel() }
        observers.forEach { $0.cancel() }
        effectContinuation.finish()
    }

    public func send(_ intent: AnniversaryListIntent) {
        switch intent {
        case .appeared:
            state.today = LocalDate.on(clock.now, in: timeZone)
            startObserving()
            refreshAll()
        case .becameActive:
            state.today = LocalDate.on(clock.now, in: timeZone)
            refreshAll()
        case .tapBack:
            effectContinuation.yield(.close)
        case .tapAdd:
            effectContinuation.yield(.openNew)
        case .tapItem(let item):
            guard state.canEdit(item), let id = item.anniversaryId else { return }
            effectContinuation.yield(.openEdit(AnniversaryEditTarget(id: id, name: item.name, date: item.date, repeatsYearly: item.repeatsYearly)))
        case .tapPastItem(let item):
            // 지난 기념일은 1회성이다 (API.md 3.3 `GET /anniversaries/past`)
            guard state.isMine(item) else { return }
            effectContinuation.yield(.openEdit(AnniversaryEditTarget(id: item.anniversaryId, name: item.name, date: item.date, repeatsYearly: false)))
        case .showMessage(let text):
            state.snackbar = SnackbarMessage(text)
        case .togglePast:
            state.isPastOpen.toggle()
        case .reachedUpcomingEnd:
            loadMoreUpcoming()
        case .reachedPastEnd:
            loadMorePast()
        case .tapStartDate:
            if state.showsNoStartDate { state.isStartDatePickerOpen = true }
        case .startDateSaved(let date):
            saveStartDate(date)
        case .dismissStartDate:
            if !state.isLoading { state.isStartDatePickerOpen = false }
        case .snackbarDismissed:
            state.snackbar = nil
        }
    }

    /// 당겨서 새로고침 (iOS 기본 모양). 끝날 때까지 기다리고 실패는 조용히 (D-112)
    public func refresh() async {
        let anniversaries = self.anniversaries
        try? await anniversaries.refreshUpcoming()
        try? await anniversaries.refreshPast()
        state.loaded = true
    }

    private func startObserving() {
        guard !observing else { return }
        observing = true
        let meStream = meRepository.observeMe()
        observers.append(Task { [weak self] in
            for await me in meStream {
                guard let self else { return }
                state.me = me
                let startDate = me?.space.type == .couple ? me?.space.startDate : nil
                if let last = lastStartDate, last != startDate { refreshAll() }
                lastStartDate = .some(startDate)
            }
        })
        let upcomingStream = anniversaries.observeUpcoming()
        observers.append(Task { [weak self] in
            for await upcoming in upcomingStream {
                guard let self else { return }
                state.upcoming = upcoming
                if !upcoming.items.isEmpty { state.loaded = true }
            }
        })
        let pastStream = anniversaries.observePast()
        observers.append(Task { [weak self] in
            for await past in pastStream {
                self?.state.past = past
            }
        })
    }

    /// 들어올 때·앱으로 돌아올 때·처음 만난 날이 바뀔 때 첫 페이지부터 다시 받는다. 실패·오프라인은 저장된 목록 그대로 (D-112)
    private func refreshAll() {
        tasks.append(Task { [weak self] in
            await self?.refresh()
        })
    }

    private func loadMoreUpcoming() {
        guard state.upcoming.hasMore, !loadingUpcoming else { return }
        loadingUpcoming = true
        let anniversaries = self.anniversaries
        tasks.append(Task { [weak self] in
            try? await anniversaries.loadMoreUpcoming()
            self?.loadingUpcoming = false
        })
    }

    private func loadMorePast() {
        guard state.past.hasMore, !loadingPast else { return }
        loadingPast = true
        let anniversaries = self.anniversaries
        tasks.append(Task { [weak self] in
            try? await anniversaries.loadMorePast()
            self?.loadingPast = false
        })
    }

    /// 처음 만난 날 시트 [저장] → `PATCH /space` (FR-COUPLE-04 AC2, SCR-SET-01과 같은 시트). 저장되면 `GET /me`가 바뀌어 목록을 다시 받는다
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
        var index = 0
        while index < tasks.count {
            await tasks[index].value
            index += 1
        }
    }
}
