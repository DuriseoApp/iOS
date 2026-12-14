import Foundation

/// 일정 작성·수정 규칙 (FR-CAL-02, FR-CAL-03, NFR-LIMIT-01)
public extension EventRules {
    /// 제목 최대 길이(코드 포인트, D-110)
    static let titleMax = 50
    /// 일정 메모 최대 길이(코드 포인트, D-110)
    static let noteMax = 1000

    /// 앞에서부터 `max` 코드 포인트까지 자른다. 더 입력되지 않게 할 때 쓴다 (FR-CAL-02 AC7)
    static func limit(_ text: String, max: Int) -> String {
        guard text.unicodeScalars.count > max else { return text }
        var view = String.UnicodeScalarView()
        view.append(contentsOf: text.unicodeScalars.prefix(max))
        return String(view)
    }

    /// 앞뒤 공백을 지운 제목 (D-89)
    static func normalizeTitle(_ title: String) -> String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 공백만 있으면 제목이 없는 것이다 (D-89, D-110)
    static func isTitleValid(_ title: String) -> Bool {
        !normalizeTitle(title).isEmpty
    }

    /// 종료가 시작보다 이르면 안 된다. 같으면 된다 (FR-CAL-02 AC3)
    static func isEndValid(_ timing: EventTiming) -> Bool {
        switch timing {
        case .allDay(let start, let end): end >= start
        case .timed(let start, let end): end >= start
        }
    }

    /// 수정·삭제할 수 있는지: 작성자이거나 '함께' 일정 (FR-CAL-03 AC1·AC2, D-52)
    static func canEdit(_ event: Event, myId: String) -> Bool {
        event.authorId == myId || event.isTogether
    }

    /// 대상(나·함께)은 작성자만 바꾼다 (FR-CAL-03 AC4, D-52)
    static func canChangeTarget(_ event: Event, myId: String) -> Bool {
        event.authorId == myId
    }

    /// 새 일정의 기본 시각 (D-114, Q-17 기본값): 다음 정시부터 1시간. 다음 정시가 다음 날이면 23:00, 종료가 다음 날로 넘어가면 23:59
    static func defaultTimes(currentHour: Int) -> (start: (hour: Int, minute: Int), end: (hour: Int, minute: Int)) {
        let startHour = min(currentHour + 1, 23)
        let end = startHour >= 23 ? (hour: 23, minute: 59) : (hour: startHour + 1, minute: 0)
        return ((startHour, 0), end)
    }

    /// 날짜와 시각을 `timeZone`의 일시로 (작성 화면의 시작·종료)
    static func date(_ day: LocalDate, hour: Int, minute: Int, in timeZone: TimeZone) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: hour, minute: minute)) ?? Date(timeIntervalSince1970: 0)
    }

    /// 고를 수 있는 날짜 (1950-01-01 ~ 2050-12-31, D-74)
    static func isSelectable(_ day: LocalDate) -> Bool {
        CalendarMonth.containing(day).isInSupportedRange
    }
}
