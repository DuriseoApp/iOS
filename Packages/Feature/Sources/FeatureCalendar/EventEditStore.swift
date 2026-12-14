import CoreDesignSystem
import Domain
import Foundation
import Observation

/// SCR-CAL-03 일정 작성·수정 상태 (FR-CAL-02, FR-CAL-03, FR-NOTI-04)
public struct EventEditState: Equatable, Sendable {
    public enum Mode: Equatable, Sendable {
        /// 새로 추가: 그 날짜로 (FAB·"이 날에 추가하기"·두 번 누르기)
        case new(LocalDate)
        /// 일정 수정
        case edit(String)
    }

    public enum Field: Equatable, Sendable {
        case start
        case end
    }

    /// 작성 화면 위에 뜨는 시트
    public enum Sheet: Equatable, Sendable {
        case date(Field)
        case time(Field)
        case reminder
    }

    public struct Clock: Equatable, Sendable {
        public var hour: Int
        public var minute: Int

        public init(hour: Int, minute: Int) {
            self.hour = hour
            self.minute = minute
        }
    }

    public let mode: Mode
    public var loaded = false
    public var isCouple = false
    /// 상대가 만든 '함께' 일정을 고치는 중: 대상은 읽기 전용 (FR-CAL-03 AC4, D-77)
    public var targetReadOnly = false
    public var title = ""
    public var note = ""
    public var isAllDay = false
    public var startDate: LocalDate
    public var startTime = Clock(hour: 0, minute: 0)
    public var endDate: LocalDate
    public var endTime = Clock(hour: 0, minute: 0)
    public var together = false
    public var notifyPartner = true
    public var reminder: ReminderOption?
    public var sheet: Sheet?
    /// 요청 중 덮개 (D-115)
    public var isLoading = false
    public var snackbar: SnackbarMessage?
    public var timeZone: TimeZone

    public init(mode: Mode, today: LocalDate, timeZone: TimeZone) {
        self.mode = mode
        startDate = today
        endDate = today
        self.timeZone = timeZone
    }

    public var isEdit: Bool {
        if case .edit = mode { return true }
        return false
    }

    /// 대상 선택과 "색상 변경": 커플 공간이고 읽기 전용이 아닐 때
    public var showsTargetSelector: Bool { isCouple && !targetReadOnly }
    /// "상대에게 알림 보내기": 커플 공간의 새 일정만 (FR-NOTI-04)
    public var showsNotify: Bool { isCouple && !isEdit }

    public var timing: EventTiming {
        if isAllDay { return .allDay(start: startDate, end: endDate) }
        return .timed(
            start: EventRules.date(startDate, hour: startTime.hour, minute: startTime.minute, in: timeZone),
            end: EventRules.date(endDate, hour: endTime.hour, minute: endTime.minute, in: timeZone)
        )
    }

    /// 종료가 시작보다 이르다 (FR-CAL-02 AC3)
    public var endError: Bool { !EventRules.isEndValid(timing) }

    /// 제목이 있고 종료가 맞아야 저장할 수 있다 (FR-CAL-02 AC3·AC7)
    public var canSave: Bool { loaded && EventRules.isTitleValid(title) && !endError }
}

public enum EventEditIntent: Sendable {
    case appeared
    case titleChanged(String)
    case noteChanged(String)
    case allDayChanged(Bool)
    case pickTogether(Bool)
    case notifyChanged(Bool)
    case tapColors
    case tapDate(EventEditState.Field)
    case tapTime(EventEditState.Field)
    case tapReminder
    /// 알림 시트의 칩. 시트는 [완료]가 닫는다
    case pickReminder(ReminderOption?)
    case dateConfirmed(LocalDate)
    case timeConfirmed(hour: Int, minute: Int)
    case dismissSheet
    case tapSave
    case tapClose
    case snackbarDismissed
}

public enum EventEditEffect: Equatable, Sendable {
    /// 이 화면을 닫는다. 문구가 있으면 앞 화면에 안내한다
    case close(message: String?)
    /// 이 화면과 아래 일정 상세를 함께 닫는다 (수정 중 404, FR-CAL-03 AC7)
    case closeAll(message: String?)
    case openColors
}

@MainActor @Observable
public final class EventEditStore {
    public private(set) var state: EventEditState
    public let effects: AsyncStream<EventEditEffect>

    private let meRepository: any MeRepository
    private let events: any EventRepository
    private let clock: any AppClock
    private let effectContinuation: AsyncStream<EventEditEffect>.Continuation
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var started = false
    @ObservationIgnored private var saving = false
    /// 수정 화면의 원래 일정. 바뀐 필드만 보내려고 들고 있다
    @ObservationIgnored private var original: Event?
    @ObservationIgnored private var myId = ""

    public init(mode: EventEditState.Mode, me: any MeRepository, events: any EventRepository, clock: any AppClock, timeZone: TimeZone = .current) {
        meRepository = me
        self.events = events
        self.clock = clock
        state = EventEditState(mode: mode, today: LocalDate.on(clock.now, in: timeZone), timeZone: timeZone)
        (effects, effectContinuation) = AsyncStream.makeStream()
    }

    deinit {
        tasks.forEach { $0.cancel() }
        effectContinuation.finish()
    }

    public func send(_ intent: EventEditIntent) {
        if saving {
            return
        }
        switch intent {
        case .appeared:
            load()
        case .titleChanged(let text):
            state.title = EventRules.limit(text, max: EventRules.titleMax)
        case .noteChanged(let text):
            state.note = EventRules.limit(text, max: EventRules.noteMax)
        case .allDayChanged(let allDay):
            // 시간 값은 그대로 두어 다시 끄면 마지막 시간으로 돌아간다 (D-114). 선택지가 달라 알림은 "없음"으로 (D-107)
            guard allDay != state.isAllDay else { return }
            state.isAllDay = allDay
            state.reminder = nil
        case .pickTogether(let together):
            if state.showsTargetSelector { state.together = together }
        case .notifyChanged(let on):
            state.notifyPartner = on
        case .tapColors:
            if state.showsTargetSelector { effectContinuation.yield(.openColors) }
        case .tapDate(let field):
            state.sheet = .date(field)
        case .tapTime(let field):
            if !state.isAllDay { state.sheet = .time(field) }
        case .tapReminder:
            state.sheet = .reminder
        case .pickReminder(let option):
            if option == nil || option?.isForAllDay == state.isAllDay { state.reminder = option }
        case .dateConfirmed(let date):
            guard case .date(let field) = state.sheet, EventRules.isSelectable(date) else { return }
            if field == .start { state.startDate = date } else { state.endDate = date }
            state.sheet = nil
        case .timeConfirmed(let hour, let minute):
            guard case .time(let field) = state.sheet else { return }
            let time = EventEditState.Clock(hour: hour, minute: minute)
            if field == .start { state.startTime = time } else { state.endTime = time }
            state.sheet = nil
        case .dismissSheet:
            state.sheet = nil
        case .tapSave:
            save()
        case .tapClose:
            effectContinuation.yield(.close(message: nil))
        case .snackbarDismissed:
            state.snackbar = nil
        }
    }

    // MARK: 불러오기

    private func load() {
        guard !started else { return }
        started = true
        let meStream = meRepository.observeMe()
        let mode = state.mode
        let events = self.events
        tasks.append(Task { [weak self] in
            var iterator = meStream.makeAsyncIterator()
            let me = await iterator.next() ?? nil
            var event: Event?
            if case .edit(let id) = mode {
                var eventIterator = events.observeEvent(id: id).makeAsyncIterator()
                event = await eventIterator.next() ?? nil
            }
            self?.apply(me: me, event: event)
        })
    }

    private func apply(me: Me?, event: Event?) {
        guard let me else {
            effectContinuation.yield(.close(message: nil))
            return
        }
        myId = me.id
        state.isCouple = me.space.type == .couple && me.space.partner != nil
        let zone = state.timeZone
        let now = clock.now
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let defaults = EventRules.defaultTimes(currentHour: calendar.component(.hour, from: now))
        let defaultStart = EventEditState.Clock(hour: defaults.start.hour, minute: defaults.start.minute)
        let defaultEnd = EventEditState.Clock(hour: defaults.end.hour, minute: defaults.end.minute)
        switch state.mode {
        case .new(let date):
            // 선택한 날(고를 수 없으면 오늘), 다음 정시부터 1시간 (D-114, FR-CAL-02 AC8)
            let day = EventRules.isSelectable(date) ? date : LocalDate.on(now, in: zone)
            state.startDate = day
            state.endDate = day
            state.startTime = defaultStart
            state.endTime = defaultEnd
            state.loaded = true
        case .edit:
            guard let event, EventRules.canEdit(event, myId: me.id) else {
                // 사라졌거나 수정 권한이 없는 일정 (보통은 상세가 막는다)
                effectContinuation.yield(.close(message: DataError.api(.internalError()).message))
                return
            }
            original = event
            state.targetReadOnly = !EventRules.canChangeTarget(event, myId: me.id)
            state.title = event.title
            state.note = event.note ?? ""
            state.together = event.isTogether
            state.reminder = event.reminder?.option
            switch event.timing {
            case .allDay(let start, let end):
                state.isAllDay = true
                state.startDate = start
                state.endDate = end
                state.startTime = defaultStart
                state.endTime = defaultEnd
            case .timed(let start, let end):
                state.isAllDay = false
                state.startDate = LocalDate.on(start, in: zone)
                state.endDate = LocalDate.on(end, in: zone)
                state.startTime = Self.clockTime(start, calendar: calendar)
                state.endTime = Self.clockTime(end, calendar: calendar)
            }
            state.loaded = true
        }
    }

    private static func clockTime(_ date: Date, calendar: Calendar) -> EventEditState.Clock {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return EventEditState.Clock(hour: parts.hour ?? 0, minute: parts.minute ?? 0)
    }

    // MARK: 저장

    private func save() {
        guard state.canSave else { return }
        saving = true
        state.sheet = nil
        state.isLoading = true
        let snapshot = state
        let events = self.events
        if let original {
            let myId = self.myId
            tasks.append(Task { [weak self] in
                let result = await Self.edit(snapshot, original: original, myId: myId, events: events)
                self?.finish(result)
            })
        } else {
            tasks.append(Task { [weak self] in
                let result = await Self.create(snapshot, events: events)
                self?.finish(result)
            })
        }
    }

    private enum SaveResult {
        /// 일정 저장 성공. 알림 설정이 실패했으면 그 오류
        case saved(reminderError: DataError?)
        case failed(DataError)
    }

    private static func create(_ s: EventEditState, events: any EventRepository) async -> SaveResult {
        let note = s.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : s.note
        let event = NewEvent(
            title: EventRules.normalizeTitle(s.title),
            note: note,
            timing: s.timing,
            isTogether: s.isCouple ? s.together : nil,
            notifyPartner: s.isCouple ? s.notifyPartner : nil
        )
        let created: Event
        do throws(DataError) {
            created = try await events.create(event)
        } catch {
            return .failed(error)
        }
        // 알림은 일정을 만든 뒤 설정한다 (D-108)
        guard let reminder = s.reminder else { return .saved(reminderError: nil) }
        do throws(DataError) {
            try await events.setReminder(id: created.id, reminder)
            return .saved(reminderError: nil)
        } catch {
            return .saved(reminderError: error)
        }
    }

    private static func edit(_ s: EventEditState, original: Event, myId: String, events: any EventRepository) async -> SaveResult {
        let title = EventRules.normalizeTitle(s.title)
        let note: String? = s.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : s.note
        let timing = s.timing
        var patch = EventPatch()
        if title != original.title { patch.title = title }
        if note != original.note { patch.note = note.map { NoteChange.set($0) } ?? .clear }
        if timing != original.timing { patch.timing = timing }
        // 대상은 작성자만 바꾼다. 상대가 고칠 때는 보내지 않는다 (R-13)
        if EventRules.canChangeTarget(original, myId: myId), s.together != original.isTogether { patch.isTogether = s.together }
        if !patch.isEmpty {
            do throws(DataError) {
                _ = try await events.update(id: original.id, patch)
            } catch {
                return .failed(error)
            }
        }
        // 종일을 바꿔 저장하면 서버가 알림을 지운다 (FR-CAL-05 AC4, D-91). 바뀐 알림만 보낸다 (D-120)
        let serverReminder = timing.isAllDay != original.isAllDay ? nil : original.reminder?.option
        guard s.reminder != serverReminder else { return .saved(reminderError: nil) }
        do throws(DataError) {
            try await events.setReminder(id: original.id, s.reminder)
            return .saved(reminderError: nil)
        } catch {
            return .saved(reminderError: error)
        }
    }

    /// 덮개를 걷고 결과를 알린다 (D-115). 실패: 404는 상세까지 닫고, 403 `NOT_AUTHOR`는 상세로 돌아가고(리포지토리가 다시 읽음),
    /// 그 밖은 이 화면에 안내한다 (D-111, D-121). 알림만 실패하면 일정은 저장된 채로 닫고 안내한다 (D-108, D-120)
    private func finish(_ result: SaveResult) {
        state.isLoading = false
        switch result {
        case .saved(let reminderError):
            effectContinuation.yield(.close(message: reminderError?.snackbarMessage))
        case .failed(let error):
            if case .api(let api) = error, api.knownCode == .notFound {
                effectContinuation.yield(.closeAll(message: error.snackbarMessage))
            } else if case .api(let api) = error, api.knownCode == .notAuthor, state.isEdit {
                effectContinuation.yield(.close(message: error.snackbarMessage))
            } else {
                saving = false
                if let message = error.snackbarMessage { state.snackbar = SnackbarMessage(message) }
            }
        }
    }

    func waitForTasks() async {
        var index = 0
        while index < tasks.count {
            await tasks[index].value
            index += 1
        }
    }
}
