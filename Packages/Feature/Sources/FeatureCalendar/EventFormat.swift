import Domain
import Foundation

/// 일정 화면의 날짜·시각·선택지 문구 (D-113, SCREENS SCR-CAL-02·03)
enum EventFormat {
    static func weekday(_ index: Int) -> String {
        Bundle.module.localizedString(forKey: "weekday.\(index)", value: nil, table: nil)
    }

    /// "10월 12일 (월)" (연도 없음, 보드 그대로)
    static func date(_ day: LocalDate) -> String {
        String(localized: "event.date \(String(day.month)) \(String(day.day)) \(weekday(day.weekday))", bundle: .module)
    }

    /// "오후 7:30" (오전·오후 12시간제, D-113)
    static func time(hour: Int, minute: Int) -> String {
        let hour12 = hour % 12 == 0 ? 12 : hour % 12
        let minuteText = String(format: "%02d", minute)
        return hour < 12
            ? String(localized: "event.time.am \(String(hour12)) \(minuteText)", bundle: .module)
            : String(localized: "event.time.pm \(String(hour12)) \(minuteText)", bundle: .module)
    }

    static func dateTime(_ day: LocalDate, hour: Int, minute: Int) -> String {
        String(localized: "event.dateTime \(date(day)) \(time(hour: hour, minute: minute))", bundle: .module)
    }

    /// 상세의 시작 줄·종료 줄: 종일은 날짜만, 시간 일정은 날짜와 시각 (D-64, `timeZone`은 기기 시간대)
    static func lines(of event: Event, in timeZone: TimeZone) -> (start: String, end: String) {
        switch event.timing {
        case .allDay(let start, let end):
            return (date(start), date(end))
        case .timed(let start, let end):
            return (line(start, in: timeZone), line(end, in: timeZone))
        }
    }

    private static func line(_ instant: Date, in timeZone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.hour, .minute], from: instant)
        return dateTime(LocalDate.on(instant, in: timeZone), hour: parts.hour ?? 0, minute: parts.minute ?? 0)
    }

    static func target(_ target: EventTarget) -> String {
        switch target {
        case .me: String(localized: "event.target.me", bundle: .module)
        case .partner: String(localized: "event.target.partner", bundle: .module)
        case .together: String(localized: "event.target.together", bundle: .module)
        }
    }

    /// 내 알림 선택지 문구. nil은 "없음"
    static func reminder(_ option: ReminderOption?) -> String {
        switch option {
        case nil: String(localized: "reminder.none", bundle: .module)
        case .atTime: String(localized: "reminder.atTime", bundle: .module)
        case .min10: String(localized: "reminder.min10", bundle: .module)
        case .hour1: String(localized: "reminder.hour1", bundle: .module)
        case .day1: String(localized: "reminder.day1", bundle: .module)
        case .allDay9AM: String(localized: "reminder.allDay9AM", bundle: .module)
        case .allDayPrev9AM: String(localized: "reminder.allDayPrev9AM", bundle: .module)
        }
    }

    /// 시트·상세의 칩 순서: "없음" 다음 종류별 선택지 (FR-CAL-05 AC1·AC2)
    static func reminderChoices(isAllDay: Bool) -> [ReminderOption?] {
        [nil] + ReminderOption.options(isAllDay: isAllDay).map { Optional($0) }
    }
}
