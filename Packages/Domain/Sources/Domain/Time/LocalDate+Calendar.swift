import Foundation

/// 달력 계산 (처음 만난 날 시트, D+N). 그레고리력만 쓴다
public extension LocalDate {
    /// 그 시각이 `timeZone`에서 어느 날짜인지 (기기 시간대 기준 "오늘", NFR-TIME-01)
    static func on(_ date: Date, in timeZone: TimeZone = .current) -> LocalDate {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return LocalDate(year: parts.year ?? 1970, month: parts.month ?? 1, day: parts.day ?? 1) ?? LocalDate.minimum
    }

    /// 그 달의 날 수
    static func numberOfDays(year: Int, month: Int) -> Int {
        daysIn(month: month, year: year)
    }

    /// 1일의 요일. 일요일 0 ~ 토요일 6
    static func firstWeekday(year: Int, month: Int) -> Int {
        // Zeller 대신 일수 계산: 1970-01-01은 목요일(4)
        let days = LocalDate(year: year, month: month, day: 1)!.daysSince1970
        return ((days % 7) + 7 + 4) % 7
    }

    /// `other`부터 이 날까지 며칠인지 (같은 날이면 0)
    func days(since other: LocalDate) -> Int {
        daysSince1970 - other.daysSince1970
    }

    /// 1970-01-01부터 센 날 수 (앞이면 음수)
    var daysSince1970: Int {
        // Howard Hinnant의 days_from_civil
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let mp = (month + 9) % 12
        let doy = (153 * mp + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146_097 + doe - 719_468
    }
}

/// 처음 만난 날 규칙 (FR-COUPLE-04 AC3, D-74): 1950-01-01 ~ 오늘
public enum StartDateRules {
    public static func isSelectable(_ date: LocalDate, today: LocalDate) -> Bool {
        date >= .minimum && date <= today
    }

    /// 그 달에 고를 수 있는 날이 하나라도 있는지 (연도·월 선택의 월 칩)
    public static func isMonthSelectable(year: Int, month: Int, today: LocalDate) -> Bool {
        (year, month) >= (LocalDate.minimum.year, LocalDate.minimum.month) && (year, month) <= (today.year, today.month)
    }

    /// 함께한 날 D+N = 오늘 − 처음 만난 날 + 1, 최소 1 (FR-ANNIV-01 AC3, D-116)
    public static func daysTogether(since startDate: LocalDate, today: LocalDate) -> Int {
        max(1, today.days(since: startDate) + 1)
    }
}
