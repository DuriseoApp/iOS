import CoreDesignSystem
import Domain
import Foundation
import Testing
@testable import FeatureCalendar

private let seoul = TimeZone(identifier: "Asia/Seoul")!
/// 서울 2026-10-12 15:00
private let now = Date(timeIntervalSince1970: 1_791_784_800)
private func day(_ y: Int, _ m: Int, _ d: Int) -> LocalDate { LocalDate(year: y, month: m, day: d)! }

private func me(couple: Bool = true, startDate: LocalDate? = day(2026, 10, 3)) -> Me {
    Me(
        id: "me", accountType: .member, nickname: "주코", timeZone: "Asia/Seoul", providers: [.google], hasProfileImage: false, profileImageVersion: nil,
        createdAt: Date(timeIntervalSince1970: 0),
        space: MeSpace(
            id: "s", type: couple ? .couple : .personal, myColor: "pick-orange",
            partner: couple ? MePartner(id: "partner", nickname: "민지", color: "pick-blue", hasProfileImage: false, profileImageVersion: nil) : nil,
            togetherColor: couple ? "pick-purple" : nil, startDate: couple ? startDate : nil, linkedAt: nil, importPending: false, importCounts: nil
        )
    )
}

private func allDay(_ id: String, _ start: LocalDate, _ end: LocalDate, author: String = "me", together: Bool = false) -> Event {
    Event(id: id, title: id, note: nil, timing: .allDay(start: start, end: end), isTogether: together, authorId: author, updatedBy: nil, reminder: nil, createdAt: .distantPast, updatedAt: .distantPast)
}

private func timed(_ id: String, _ start: Date, author: String = "me") -> Event {
    Event(id: id, title: id, note: nil, timing: .timed(start: start, end: start.addingTimeInterval(3600)), isTogether: false, authorId: author, updatedBy: nil, reminder: nil, createdAt: .distantPast, updatedAt: .distantPast)
}

@MainActor
private func settle() async {
    for _ in 0..<20 { await Task.yield() }
}

@MainActor
private func makeStore(_ me: Me? = me(), events: FakeEventRepository = FakeEventRepository(), couple: FakeCoupleRepository = FakeCoupleRepository(), anniversaries: FakeAnniversaryRepository = FakeAnniversaryRepository(), notifications: FakeNotificationRepository = FakeNotificationRepository(), at date: Date = now) async -> CalendarStore {
    let store = CalendarStore(me: FakeMeRepository(me: me), events: events, anniversaries: anniversaries, notifications: notifications, couple: couple, tutorial: FakeTutorialRepository(), clock: FixedClock(date), timeZone: { seoul })
    store.send(.appeared)
    await settle()
    return store
}

@MainActor
@Suite("캘린더 홈 (SCR-CAL-01)")
struct CalendarStoreTests {
    @Test("FR-CAL-01 AC1 처음 열면 오늘이 속한 달이 보이고 오늘이 선택돼 있다")
    func today() async {
        let store = await makeStore()
        #expect(store.state.today == day(2026, 10, 12))
        #expect(store.state.month == CalendarMonth(year: 2026, month: 10))
        #expect(store.state.selected == day(2026, 10, 12))
    }

    @Test("FR-CAL-01 AC2 날짜를 누르면 그 날의 일정이 종일 먼저 보인다")
    func selectDay() async {
        let events = FakeEventRepository([
            timed("dinner", now.addingTimeInterval(5 * 86_400)),
            allDay("trip", day(2026, 10, 17), day(2026, 10, 18), together: true),
        ])
        let store = await makeStore(events: events)
        store.send(.selectDay(day(2026, 10, 17)))
        #expect(store.state.selected == day(2026, 10, 17))
        #expect(store.state.selectedEvents.map(\.id) == ["trip", "dinner"])
        store.send(.selectDay(day(2026, 10, 18)))
        #expect(store.state.selectedEvents.map(\.id) == ["trip"])
    }

    @Test("SCR-CAL-01 다른 달 날짜 칸은 눌리지 않는다")
    func otherMonthDay() async {
        let store = await makeStore()
        store.send(.selectDay(day(2026, 9, 30)))
        #expect(store.state.selected == day(2026, 10, 12))
    }

    @Test("FR-CAL-01 AC3 커플이고 처음 만난 날이 있으면 D+N이 보인다")
    func dday() async {
        let store = await makeStore(me(startDate: day(2026, 10, 3)))
        #expect(store.state.daysTogether == 10)
        #expect(!store.state.showsStartDatePrompt)
    }

    @Test("D-116 D+N은 1보다 작으면 D+1이다")
    func ddayMinimum() async {
        let store = await makeStore(me(startDate: day(2026, 10, 13)))
        #expect(store.state.daysTogether == 1)
    }

    @Test("FR-CAL-01 AC5 개인 공간에는 D-day가 없다")
    func soloAppBar() async {
        let store = await makeStore(me(couple: false))
        #expect(!store.state.isCouple)
        #expect(store.state.daysTogether == nil)
        #expect(!store.state.showsStartDatePrompt)
    }

    @Test("FR-COUPLE-04 AC2 처음 만난 날이 없는 커플은 입력 안내를 누르면 시트가 뜬다")
    func startDatePrompt() async {
        let store = await makeStore(me(startDate: nil))
        #expect(store.state.showsStartDatePrompt)
        store.send(.tapStartDatePrompt)
        #expect(store.state.isStartDatePickerOpen)
        store.send(.dismissStartDate)
        #expect(!store.state.isStartDatePickerOpen)
    }

    @Test("FR-COUPLE-04 AC2 처음 만난 날을 저장하면 PATCH space를 보내고 시트를 닫는다")
    func saveStartDate() async {
        let couple = FakeCoupleRepository()
        let store = await makeStore(me(startDate: nil), couple: couple)
        store.send(.tapStartDatePrompt)
        store.send(.startDateSaved(day(2024, 5, 1)))
        await store.waitForTasks()
        #expect(couple.calls == ["startDate 2024-05-01"])
        #expect(!store.state.isStartDatePickerOpen)
        #expect(!store.state.isLoading)
    }

    @Test("NFR-OFF-02 오프라인이면 처음 만난 날 저장을 안내하고 시트를 둔다")
    func saveStartDateOffline() async {
        let couple = FakeCoupleRepository()
        couple.fail("startDate", with: .offline)
        let store = await makeStore(me(startDate: nil), couple: couple)
        store.send(.tapStartDatePrompt)
        store.send(.startDateSaved(day(2024, 5, 1)))
        await store.waitForTasks()
        #expect(store.state.snackbar?.text == "인터넷 연결이 필요해요")
        #expect(store.state.isStartDatePickerOpen)
    }

    @Test("FR-CAL-01 AC6 D-166 다음 달로 가면 같은 날짜를 고르고 그 달을 다시 불러온다")
    func nextMonth() async {
        let events = FakeEventRepository()
        let store = await makeStore(events: events, at: Date(timeIntervalSince1970: 1_790_748_000)) // 서울 2026-09-30
        store.send(.nextMonth)
        await store.waitForTasks()
        #expect(store.state.month == CalendarMonth(year: 2026, month: 10))
        #expect(store.state.selected == day(2026, 10, 30))
        store.send(.previousMonth)
        store.send(.previousMonth)
        await store.waitForTasks()
        #expect(store.state.selected == day(2026, 8, 30))
        let refreshed = events.refreshed
        #expect(refreshed.contains(CalendarMonth(year: 2026, month: 10)!))
        #expect(refreshed.contains(CalendarMonth(year: 2026, month: 8)!))
        #expect(events.observed.last == CalendarMonth(year: 2026, month: 8))
    }

    @Test("FR-CAL-01 AC6 2050년 12월에서는 다음 달로 가지 않는다")
    func maximumMonth() async {
        let store = await makeStore()
        store.send(.monthPicked(CalendarMonth(year: 2050, month: 12)!))
        #expect(!store.state.canGoNext)
        store.send(.nextMonth)
        #expect(store.state.month == CalendarMonth(year: 2050, month: 12))
    }

    @Test("D-167 월 제목을 누르면 연도와 월 시트가 뜨고 완료하면 그 달로 간다")
    func monthPicker() async {
        let store = await makeStore()
        store.send(.tapMonthTitle)
        #expect(store.state.isMonthPickerOpen)
        store.send(.monthPicked(CalendarMonth(year: 2027, month: 2)!))
        #expect(!store.state.isMonthPickerOpen)
        #expect(store.state.month == CalendarMonth(year: 2027, month: 2))
        #expect(store.state.selected == day(2027, 2, 12))
    }

    @Test("D-167 시트 밖을 누르면 달을 바꾸지 않고 닫는다")
    func monthPickerDismiss() async {
        let store = await makeStore()
        store.send(.tapMonthTitle)
        store.send(.dismissMonthPicker)
        #expect(!store.state.isMonthPickerOpen)
        #expect(store.state.month == CalendarMonth(year: 2026, month: 10))
    }

    @Test("FR-CAL-01 AC7 화면에 들어올 때마다 보이는 달을 다시 불러온다")
    func refreshOnAppear() async {
        let events = FakeEventRepository()
        let store = await makeStore(events: events)
        store.send(.appeared)
        await store.waitForTasks()
        #expect(events.refreshed == [CalendarMonth(year: 2026, month: 10)!, CalendarMonth(year: 2026, month: 10)!])
        #expect(events.observed == [CalendarMonth(year: 2026, month: 10)!])
    }

    @Test("Q-27 앱으로 돌아오면 보이는 달을 다시 불러온다")
    func refreshOnActive() async {
        let events = FakeEventRepository()
        let store = await makeStore(events: events)
        store.send(.becameActive)
        await store.waitForTasks()
        #expect(events.refreshed.count == 2)
    }

    @Test("D-112 불러오기에 실패해도 안내 없이 저장된 일정을 보여 준다")
    func refreshSilent() async {
        let events = FakeEventRepository([allDay("kept", day(2026, 10, 12), day(2026, 10, 12))])
        events.lock.withLock { $0.error = .offline }
        let store = await makeStore(events: events)
        await store.refresh()
        await store.waitForTasks()
        #expect(store.state.snackbar == nil)
        #expect(store.state.selectedEvents.map(\.id) == ["kept"])
    }

    @Test("FR-CAL-01 AC8 날짜 칸 점은 서로 다른 사람 색 최대 3개다")
    func dots() async {
        let store = await makeStore()
        let events = [
            allDay("a", day(2026, 10, 12), day(2026, 10, 12)),
            allDay("b", day(2026, 10, 12), day(2026, 10, 12), author: "partner"),
            allDay("c", day(2026, 10, 12), day(2026, 10, 12)),
            allDay("d", day(2026, 10, 12), day(2026, 10, 12), together: true),
        ]
        #expect(store.state.dotTargets(for: events) == [.me, .partner, .together])
    }

    @Test("D-163 펼치기와 접기 상태를 바꾼다")
    func expand() async {
        let store = await makeStore()
        store.send(.setExpanded(true))
        #expect(store.state.isExpanded)
        store.send(.setExpanded(false))
        #expect(!store.state.isExpanded)
    }

    @Test("SCR-CAL-01 전체 메뉴 버튼은 전체 메뉴를 연다")
    func menu() async {
        let store = await makeStore()
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapMenu)
        #expect(await effects.next() == .openMenu)
    }

    @Test("D-113 일정 카드 시간은 24시간제 두 자리다")
    func clockText() {
        #expect(CalendarScreen.clockText(hour: 7, minute: 5) == "07:05")
        #expect(CalendarScreen.clockText(hour: 19, minute: 30) == "19:30")
    }

    @Test("SCR-CAL-01 월 제목은 연도에 쉼표가 없다")
    func monthTitle() {
        #expect(CalendarScreen.monthTitle(CalendarMonth(year: 2026, month: 10)!) == "2026년 10월")
    }
}
