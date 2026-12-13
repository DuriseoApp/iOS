import Foundation
import Testing
@testable import Domain

@Suite("날짜 계산과 처음 만난 날 규칙 (FR-COUPLE-04 AC3, D-74, D-116)")
struct StartDateRulesTests {
    private let today = LocalDate(year: 2026, month: 4, day: 20)!

    @Test("FR-COUPLE-04 AC3 오늘보다 뒤 날짜는 고를 수 없다")
    func future() {
        #expect(StartDateRules.isSelectable(today, today: today))
        #expect(!StartDateRules.isSelectable(LocalDate(year: 2026, month: 4, day: 21)!, today: today))
    }

    @Test("FR-COUPLE-04 AC3 1950년 1월 1일보다 앞 날짜는 고를 수 없다")
    func past() {
        #expect(StartDateRules.isSelectable(LocalDate(year: 1950, month: 1, day: 1)!, today: today))
        #expect(!StartDateRules.isSelectable(LocalDate(year: 1949, month: 12, day: 31)!, today: today))
    }

    @Test("design-system 연도·월 선택 처음 만난 날은 올해 이번 달 뒤 달이 꺼진다")
    func months() {
        #expect(StartDateRules.isMonthSelectable(year: 2026, month: 4, today: today))
        #expect(!StartDateRules.isMonthSelectable(year: 2026, month: 5, today: today))
        #expect(StartDateRules.isMonthSelectable(year: 1950, month: 1, today: today))
        #expect(!StartDateRules.isMonthSelectable(year: 1949, month: 12, today: today))
    }

    @Test("D-116 함께한 날은 처음 만난 날이 1일이고 최소 1이다")
    func daysTogether() {
        #expect(StartDateRules.daysTogether(since: today, today: today) == 1)
        #expect(StartDateRules.daysTogether(since: LocalDate(year: 2026, month: 1, day: 1)!, today: today) == 110)
        #expect(StartDateRules.daysTogether(since: LocalDate(year: 2026, month: 5, day: 1)!, today: today) == 1)
    }

    @Test("달력 1일의 요일과 날 수")
    func calendar() {
        // 2026-04-01은 수요일
        #expect(LocalDate.firstWeekday(year: 2026, month: 4) == 3)
        #expect(LocalDate.firstWeekday(year: 1970, month: 1) == 4)
        #expect(LocalDate.firstWeekday(year: 1950, month: 1) == 0)
        #expect(LocalDate.numberOfDays(year: 2024, month: 2) == 29)
        #expect(LocalDate(year: 1970, month: 1, day: 2)!.daysSince1970 == 1)
        #expect(LocalDate(year: 1969, month: 12, day: 31)!.daysSince1970 == -1)
    }

    @Test("NFR-TIME-01 오늘은 기기 시간대의 날짜다")
    func deviceToday() {
        // 2026-10-17T06:30Z는 서울 15:30, 호놀룰루 전날 20:30
        let instant = Date(timeIntervalSince1970: 1_792_218_600)
        #expect(LocalDate.on(instant, in: TimeZone(identifier: "Asia/Seoul")!) == LocalDate(year: 2026, month: 10, day: 17))
        #expect(LocalDate.on(instant, in: TimeZone(identifier: "Pacific/Honolulu")!) == LocalDate(year: 2026, month: 10, day: 16))
    }
}

@Suite("내 정보에 공간 합치기 (API.md 3.2, Android 결정 23)")
struct MeMergeTests {
    private func me(spaceId: String = "c1") -> Me {
        Me(
            id: "u1", accountType: .member, nickname: "주코", timeZone: "Asia/Seoul", providers: [.google], hasProfileImage: false, profileImageVersion: nil,
            createdAt: Date(timeIntervalSince1970: 0),
            space: MeSpace(id: spaceId, type: .couple, myColor: "pick-orange", partner: MePartner(id: "u2", nickname: "민지", color: "pick-blue", hasProfileImage: false, profileImageVersion: nil), togetherColor: "pick-purple", startDate: nil, linkedAt: nil, importPending: true, importCounts: ImportCounts(events: 1, anniversaries: 0, memos: 0))
        )
    }

    private let space = Space(
        id: "c1", type: .couple, togetherColor: "pick-green", startDate: LocalDate(year: 2024, month: 5, day: 1), linkedAt: nil,
        members: [
            SpaceMember(userId: "u2", nickname: "민지", color: "pick-teal", hasProfileImage: false, profileImageVersion: nil),
            SpaceMember(userId: "u1", nickname: "주코", color: "pick-rose", hasProfileImage: false, profileImageVersion: nil),
        ]
    )

    @Test("FR-COUPLE-04 AC1 PATCH space 응답으로 처음 만난 날과 색이 바뀐다")
    func merge() {
        let merged = me().merging(space)
        #expect(merged.space.startDate == LocalDate(year: 2024, month: 5, day: 1))
        #expect(merged.space.myColor == "pick-rose")
        #expect(merged.space.partner?.color == "pick-teal")
        #expect(merged.space.togetherColor == "pick-green")
        #expect(merged.space.importPending)
    }

    @Test("공간이 다르면 합치지 않는다")
    func otherSpace() {
        #expect(me(spaceId: "c9").merging(space) == me(spaceId: "c9"))
    }

    @Test("FR-COUPLE-03 가져오기를 정하면 대기와 개수를 지운다")
    func importDecided() {
        let decided = me().withImportDecided()
        #expect(!decided.space.importPending)
        #expect(decided.space.importCounts == nil)
    }
}
