import Foundation
import Testing
@testable import Domain

private func day(_ y: Int, _ m: Int, _ d: Int) -> LocalDate { LocalDate(year: y, month: m, day: d)! }

@Suite("기념일 규칙 (FR-ANNIV)")
struct AnniversaryRulesTests {
    @Test("FR-ANNIV-02 AC6 D-117 카드의 D+N은 기념일 날짜 빼기 처음 만난 날 더하기 1")
    func dayNumber() {
        #expect(AnniversaryRules.dayNumber(of: day(2026, 1, 1), startDate: day(2026, 1, 1)) == 1)
        #expect(AnniversaryRules.dayNumber(of: day(2026, 4, 10), startDate: day(2026, 1, 1)) == 100)
        #expect(AnniversaryRules.dayNumber(of: day(2027, 1, 1), startDate: day(2026, 1, 1)) == 366)
    }

    @Test("FR-ANNIV-04 AC1 30일 이내는 강조한다")
    func near() {
        #expect(AnniversaryRules.isNear(0))
        #expect(AnniversaryRules.isNear(30))
        #expect(!AnniversaryRules.isNear(31))
    }

    @Test("FR-ANNIV-03 AC2 FR-ANNIV-02 AC3 직접 기념일은 작성자만, 자동은 아무도 고치지 못한다")
    func canEdit() {
        let mine = AnniversaryOccurrence(anniversaryId: "a", kind: .custom, name: "생일", date: day(2026, 11, 20), daysLeft: 3, repeatsYearly: true, authorId: "me")
        let partner = AnniversaryOccurrence(anniversaryId: "b", kind: .custom, name: "여행", date: day(2026, 12, 5), daysLeft: 3, repeatsYearly: true, authorId: "p")
        let auto = AnniversaryOccurrence(anniversaryId: nil, kind: .auto, name: "200일", date: day(2026, 10, 23), daysLeft: 3, repeatsYearly: false, authorId: nil)
        #expect(AnniversaryRules.canEdit(mine, myId: "me"))
        #expect(!AnniversaryRules.canEdit(partner, myId: "me"))
        #expect(!AnniversaryRules.canEdit(auto, myId: "me"))
    }

    @Test("API AnniversaryOccurrence를 읽는다")
    func decode() throws {
        let json = #"{"anniversaryId":null,"kind":"AUTO","name":"100일","date":"2026-04-10","daysLeft":-3,"repeatsYearly":false,"authorId":null}"#
        let value = try JSONDecoder().decode(AnniversaryOccurrence.self, from: Data(json.utf8))
        #expect(value.isAuto)
        #expect(value.date == day(2026, 4, 10))
        #expect(value.daysLeft == -3)
    }
}

@Suite("직접 기념일 작성 규칙 (FR-ANNIV-03, D-104, D-122)")
struct AnniversaryEditRulesTests {
    @Test("D-104 이름은 앞뒤 공백을 지우고 공백만 있으면 없는 것이다")
    func name() {
        #expect(AnniversaryRules.normalizeName("  처음 여행  ") == "처음 여행")
        #expect(!AnniversaryRules.isNameValid("   "))
        #expect(AnniversaryRules.isNameValid(" 가 "))
    }

    @Test("D-122 이름은 30 코드 포인트에서 더 입력되지 않는다")
    func maxLength() {
        let long = String(repeating: "가", count: 35)
        #expect(AnniversaryRules.nameLength(AnniversaryRules.limitName(long)) == 30)
        #expect(AnniversaryRules.limitName("짧은 이름") == "짧은 이름")
    }

    @Test("D-156 바꾼 것이 없으면 비어 있다")
    func emptyPatch() {
        #expect(AnniversaryPatch().isEmpty)
        #expect(!AnniversaryPatch(repeatsYearly: false).isEmpty)
    }
}
