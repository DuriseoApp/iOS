import Foundation
import Testing
@testable import Domain

@Suite("LocalDate (NFR-TIME-01, API.md 1장)")
struct LocalDateTests {
    @Test("NFR-TIME-01 LocalDate는 YYYY-MM-DD를 읽고 쓴다")
    func readWrite() throws {
        let date = try #require(LocalDate(isoString: "2026-02-03"))
        #expect(date.year == 2026 && date.month == 2 && date.day == 3)
        #expect(date.isoString == "2026-02-03")
    }

    @Test("NFR-TIME-01 잘못된 날짜와 형식은 읽지 않는다", arguments: ["2026-02-30", "2025-02-29", "2026-2-03", "2026/02/03", "20260203", "2026-02-03T00:00:00Z", ""])
    func invalid(text: String) {
        #expect(LocalDate(isoString: text) == nil)
    }

    @Test("NFR-TIME-01 윤년의 2월 29일은 읽는다")
    func leapDay() {
        #expect(LocalDate(isoString: "2024-02-29") != nil)
        #expect(LocalDate(isoString: "2000-02-29") != nil)
        #expect(LocalDate(isoString: "1900-02-29") == nil)
    }

    @Test("FR-CAL-01 AC6 날짜 범위는 1950-01-01부터 2050-12-31까지다")
    func supportedRange() throws {
        #expect(LocalDate.minimum.isoString == "1950-01-01")
        #expect(LocalDate.maximum.isoString == "2050-12-31")
        #expect(try #require(LocalDate(isoString: "1949-12-31")).isInSupportedRange == false)
        #expect(try #require(LocalDate(isoString: "2051-01-01")).isInSupportedRange == false)
        #expect(try #require(LocalDate(isoString: "2026-12-12")).isInSupportedRange)
    }

    @Test("NFR-TIME-01 날짜는 앞뒤를 비교한다")
    func ordering() throws {
        let a = try #require(LocalDate(isoString: "2026-01-31"))
        let b = try #require(LocalDate(isoString: "2026-02-01"))
        #expect(a < b)
    }

    @Test("API 1장 날짜는 JSON 문자열로 읽고 쓴다")
    func codable() throws {
        struct Box: Codable, Equatable { let date: LocalDate }
        let json = Data(#"{"date":"2026-10-17"}"#.utf8)
        let box = try JSONDecoder().decode(Box.self, from: json)
        #expect(box.date.isoString == "2026-10-17")
        let encoded = try JSONEncoder().encode(box)
        #expect(String(decoding: encoded, as: UTF8.self) == #"{"date":"2026-10-17"}"#)
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(Box.self, from: Data(#"{"date":"2026-13-01"}"#.utf8))
        }
    }
}
