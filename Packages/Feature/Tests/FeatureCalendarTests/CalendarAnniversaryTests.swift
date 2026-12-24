import CoreDesignSystem
import Domain
import Foundation
import Testing
@testable import FeatureCalendar

private let seoul = TimeZone(identifier: "Asia/Seoul")!
/// 서울 2026-10-12 15:00
private let now = Date(timeIntervalSince1970: 1_791_784_800)
private func day(_ y: Int, _ m: Int, _ d: Int) -> LocalDate { LocalDate(year: y, month: m, day: d)! }

private func me(startDate: LocalDate? = day(2026, 4, 7)) -> Me {
    Me(
        id: "me", accountType: .member, nickname: "주코", timeZone: "Asia/Seoul", providers: [.google], hasProfileImage: false, profileImageVersion: nil,
        createdAt: Date(timeIntervalSince1970: 0),
        space: MeSpace(
            id: "s", type: .couple, myColor: "pick-orange",
            partner: MePartner(id: "partner", nickname: "민지", color: "pick-blue", hasProfileImage: false, profileImageVersion: nil),
            togetherColor: "pick-purple", startDate: startDate, linkedAt: nil, importPending: false, importCounts: nil
        )
    )
}

private func auto(_ name: String, _ date: LocalDate) -> AnniversaryOccurrence {
    AnniversaryOccurrence(anniversaryId: nil, kind: .auto, name: name, date: date, daysLeft: 0, repeatsYearly: false, authorId: nil)
}

private func custom(_ name: String, _ date: LocalDate, by author: String = "me") -> AnniversaryOccurrence {
    AnniversaryOccurrence(anniversaryId: name, kind: .custom, name: name, date: date, daysLeft: 0, repeatsYearly: true, authorId: author)
}

private func allDay(_ id: String, _ date: LocalDate, author: String = "me", together: Bool = false) -> Event {
    Event(id: id, title: id, note: nil, timing: .allDay(start: date, end: date), isTogether: together, authorId: author, updatedBy: nil, reminder: nil, createdAt: .distantPast, updatedAt: .distantPast)
}

@MainActor
private func settle() async {
    for _ in 0..<20 { await Task.yield() }
}

@MainActor
private func make(_ me: Me = me(), events: [Event] = [], anniversaries: FakeAnniversaryRepository = FakeAnniversaryRepository(), notifications: FakeNotificationRepository = FakeNotificationRepository(), meRepository: FakeMeRepository? = nil) async -> CalendarStore {
    let store = CalendarStore(me: meRepository ?? FakeMeRepository(me: me), events: FakeEventRepository(events), anniversaries: anniversaries, notifications: notifications, couple: FakeCoupleRepository(), tutorial: FakeTutorialRepository(), clock: FixedClock(now), timeZone: { seoul })
    store.send(.appeared)
    await settle()
    return store
}

@MainActor
@Suite("캘린더 기념일 표시 (FR-CAL-01 AC2·AC8, SCR-CAL-01)")
struct CalendarAnniversaryTests {
    @Test("FR-CAL-01 AC2 D-65 선택한 날 목록은 기념일이 일정보다 먼저이고 기념일은 서버 순서 그대로다")
    func anniversaryFirst() async {
        let anniversaries = FakeAnniversaryRepository(month: [auto("200일", day(2026, 10, 23)), custom("생일", day(2026, 10, 23))])
        let store = await make(events: [allDay("dinner", day(2026, 10, 23))], anniversaries: anniversaries)
        store.send(.selectDay(day(2026, 10, 23)))
        #expect(store.state.selectedAnniversaries.map(\.name) == ["200일", "생일"])
        #expect(store.state.selectedEvents.map(\.id) == ["dinner"])
    }

    @Test("FR-ANNIV-02 AC6 D-117 자동 기념일 카드의 D+N은 그날의 값이다")
    func anniversaryDay() async {
        let store = await make()
        #expect(store.state.dayNumber(of: auto("200일", day(2026, 10, 23))) == 200)
        #expect(store.state.dayNumber(of: custom("생일", day(2026, 10, 23))) == nil)
        #expect(store.state.target(of: custom("생일", day(2026, 10, 23), by: "partner")) == .partner)
    }

    @Test("FR-CAL-01 AC8 D-65 기념일이 있는 날은 고리 하나와 사람 색 점 2개까지")
    func ringAndDots() async {
        let store = await make()
        let events = [allDay("a", day(2026, 10, 1)), allDay("b", day(2026, 10, 1), author: "partner"), allDay("c", day(2026, 10, 1), together: true)]
        #expect(store.state.dotTargets(for: events).count == 3)
        #expect(store.state.dotTargets(for: events, hasAnniversary: true) == [.me, .partner])
    }

    @Test("FR-CAL-01 AC3 AC5 D-day와 기념일 링크, 기념일 카드는 기념일 목록을 연다")
    func openAnniversaries() async {
        let store = await make()
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapAnniversaries)
        #expect(await effects.next() == .openAnniversaries)
    }

    @Test("FR-CAL-01 AC7 들어올 때와 달을 넘길 때 그 달의 기념일도 다시 불러온다")
    func refreshes() async {
        let anniversaries = FakeAnniversaryRepository()
        let store = await make(anniversaries: anniversaries)
        store.send(.nextMonth)
        await store.waitForTasks()
        #expect(Set(anniversaries.calls) == ["month 2026-10", "month 2026-11"])
        #expect(anniversaries.calls.count == 2)
    }

    @Test("FR-ANNIV-02 AC3 처음 만난 날이 바뀌면 그 달의 기념일을 다시 불러온다")
    func startDateReloads() async {
        let anniversaries = FakeAnniversaryRepository()
        let meRepository = FakeMeRepository(me: me(startDate: nil))
        let store = await make(anniversaries: anniversaries, meRepository: meRepository)
        await store.waitForTasks()
        meRepository.emit(me(startDate: day(2026, 4, 7)))
        await settle()
        await store.waitForTasks()
        #expect(anniversaries.calls.filter { $0 == "month 2026-10" }.count == 2)
    }
}
