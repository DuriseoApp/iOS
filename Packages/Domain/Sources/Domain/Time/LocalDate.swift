import Foundation

/// 시간대 없는 날짜(연·월·일). 종일 일정, 기념일, 처음 만난 날에 쓴다 (NFR-TIME-01).
/// API의 날짜 형식 `YYYY-MM-DD`(API.md 1장)로 읽고 쓴다. Android의 `java.time.LocalDate` 자리다.
public struct LocalDate: Hashable, Comparable, Sendable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    /// 달력에 없는 날짜(2월 30일 등)면 nil
    public init?(year: Int, month: Int, day: Int) {
        guard (1...9999).contains(year), (1...12).contains(month),
              (1...LocalDate.daysIn(month: month, year: year)).contains(day) else { return nil }
        self.year = year
        self.month = month
        self.day = day
    }

    /// `YYYY-MM-DD`만 읽는다. 그 밖의 형식이나 없는 날짜면 nil
    public init?(isoString: String) {
        let parts = isoString.split(separator: "-", omittingEmptySubsequences: false)
        guard isoString.count == 10, parts.count == 3,
              parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              parts.allSatisfy({ $0.allSatisfy(\.isASCII) && $0.allSatisfy(\.isNumber) }),
              let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]) else { return nil }
        self.init(year: y, month: m, day: d)
    }

    /// `YYYY-MM-DD`
    public var isoString: String {
        let y = String(year).leftPadded(to: 4)
        let m = String(month).leftPadded(to: 2)
        let d = String(day).leftPadded(to: 2)
        return "\(y)-\(m)-\(d)"
    }

    public var description: String { isoString }

    public static func < (lhs: LocalDate, rhs: LocalDate) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    /// 날짜 범위의 시작 1950-01-01 (FR-CAL-01 AC6, D-74)
    public static let minimum = LocalDate(unchecked: 1950, 1, 1)
    /// 날짜 범위의 끝 2050-12-31 (FR-CAL-01 AC6, D-74)
    public static let maximum = LocalDate(unchecked: 2050, 12, 31)

    /// 1950-01-01 ~ 2050-12-31 안인지
    public var isInSupportedRange: Bool { self >= .minimum && self <= .maximum }

    private init(unchecked year: Int, _ month: Int, _ day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    static func daysIn(month: Int, year: Int) -> Int {
        switch month {
        case 2: return isLeap(year) ? 29 : 28
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }

    static func isLeap(_ year: Int) -> Bool {
        (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
    }
}

extension LocalDate: Codable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)
        guard let date = LocalDate(isoString: text) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "YYYY-MM-DD 형식이 아니에요: \(text)")
        }
        self = date
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(isoString)
    }
}

private extension String {
    func leftPadded(to length: Int) -> String {
        count >= length ? self : String(repeating: "0", count: length - count) + self
    }
}
