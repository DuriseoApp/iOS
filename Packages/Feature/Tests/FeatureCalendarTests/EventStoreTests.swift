import CoreDesignSystem
import Domain
import Foundation
import Testing
@testable import FeatureCalendar

private let seoul = TimeZone(identifier: "Asia/Seoul")!
/// 서울 2026-10-12 15:00
private let now = Date(timeIntervalSince1970: 1_791_784_800)
private func day(_ y: Int, _ m: Int, _ d: Int) -> LocalDate { LocalDate(year: y, month: m, day: d)! }
private func seoulTime(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int) -> Date {
    EventRules.date(day(y, m, d), hour: h, minute: min, in: seoul)
}

private func me(couple: Bool = true) -> Me {
    Me(
        id: "me", accountType: .member, nickname: "주코", timeZone: "Asia/Seoul", providers: [.google], hasProfileImage: false, profileImageVersion: nil,
        createdAt: Date(timeIntervalSince1970: 0),
        space: MeSpace(
            id: "s", type: couple ? .couple : .personal, myColor: "pick-orange",
            partner: couple ? MePartner(id: "partner", nickname: "민지", color: "pick-blue", hasProfileImage: false, profileImageVersion: nil) : nil,
            togetherColor: couple ? "pick-purple" : nil, startDate: nil, linkedAt: nil, importPending: false, importCounts: nil
        )
    )
}

private func event(_ id: String = "e", author: String = "me", together: Bool = false, allDay: Bool = false, note: String? = nil, reminder: ReminderOption? = nil) -> Event {
    let timing: EventTiming = allDay
        ? .allDay(start: day(2026, 10, 12), end: day(2026, 10, 12))
        : .timed(start: seoulTime(2026, 10, 12, 19, 30), end: seoulTime(2026, 10, 12, 21, 0))
    return Event(id: id, title: "저녁", note: note, timing: timing, isTogether: together, authorId: author, updatedBy: nil, reminder: reminder.map { EventReminder(option: $0, fireAt: now) }, createdAt: .distantPast, updatedAt: .distantPast)
}

private let notFoundError = DataError.api(ApiError(code: "NOT_FOUND"))
private let notAuthorError = DataError.api(ApiError(code: "NOT_AUTHOR"))

@MainActor
private func settle() async {
    for _ in 0..<20 { await Task.yield() }
}

// MARK: - 캘린더 홈에서 열기

@MainActor
@Suite("캘린더 홈에서 일정 열기 (FR-CAL-02 AC9, D-173)")
struct CalendarOpenTests {
    private func make() async -> CalendarStore {
        let store = CalendarStore(me: FakeMeRepository(me: me()), events: FakeEventRepository(), anniversaries: FakeAnniversaryRepository(), notifications: FakeNotificationRepository(), couple: FakeCoupleRepository(), tutorial: FakeTutorialRepository(), clock: FixedClock(now), timeZone: { seoul })
        store.send(.appeared)
        await settle()
        return store
    }

    @Test("D-173 같은 날짜 칸을 빨리 두 번 누르면 첫 누름에 고르고 그 날로 새로 추가를 연다")
    func doubleTap() async {
        let store = await make()
        var effects = store.effects.makeAsyncIterator()
        store.send(.selectDay(day(2026, 10, 20)))
        #expect(store.state.selected == day(2026, 10, 20))
        store.send(.selectDay(day(2026, 10, 20)))
        #expect(await effects.next() == .newEvent(day(2026, 10, 20)))
    }

    @Test("D-173 다른 날짜 칸을 이어 누르면 새로 추가가 아니다")
    func differentDays() async {
        let store = await make()
        var effects = store.effects.makeAsyncIterator()
        store.send(.selectDay(day(2026, 10, 20)))
        store.send(.selectDay(day(2026, 10, 21)))
        store.send(.tapAdd)
        #expect(await effects.next() == .newEvent(day(2026, 10, 21)))
    }

    @Test("FR-CAL-02 AC9 FAB와 이 날에 추가하기는 선택한 날로 새로 추가를 연다")
    func fab() async {
        let store = await make()
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapAdd)
        #expect(await effects.next() == .newEvent(day(2026, 10, 12)))
    }

    @Test("D-173 날짜 칸 접근성 동작 새로 추가")
    func addAction() async {
        let store = await make()
        var effects = store.effects.makeAsyncIterator()
        store.send(.addOnDay(day(2026, 10, 3)))
        #expect(store.state.selected == day(2026, 10, 3))
        #expect(await effects.next() == .newEvent(day(2026, 10, 3)))
    }

    @Test("SCR-CAL-02 일정 카드를 누르면 일정 상세를 연다")
    func openEvent() async {
        let store = await make()
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapEvent("e1"))
        #expect(await effects.next() == .openEvent("e1"))
    }

    @Test("D-111 위 화면이 남긴 안내를 스낵바로 보여 준다")
    func message() async {
        let store = await make()
        store.send(.showMessage("문제가 생겼어요"))
        #expect(store.state.snackbar?.text == "문제가 생겼어요")
    }
}

// MARK: - 일정 상세

@MainActor
@Suite("일정 상세 (SCR-CAL-02)")
struct EventDetailStoreTests {
    private func make(_ event: Event?, me: Me = me(), events: FakeEventRepository = FakeEventRepository()) async -> EventDetailStore {
        if let event { events.store(event, id: event.id) }
        let store = EventDetailStore(id: event?.id ?? "e", me: FakeMeRepository(me: me), events: events, timeZone: seoul)
        store.send(.appeared)
        await settle()
        await store.waitForTasks()
        return store
    }

    @Test("FR-CAL-03 AC1 AC2 내 일정과 함께 일정은 고칠 수 있고 상대의 나 일정은 못 고친다")
    func permissions() async {
        #expect(await make(event(author: "me")).state.canEdit)
        #expect(await make(event(author: "partner", together: true)).state.canEdit)
        let partnerOnly = await make(event(author: "partner"))
        #expect(!partnerOnly.state.canEdit)
        #expect(partnerOnly.state.target == .partner)
    }

    @Test("FR-CAL-03 AC3 작성자 닉네임을 보여 준다")
    func author() async {
        #expect(await make(event(author: "me")).state.authorName == "주코")
        #expect(await make(event(author: "partner", together: true)).state.authorName == "민지")
    }

    @Test("FR-CAL-03 들어오면 GET events id로 다시 읽는다")
    func refresh() async {
        let events = FakeEventRepository()
        _ = await make(event(), events: events)
        #expect(events.calls == ["get e"])
    }

    @Test("D-111 상세 요청이 404면 닫고 앞 화면에 공통 오류")
    func notFound() async {
        let events = FakeEventRepository()
        events.fail("get", with: notFoundError)
        let store = EventDetailStore(id: "e", me: FakeMeRepository(me: me()), events: events, timeZone: seoul)
        var effects = store.effects.makeAsyncIterator()
        store.send(.appeared)
        #expect(await effects.next() == .close(message: "문제가 생겼어요. 잠시 후 다시 시도해 주세요"))
    }

    @Test("FR-CAL-03 AC6 D-109 삭제 다이얼로그 문구는 커플과 개인 공간이 다르다")
    func dialogCopy() {
        let couple = EventDetailScreen.deleteDialog(isCouple: true)
        #expect(couple.title == "일정을 삭제할까요?")
        #expect(couple.message == "삭제하면 상대 캘린더에서도 사라지고 되돌릴 수 없어요.")
        #expect(couple.confirmTitle == "삭제")
        #expect(EventDetailScreen.deleteDialog(isCouple: false).message == "삭제하면 되돌릴 수 없어요.")
    }

    @Test("FR-CAL-03 AC6 삭제를 확인하면 DELETE 뒤 닫는다")
    func delete() async {
        let events = FakeEventRepository()
        let store = await make(event(), events: events)
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapDelete)
        #expect(store.state.isDeleteDialogOpen)
        store.send(.confirmDelete)
        #expect(await effects.next() == .close(message: nil))
        #expect(events.calls.last == "delete e")
    }

    @Test("FR-CAL-03 AC6 취소하면 지우지 않는다")
    func cancel() async {
        let events = FakeEventRepository()
        let store = await make(event(), events: events)
        store.send(.tapDelete)
        store.send(.cancelDelete)
        await store.waitForTasks()
        #expect(!store.state.isDeleteDialogOpen)
        #expect(events.calls == ["get e"])
    }

    @Test("D-121 삭제가 403이면 공통 오류를 보여 주고 화면에 남는다")
    func notAuthor() async {
        let events = FakeEventRepository()
        events.fail("delete", with: notAuthorError)
        let store = await make(event(author: "partner", together: true), events: events)
        store.send(.confirmDelete)
        await store.waitForTasks()
        #expect(store.state.snackbar?.text == "문제가 생겼어요. 잠시 후 다시 시도해 주세요")
        #expect(!store.state.isLoading)
    }

    @Test("NFR-OFF-02 오프라인이면 삭제를 안내한다")
    func deleteOffline() async {
        let events = FakeEventRepository()
        events.fail("delete", with: .offline)
        let store = await make(event(), events: events)
        store.send(.confirmDelete)
        await store.waitForTasks()
        #expect(store.state.snackbar?.text == "인터넷 연결이 필요해요")
    }

    @Test("FR-CAL-05 내 알림 칩을 고르면 PUT, 없음이면 DELETE를 보낸다")
    func reminder() async {
        let events = FakeEventRepository()
        let store = await make(event(reminder: .hour1), events: events)
        store.send(.pickReminder(.min10))
        await store.waitForTasks()
        store.send(.pickReminder(nil))
        await store.waitForTasks()
        #expect(events.calls == ["get e", "reminder e MIN_10", "reminder e none"])
    }

    @Test("FR-CAL-05 AC1 AC2 종일 일정에 시간 일정 알림은 보내지 않고 같은 값은 다시 보내지 않는다")
    func reminderGuard() async {
        let events = FakeEventRepository()
        let store = await make(event(allDay: true, reminder: .allDay9AM), events: events)
        store.send(.pickReminder(.min10))
        store.send(.pickReminder(.allDay9AM))
        await store.waitForTasks()
        #expect(events.calls == ["get e"])
    }

    @Test("D-111 기기에서 일정이 사라지면 닫는다")
    func removedElsewhere() async {
        let events = FakeEventRepository()
        let store = await make(event(), events: events)
        var effects = store.effects.makeAsyncIterator()
        events.store(nil, id: "e")
        #expect(await effects.next() == .close(message: nil))
    }
}

// MARK: - 일정 작성·수정

@MainActor
@Suite("일정 작성·수정 (SCR-CAL-03)")
struct EventEditStoreTests {
    private func make(_ mode: EventEditState.Mode = .new(day(2026, 10, 20)), me: Me = me(), events: FakeEventRepository = FakeEventRepository(), at date: Date = now) async -> EventEditStore {
        let store = EventEditStore(mode: mode, me: FakeMeRepository(me: me), events: events, clock: FixedClock(date), timeZone: seoul)
        store.send(.appeared)
        await settle()
        await store.waitForTasks()
        return store
    }

    @Test("FR-CAL-02 AC8 D-114 새 일정은 고른 날, 다음 정시부터 1시간이다")
    func defaults() async {
        let store = await make()
        #expect(store.state.startDate == day(2026, 10, 20))
        #expect(store.state.endDate == day(2026, 10, 20))
        #expect(store.state.startTime == .init(hour: 16, minute: 0))
        #expect(store.state.endTime == .init(hour: 17, minute: 0))
        #expect(!store.state.together)
        #expect(store.state.notifyPartner)
        #expect(store.state.reminder == nil)
    }

    @Test("Q-17 다음 정시가 다음 날이면 23:00 ~ 23:59")
    func lateNight() async {
        // 서울 2026-10-12 23:20
        let store = await make(at: seoulTime(2026, 10, 12, 23, 20))
        #expect(store.state.startTime == .init(hour: 23, minute: 0))
        #expect(store.state.endTime == .init(hour: 23, minute: 59))
    }

    @Test("FR-CAL-02 AC7 제목이 비었거나 공백뿐이면 저장할 수 없고 50자에서 더 들어가지 않는다")
    func emptyTitle() async {
        let store = await make()
        #expect(!store.state.canSave)
        store.send(.titleChanged("   "))
        #expect(!store.state.canSave)
        store.send(.titleChanged(String(repeating: "가", count: 60)))
        #expect(store.state.title.unicodeScalars.count == 50)
        #expect(store.state.canSave)
    }

    @Test("FR-CAL-02 AC1 D-89 저장하면 앞뒤 공백을 지운 제목으로 POST하고 닫는다")
    func create() async {
        let events = FakeEventRepository()
        let store = await make(events: events)
        var effects = store.effects.makeAsyncIterator()
        store.send(.titleChanged("  저녁 데이트 "))
        store.send(.noteChanged("예약"))
        store.send(.tapSave)
        #expect(await effects.next() == .close(message: nil))
        #expect(events.calls == ["create 저녁 데이트 예약 false true"])
    }

    @Test("FR-CAL-02 AC4 FR-NOTI-04 함께를 고르고 알림 보내기를 끄면 그대로 보낸다")
    func together() async {
        let events = FakeEventRepository()
        let store = await make(events: events)
        store.send(.titleChanged("t"))
        store.send(.pickTogether(true))
        store.send(.notifyChanged(false))
        store.send(.tapSave)
        await store.waitForTasks()
        #expect(events.calls == ["create t - true false"])
    }

    @Test("FR-CAL-02 AC4 개인 공간은 대상과 알림 보내기를 보내지 않는다")
    func solo() async {
        let events = FakeEventRepository()
        let store = await make(me: me(couple: false), events: events)
        #expect(!store.state.showsTargetSelector)
        #expect(!store.state.showsNotify)
        store.send(.titleChanged("t"))
        store.send(.tapSave)
        await store.waitForTasks()
        #expect(events.calls == ["create t - - -"])
    }

    @Test("FR-CAL-02 AC2 하루 종일을 켜면 날짜만 보내고 끄면 마지막 시간으로 돌아간다")
    func allDay() async {
        let store = await make()
        store.send(.tapTime(.start))
        store.send(.timeConfirmed(hour: 9, minute: 15))
        store.send(.allDayChanged(true))
        #expect(store.state.timing == .allDay(start: day(2026, 10, 20), end: day(2026, 10, 20)))
        store.send(.allDayChanged(false))
        #expect(store.state.startTime == .init(hour: 9, minute: 15))
    }

    @Test("D-107 하루 종일을 바꾸면 고른 알림은 없음으로")
    func reminderResetOnAllDay() async {
        let store = await make()
        store.send(.tapReminder)
        store.send(.pickReminder(.hour1))
        #expect(store.state.reminder == .hour1)
        store.send(.allDayChanged(true))
        #expect(store.state.reminder == nil)
        store.send(.pickReminder(.hour1))
        #expect(store.state.reminder == nil)
    }

    @Test("FR-CAL-02 AC3 종료가 시작보다 이르면 오류이고 저장되지 않는다")
    func endBeforeStart() async {
        let events = FakeEventRepository()
        let store = await make(events: events)
        store.send(.titleChanged("t"))
        store.send(.tapTime(.end))
        store.send(.timeConfirmed(hour: 15, minute: 0))
        #expect(store.state.endError)
        #expect(!store.state.canSave)
        store.send(.tapSave)
        await store.waitForTasks()
        #expect(events.calls.isEmpty)
    }

    @Test("FR-CAL-02 AC3 종료가 시작과 같으면 저장할 수 있다")
    func endEqualsStart() async {
        let store = await make()
        store.send(.titleChanged("t"))
        store.send(.tapTime(.end))
        store.send(.timeConfirmed(hour: 16, minute: 0))
        #expect(!store.state.endError)
        #expect(store.state.canSave)
    }

    @Test("FR-CAL-02 AC1 종료 날짜를 바꿔 여러 날 일정을 만든다")
    func multiDay() async {
        let store = await make()
        store.send(.tapDate(.end))
        store.send(.dateConfirmed(day(2026, 10, 22)))
        #expect(store.state.endDate == day(2026, 10, 22))
        #expect(store.state.sheet == nil)
        store.send(.tapDate(.start))
        store.send(.dateConfirmed(day(2051, 1, 1)))
        #expect(store.state.startDate == day(2026, 10, 20))
    }

    @Test("FR-CAL-02 AC6 D-108 알림을 골랐으면 POST 뒤 PUT 알림")
    func createWithReminder() async {
        let events = FakeEventRepository()
        let store = await make(events: events)
        store.send(.titleChanged("t"))
        store.send(.tapReminder)
        store.send(.pickReminder(.min10))
        store.send(.tapSave)
        await store.waitForTasks()
        #expect(events.calls == ["create t - false true", "reminder new-id MIN_10"])
    }

    @Test("FR-CAL-02 AC6 D-108 알림만 실패하면 닫고 공통 오류")
    func reminderFails() async {
        let events = FakeEventRepository()
        events.fail("reminder", with: .api(ApiError(code: "INTERNAL_ERROR")))
        let store = await make(events: events)
        var effects = store.effects.makeAsyncIterator()
        store.send(.titleChanged("t"))
        store.send(.pickReminder(.min10))
        store.send(.tapSave)
        #expect(await effects.next() == .close(message: "문제가 생겼어요. 잠시 후 다시 시도해 주세요"))
    }

    @Test("NFR-OFF-02 오프라인이면 화면에 남아 안내한다")
    func offline() async {
        let events = FakeEventRepository()
        events.fail("create", with: .offline)
        let store = await make(events: events)
        store.send(.titleChanged("t"))
        store.send(.tapSave)
        await store.waitForTasks()
        #expect(store.state.snackbar?.text == "인터넷 연결이 필요해요")
        #expect(!store.state.isLoading)
        store.send(.titleChanged("t2"))
        #expect(store.state.title == "t2")
    }

    @Test("FR-CAL-03 수정은 바뀐 필드만 보내고 메모를 지우면 null")
    func editPatch() async {
        let events = FakeEventRepository()
        events.store(event(note: "예약"), id: "e")
        let store = await make(.edit("e"), events: events)
        #expect(store.state.isEdit)
        #expect(!store.state.showsNotify)
        #expect(store.state.startTime == .init(hour: 19, minute: 30))
        store.send(.titleChanged("저녁 약속"))
        store.send(.noteChanged(""))
        store.send(.tapSave)
        await store.waitForTasks()
        #expect(events.calls == ["update e title=저녁 약속,note=nil"])
    }

    @Test("FR-CAL-03 AC4 D-77 상대가 만든 함께 일정은 대상을 읽기 전용으로 두고 보내지 않는다")
    func partnerEdit() async {
        let events = FakeEventRepository()
        events.store(event(author: "partner", together: true), id: "e")
        let store = await make(.edit("e"), events: events)
        #expect(store.state.targetReadOnly)
        #expect(!store.state.showsTargetSelector)
        store.send(.pickTogether(false))
        store.send(.titleChanged("바뀐 제목"))
        store.send(.tapSave)
        await store.waitForTasks()
        #expect(events.calls == ["update e title=바뀐 제목"])
    }

    @Test("FR-CAL-05 AC4 D-120 종일을 바꾸면 서버가 알림을 지우므로 새로 고른 알림을 다시 건다")
    func editReminder() async {
        let events = FakeEventRepository()
        events.store(event(reminder: .hour1), id: "e")
        let store = await make(.edit("e"), events: events)
        #expect(store.state.reminder == .hour1)
        store.send(.allDayChanged(true))
        store.send(.pickReminder(.allDay9AM))
        store.send(.tapSave)
        await store.waitForTasks()
        #expect(events.calls == ["update e timing", "reminder e ALLDAY_9AM"])
    }

    @Test("FR-CAL-03 아무것도 바꾸지 않으면 요청 없이 닫는다")
    func editNothing() async {
        let events = FakeEventRepository()
        events.store(event(reminder: .hour1), id: "e")
        let store = await make(.edit("e"), events: events)
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapSave)
        #expect(await effects.next() == .close(message: nil))
        #expect(events.calls.isEmpty)
    }

    @Test("FR-CAL-03 AC7 수정이 404면 상세까지 닫고 공통 오류")
    func editNotFound() async {
        let events = FakeEventRepository()
        events.store(event(), id: "e")
        events.fail("update", with: notFoundError)
        let store = await make(.edit("e"), events: events)
        var effects = store.effects.makeAsyncIterator()
        store.send(.titleChanged("x"))
        store.send(.tapSave)
        #expect(await effects.next() == .closeAll(message: "문제가 생겼어요. 잠시 후 다시 시도해 주세요"))
    }

    @Test("D-121 수정이 403이면 수정 화면만 닫고 공통 오류")
    func editNotAuthor() async {
        let events = FakeEventRepository()
        events.store(event(author: "partner", together: true), id: "e")
        events.fail("update", with: notAuthorError)
        let store = await make(.edit("e"), events: events)
        var effects = store.effects.makeAsyncIterator()
        store.send(.titleChanged("x"))
        store.send(.tapSave)
        #expect(await effects.next() == .close(message: "문제가 생겼어요. 잠시 후 다시 시도해 주세요"))
    }

    @Test("FR-CAL-04 색상 변경은 커플 공간의 대상 선택에서만 우리 색상을 연다")
    func colors() async {
        let store = await make()
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapColors)
        #expect(await effects.next() == .openColors)
    }
}

// MARK: - 표기

@Suite("일정 표기 (D-113, D-64)")
struct EventFormatTests {
    @Test("D-113 상세·작성 시각은 오전·오후 12시간제")
    func time() {
        #expect(EventFormat.time(hour: 19, minute: 30) == "오후 7:30")
        #expect(EventFormat.time(hour: 0, minute: 5) == "오전 12:05")
        #expect(EventFormat.time(hour: 12, minute: 0) == "오후 12:00")
        #expect(EventFormat.time(hour: 9, minute: 0) == "오전 9:00")
    }

    @Test("D-64 상세 일시는 시작 줄과 종료 줄이고 종일은 날짜만")
    func lines() {
        let trip = Event(id: "t", title: "t", note: nil, timing: .timed(start: seoulTime(2026, 10, 17, 10, 0), end: seoulTime(2026, 10, 18, 18, 0)), isTogether: false, authorId: "me", updatedBy: nil, reminder: nil, createdAt: .distantPast, updatedAt: .distantPast)
        let lines = EventFormat.lines(of: trip, in: seoul)
        #expect(lines.start == "10월 17일 (토) 오전 10:00")
        #expect(lines.end == "10월 18일 (일) 오후 6:00")
        #expect(EventFormat.lines(of: event(allDay: true), in: seoul).start == "10월 12일 (월)")
    }

    @Test("FR-CAL-05 AC1 AC2 알림 선택지")
    func reminderChoices() {
        #expect(EventFormat.reminderChoices(isAllDay: false).map(EventFormat.reminder) == ["없음", "정시", "10분 전", "1시간 전", "1일 전"])
        #expect(EventFormat.reminderChoices(isAllDay: true).map(EventFormat.reminder) == ["없음", "당일 오전 9시", "1일 전 오전 9시"])
    }
}
