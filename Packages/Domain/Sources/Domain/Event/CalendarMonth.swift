import Foundation

/// 달력의 한 달 (연·월). 캘린더는 1950년 1월 ~ 2050년 12월만 보여 준다 (FR-CAL-01 AC6, D-74)
public struct CalendarMonth: Hashable, Comparable, Sendable, CustomStringConvertible {
    public let year: Int
    public let month: Int

    public init?(year: Int, month: Int) {
        guard (1...9999).contains(year), (1...12).contains(month) else { return nil }
        self.year = year
        self.month = month
    }

    private init(unchecked year: Int, _ month: Int) {
        self.year = year
        self.month = month
    }

    public static func containing(_ date: LocalDate) -> CalendarMonth {
        CalendarMonth(unchecked: date.year, date.month)
    }

    public static let minimum = CalendarMonth(unchecked: 1950, 1)
    public static let maximum = CalendarMonth(unchecked: 2050, 12)

    public static func < (lhs: CalendarMonth, rhs: CalendarMonth) -> Bool {
        (lhs.year, lhs.month) < (rhs.year, rhs.month)
    }

    public var description: String { "\(year)-\(month)" }

    public var isInSupportedRange: Bool { self >= .minimum && self <= .maximum }

    /// 범위 안으로 당긴다
    public func clamped() -> CalendarMonth {
        min(max(self, .minimum), .maximum)
    }

    /// `count`달 뒤(음수면 앞). 범위 검사는 하지 않는다
    public func adding(months count: Int) -> CalendarMonth {
        let index = year * 12 + (month - 1) + count
        return CalendarMonth(unchecked: index / 12, index % 12 + 1)
    }

    /// 이전 달. 1950년 1월이면 nil
    public var previous: CalendarMonth? {
        let value = adding(months: -1)
        return value.isInSupportedRange ? value : nil
    }

    /// 다음 달. 2050년 12월이면 nil
    public var next: CalendarMonth? {
        let value = adding(months: 1)
        return value.isInSupportedRange ? value : nil
    }

    public var numberOfDays: Int { LocalDate.numberOfDays(year: year, month: month) }
    public var firstDay: LocalDate { LocalDate(year: year, month: month, day: 1)! }
    public var lastDay: LocalDate { LocalDate(year: year, month: month, day: numberOfDays)! }

    /// 이 달의 같은 날짜, 없으면 말일 (D-166: 달을 넘겨도 선택한 날을 유지)
    public func day(keeping day: Int) -> LocalDate {
        LocalDate(year: year, month: month, day: min(max(day, 1), numberOfDays))!
    }

    /// 달력 칸: 1일이 든 주의 일요일부터 말일이 든 주의 토요일까지 (주 단위, 앞뒤는 이웃 달 날짜)
    public var gridDays: [LocalDate] {
        let leading = LocalDate.firstWeekday(year: year, month: month)
        let start = firstDay.adding(days: -leading)
        let cells = Int((Double(leading + numberOfDays) / 7).rounded(.up)) * 7
        return (0..<cells).map { start.adding(days: $0) }
    }
}

public extension LocalDate {
    /// 1970-01-01부터 센 날 수로 만든다 (Howard Hinnant의 civil_from_days)
    init(daysSince1970 days: Int) {
        let z = days + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let day = doy - (153 * mp + 2) / 5 + 1
        let month = mp < 10 ? mp + 3 : mp - 9
        let year = yoe + era * 400 + (month <= 2 ? 1 : 0)
        self = LocalDate(year: year, month: month, day: day) ?? .minimum
    }

    func adding(days count: Int) -> LocalDate {
        LocalDate(daysSince1970: daysSince1970 + count)
    }

    /// 요일. 일요일 0 ~ 토요일 6
    var weekday: Int {
        ((daysSince1970 % 7) + 7 + 4) % 7
    }
}
