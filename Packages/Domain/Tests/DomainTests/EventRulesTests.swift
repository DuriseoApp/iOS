import Foundation
import Testing
@testable import Domain

private let seoul = TimeZone(identifier: "Asia/Seoul")!
private func day(_ y: Int, _ m: Int, _ d: Int) -> LocalDate { LocalDate(year: y, month: m, day: d)! }
/// 서울 시각으로 만든 UTC 시각
private func seoulTime(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int) -> Date {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = seoul
    return calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
}

private func event(_ id: String, _ timing: EventTiming, author: String = "me", together: Bool = false) -> Event {
    Event(id: id, title: id, note: nil, timing: timing, isTogether: together, authorId: author, updatedBy: nil, reminder: nil, createdAt: .distantPast, updatedAt: .distantPast)
}

@Suite("달 이동 (FR-CAL-01 AC6, D-166)")
struct CalendarMonthTests {
    @Test("FR-CAL-01 AC6 1950년 1월 이전과 2050년 12월 이후로는 넘길 수 없다")
    func bounds() {
        #expect(CalendarMonth.minimum.previous == nil)
        #expect(CalendarMonth.maximum.next == nil)
        #expect(CalendarMonth(year: 2026, month: 12)!.next == CalendarMonth(year: 2027, month: 1))
        #expect(CalendarMonth(year: 2026, month: 1)!.previous == CalendarMonth(year: 2025, month: 12))
        #expect(CalendarMonth(year: 2060, month: 3)!.clamped() == .maximum)
    }

    @Test("D-166 달을 넘기면 같은 날짜, 없으면 말일을 고른다")
    func keepDay() {
        #expect(CalendarMonth(year: 2026, month: 2)!.day(keeping: 31) == day(2026, 2, 28))
        #expect(CalendarMonth(year: 2028, month: 2)!.day(keeping: 30) == day(2028, 2, 29))
        #expect(CalendarMonth(year: 2026, month: 11)!.day(keeping: 17) == day(2026, 11, 17))
    }

    @Test("SCR-CAL-01 달력 칸은 1일이 든 주의 일요일부터 말일이 든 주의 토요일까지다")
    func grid() {
        // 2026년 10월 1일은 목요일
        let days = CalendarMonth(year: 2026, month: 10)!.gridDays
        #expect(days.first == day(2026, 9, 27))
        #expect(days.last == day(2026, 10, 31))
        #expect(days.count == 35)
        // 2026년 2월은 일요일에 시작하는 28일
        #expect(CalendarMonth(year: 2026, month: 2)!.gridDays.count == 28)
        #expect(CalendarMonth(year: 2026, month: 8)!.gridDays.count == 42)
    }

    @Test("날짜 더하기와 요일")
    func addDays() {
        #expect(day(2026, 12, 31).adding(days: 1) == day(2027, 1, 1))
        #expect(day(2024, 3, 1).adding(days: -1) == day(2024, 2, 29))
        #expect(day(1950, 1, 1).weekday == 0)
        #expect(day(2026, 10, 17).weekday == 6)
    }
}

@Suite("캘린더 일정 규칙 (FR-CAL-01 AC2·AC8, FR-CAL-02 AC5)")
struct EventRulesTests {
    @Test("FR-CAL-01 AC2 D-119 종일 일정이 먼저이고 시간 일정은 보이는 시각순이다")
    func order() {
        let events = [
            event("t2", .timed(start: seoulTime(2026, 10, 17, 19, 30), end: seoulTime(2026, 10, 17, 21, 0))),
            event("a2", .allDay(start: day(2026, 10, 17), end: day(2026, 10, 17))),
            event("t1", .timed(start: seoulTime(2026, 10, 16, 9, 0), end: seoulTime(2026, 10, 17, 10, 0))),
            event("a1", .allDay(start: day(2026, 10, 15), end: day(2026, 10, 18))),
        ]
        let sorted = EventRules.sortedForDay(events, in: seoul).map(\.id)
        #expect(sorted == ["a1", "a2", "t1", "t2"])
    }

    @Test("FR-CAL-02 AC5 여러 날 일정은 걸친 모든 날에 보이고 시간 일정은 기기 시간대 날짜로 센다")
    func multiDay() {
        let trip = event("trip", .allDay(start: day(2026, 10, 30), end: day(2026, 11, 2)))
        // 서울 10월 17일 23:30 ~ 18일 01:00
        let late = event("late", .timed(start: seoulTime(2026, 10, 17, 23, 30), end: seoulTime(2026, 10, 18, 1, 0)))
        let october = CalendarMonth(year: 2026, month: 10)!
        let byDay = EventRules.eventsByDay([trip, late], in: october.firstDay...october.lastDay, timeZone: seoul)
        #expect(byDay[day(2026, 10, 30)]?.map(\.id) == ["trip"])
        #expect(byDay[day(2026, 10, 31)]?.map(\.id) == ["trip"])
        #expect(byDay[day(2026, 11, 1)] == nil)
        #expect(byDay[day(2026, 10, 17)]?.map(\.id) == ["late"])
        #expect(byDay[day(2026, 10, 18)]?.map(\.id) == ["late"])
        // 같은 일정을 UTC로 보면 하루 앞이다
        let utc = EventRules.eventsByDay([late], in: october.firstDay...october.lastDay, timeZone: TimeZone(identifier: "UTC")!)
        #expect(utc[day(2026, 10, 17)]?.map(\.id) == ["late"])
        #expect(utc[day(2026, 10, 18)] == nil)
    }

    @Test("D-113 여러 날 시간 일정은 걸친 날마다 시작 시각을 쓴다")
    func timeLabel() {
        let late = event("late", .timed(start: seoulTime(2026, 10, 17, 19, 5), end: seoulTime(2026, 10, 19, 1, 0)))
        let time = EventRules.startTime(of: late, in: seoul)
        #expect(time?.hour == 19 && time?.minute == 5)
        #expect(EventRules.startTime(of: event("a", .allDay(start: day(2026, 1, 1), end: day(2026, 1, 1))), in: seoul) == nil)
    }

    @Test("FR-CAL-04 AC1 대상은 함께, 내가 만든 것은 나, 상대가 만든 것은 상대다")
    func person() {
        #expect(EventRules.target(of: event("1", .allDay(start: day(2026, 1, 1), end: day(2026, 1, 1)), author: "p", together: true), myId: "me") == .together)
        #expect(EventRules.target(of: event("2", .allDay(start: day(2026, 1, 1), end: day(2026, 1, 1))), myId: "me") == .me)
        #expect(EventRules.target(of: event("3", .allDay(start: day(2026, 1, 1), end: day(2026, 1, 1)), author: "p"), myId: "me") == .partner)
    }

    @Test("FR-CAL-01 AC8 D-118 점은 앞에서부터 서로 다른 사람 색만 고른다")
    func dots() {
        let allDay = EventTiming.allDay(start: day(2026, 1, 1), end: day(2026, 1, 1))
        let events = [event("1", allDay), event("2", allDay), event("3", allDay, author: "p"), event("4", allDay, together: true), event("5", allDay, author: "p")]
        let keys: [EventTarget: String] = [.me: "orange", .partner: "blue", .together: "purple"]
        #expect(EventRules.dotTargets(events, myId: "me", limit: 3) { keys[$0]! } == [.me, .partner, .together])
        #expect(EventRules.dotTargets(events, myId: "me", limit: 2) { keys[$0]! } == [.me, .partner])
        // 상대와 함께가 같은 색이면 한 번만
        let same: [EventTarget: String] = [.me: "orange", .partner: "blue", .together: "blue"]
        #expect(EventRules.dotTargets(events, myId: "me", limit: 3) { same[$0]! } == [.me, .partner])
    }
}

@Suite("일정 JSON (API.md 3.3 Event)")
struct EventCodingTests {
    @Test("종일 일정은 날짜, 시간 일정은 일시로 읽는다")
    func decode() throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let allDay = try decoder.decode(Event.self, from: Data(#"{"id":"e1","title":"여행","note":null,"isAllDay":true,"start":"2026-10-30","end":"2026-11-02","isTogether":true,"authorId":"u1","updatedBy":null,"reminder":null,"createdAt":"2026-10-01T00:00:00Z","updatedAt":"2026-10-01T00:00:00Z"}"#.utf8))
        #expect(allDay.timing == .allDay(start: day(2026, 10, 30), end: day(2026, 11, 2)))
        let timed = try decoder.decode(Event.self, from: Data(#"{"id":"e2","title":"저녁","note":"예약","isAllDay":false,"start":"2026-10-17T10:30:00Z","end":"2026-10-17T12:00:00Z","isTogether":false,"authorId":"u1","updatedBy":"u2","reminder":{"option":"MIN_10","fireAt":"2026-10-17T10:20:00Z"},"createdAt":"2026-10-01T00:00:00Z","updatedAt":"2026-10-02T00:00:00Z"}"#.utf8))
        #expect(timed.timing == .timed(start: Date(timeIntervalSince1970: 1_792_233_000), end: Date(timeIntervalSince1970: 1_792_238_400)))
        #expect(timed.reminder?.option == .min10)
        #expect(timed.note == "예약")
    }

    @Test("저장한 모양을 다시 읽으면 같은 일정이다")
    func roundTrip() throws {
        let original = event("e", .timed(start: seoulTime(2026, 10, 17, 19, 30), end: seoulTime(2026, 10, 17, 21, 0)), author: "p", together: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        #expect(try decoder.decode(Event.self, from: encoder.encode(original)) == original)
    }
}

@Suite("일정 작성 규칙 (FR-CAL-02, FR-CAL-03, NFR-LIMIT-01)")
struct EventEditRulesTests {
    @Test("NFR-LIMIT-01 길이는 코드 포인트로 자른다")
    func limit() {
        #expect(EventRules.limit("가나다라", max: 3) == "가나다")
        #expect(EventRules.limit("👍🏻ab", max: 3) == "👍🏻a")
        #expect(EventRules.limit("짧음", max: 50) == "짧음")
    }

    @Test("D-89 제목은 앞뒤 공백을 지우고 공백뿐이면 없는 것이다")
    func title() {
        #expect(EventRules.normalizeTitle("  저녁 \n") == "저녁")
        #expect(!EventRules.isTitleValid(" \t "))
        #expect(EventRules.isTitleValid(" a "))
    }

    @Test("FR-CAL-02 AC8 D-114 Q-17 기본 시각은 다음 정시부터 1시간, 늦은 밤은 23:00~23:59")
    func defaultTime() {
        let morning = EventRules.defaultTimes(currentHour: 9)
        #expect(morning.start == (10, 0) && morning.end == (11, 0))
        let ten = EventRules.defaultTimes(currentHour: 22)
        #expect(ten.start == (23, 0) && ten.end == (23, 59))
        let late = EventRules.defaultTimes(currentHour: 23)
        #expect(late.start == (23, 0) && late.end == (23, 59))
        let nine = EventRules.defaultTimes(currentHour: 21)
        #expect(nine.start == (22, 0) && nine.end == (23, 0))
    }

    @Test("FR-CAL-03 AC1 AC2 AC4 수정은 작성자와 함께 일정, 대상 바꾸기는 작성자만")
    func canEdit() {
        let mine = event("1", .allDay(start: day(2026, 1, 1), end: day(2026, 1, 1)))
        let partnerTogether = event("2", .allDay(start: day(2026, 1, 1), end: day(2026, 1, 1)), author: "p", together: true)
        let partnerOnly = event("3", .allDay(start: day(2026, 1, 1), end: day(2026, 1, 1)), author: "p")
        #expect(EventRules.canEdit(mine, myId: "me") && EventRules.canChangeTarget(mine, myId: "me"))
        #expect(EventRules.canEdit(partnerTogether, myId: "me") && !EventRules.canChangeTarget(partnerTogether, myId: "me"))
        #expect(!EventRules.canEdit(partnerOnly, myId: "me"))
    }

    @Test("FR-CAL-02 AC3 종료가 시작과 같으면 되고 이르면 안 된다")
    func endValid() {
        #expect(EventRules.isEndValid(.allDay(start: day(2026, 1, 2), end: day(2026, 1, 2))))
        #expect(!EventRules.isEndValid(.allDay(start: day(2026, 1, 2), end: day(2026, 1, 1))))
        let start = Date(timeIntervalSince1970: 100)
        #expect(EventRules.isEndValid(.timed(start: start, end: start)))
        #expect(!EventRules.isEndValid(.timed(start: start, end: start.addingTimeInterval(-60))))
    }

    @Test("D-74 고를 수 있는 날짜는 1950-01-01 ~ 2050-12-31")
    func selectable() {
        #expect(EventRules.isSelectable(day(1950, 1, 1)))
        #expect(EventRules.isSelectable(day(2050, 12, 31)))
        #expect(!EventRules.isSelectable(day(1949, 12, 31)))
        #expect(!EventRules.isSelectable(day(2051, 1, 1)))
    }
}
