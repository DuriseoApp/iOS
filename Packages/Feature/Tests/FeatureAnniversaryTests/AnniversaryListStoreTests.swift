import CoreDesignSystem
import Domain
import Foundation
import Testing
@testable import FeatureAnniversary

private let seoul = TimeZone(identifier: "Asia/Seoul")!
/// 서울 2026-10-12 15:00
private let now = Date(timeIntervalSince1970: 1_791_784_800)
private func day(_ y: Int, _ m: Int, _ d: Int) -> LocalDate { LocalDate(year: y, month: m, day: d)! }

private func me(couple: Bool = true, startDate: LocalDate? = day(2026, 4, 7)) -> Me {
    Me(
        id: "me", accountType: .member, nickname: "주코", timeZone: "Asia/Seoul", providers: [.google], hasProfileImage: false, profileImageVersion: nil,
        createdAt: Date(timeIntervalSince1970: 0),
        space: MeSpace(
            id: "s", type: couple ? .couple : .personal, myColor: "pick-orange",
            partner: couple ? MePartner(id: "partner", nickname: "민지", color: "pick-blue", hasProfileImage: false, profileImageVersion: nil) : nil,
            togetherColor: couple ? "pick-purple" : nil, startDate: couple ? startDate : nil, linkedAt: nil, importPending: false, importCounts: nil
        )
    )
}

private func auto(_ name: String, days: Int = 11) -> AnniversaryOccurrence {
    AnniversaryOccurrence(anniversaryId: nil, kind: .auto, name: name, date: day(2026, 10, 23), daysLeft: days, repeatsYearly: false, authorId: nil)
}

private func custom(_ name: String, by author: String = "me", yearly: Bool = true) -> AnniversaryOccurrence {
    AnniversaryOccurrence(anniversaryId: name, kind: .custom, name: name, date: day(2026, 11, 20), daysLeft: 39, repeatsYearly: yearly, authorId: author)
}

@MainActor
private func settle() async {
    for _ in 0..<20 { await Task.yield() }
}

@MainActor
private func make(_ me: Me = me(), anniversaries: FakeAnniversaryRepository = FakeAnniversaryRepository(), couple: FakeCoupleRepository = FakeCoupleRepository(), meRepository: FakeMeRepository? = nil) async -> AnniversaryListStore {
    let store = AnniversaryListStore(me: meRepository ?? FakeMeRepository(me: me), anniversaries: anniversaries, couple: couple, clock: FixedClock(now), timeZone: seoul)
    store.send(.appeared)
    await settle()
    await store.waitForTasks()
    return store
}

@MainActor
@Suite("기념일 목록 (SCR-ANNIV-01)")
struct AnniversaryListStoreTests {
    @Test("FR-ANNIV-01 AC1 커플이고 처음 만난 날이 있으면 함께한 날 카드에 D+N")
    func together() async {
        let store = await make()
        #expect(store.state.showsTogether)
        #expect(!store.state.showsNoStartDate)
        #expect(store.state.daysTogether == 189)
    }

    @Test("FR-ANNIV-01 AC2 FR-ANNIV-04 AC2 개인 공간에는 함께한 날 카드와 안내 카드가 없다")
    func solo() async {
        let store = await make(me(couple: false))
        #expect(!store.state.showsTogether)
        #expect(!store.state.showsNoStartDate)
        #expect(store.state.daysTogether == nil)
    }

    @Test("FR-ANNIV-04 AC2 기념일이 없으면 불러온 뒤 빈 화면")
    func soloEmpty() async {
        let store = await make(me(couple: false))
        #expect(store.state.isEmpty)
    }

    @Test("FR-ANNIV-04 AC1 들어오면 다가오는·지난 기념일을 첫 페이지부터 다시 받는다")
    func refresh() async {
        let anniversaries = FakeAnniversaryRepository(upcoming: [auto("200일")])
        let store = await make(anniversaries: anniversaries)
        #expect(anniversaries.calls == ["upcoming", "past"])
        #expect(store.state.upcoming.items.map(\.name) == ["200일"])
        #expect(!store.state.isEmpty)
    }

    @Test("FR-ANNIV-04 AC1 목록 끝에서 다음 페이지를 받고 없으면 요청하지 않는다")
    func loadMore() async {
        let anniversaries = FakeAnniversaryRepository(upcoming: [auto("200일")], hasMore: true)
        let store = await make(anniversaries: anniversaries)
        store.send(.reachedUpcomingEnd)
        await store.waitForTasks()
        #expect(anniversaries.calls.last == "upcoming more")
        let none = FakeAnniversaryRepository(upcoming: [auto("200일")])
        let other = await make(anniversaries: none)
        other.send(.reachedUpcomingEnd)
        await other.waitForTasks()
        #expect(!none.calls.contains("upcoming more"))
    }

    @Test("FR-ANNIV-02 AC3 FR-ANNIV-03 AC2 자동 기념일과 상대가 만든 기념일은 고칠 수 없고 내 것만 고친다")
    func onlyMine() async {
        let store = await make()
        #expect(!store.state.canEdit(auto("200일")))
        #expect(!store.state.canEdit(custom("여행", by: "partner")))
        #expect(store.state.canEdit(custom("생일")))
        #expect(store.state.target(of: custom("여행", by: "partner")) == .partner)
        #expect(store.state.target(of: auto("200일")) == nil)
    }

    @Test("FR-ANNIV-04 AC1 30일 이내는 강조하고 오늘은 D-day")
    func badge() {
        #expect(AnniversaryRules.isNear(11))
        #expect(!AnniversaryRules.isNear(39))
    }

    @Test("D-157 보조 줄 문구")
    func meta() {
        #expect(AnniversaryListScreen.metaText(target: nil, repeatsYearly: false) == "자동 기념일")
        #expect(AnniversaryListScreen.metaText(target: .me, repeatsYearly: true) == "내가 만든 기념일 · 매년")
        #expect(AnniversaryListScreen.metaText(target: .partner, repeatsYearly: false) == "상대가 만든 기념일")
    }

    @Test("FR-ANNIV-04 AC3 D-71 지난 기념일은 접혀 있고 0개면 행이 없다")
    func pastToggle() async {
        let past = PastAnniversaries(items: [PastAnniversary(anniversaryId: "p", name: "영화", date: day(2026, 6, 14), authorId: "me")], totalCount: 1, hasMore: false)
        let store = await make(anniversaries: FakeAnniversaryRepository(upcoming: [auto("200일")], past: past))
        #expect(store.state.showsPast)
        #expect(!store.state.isPastOpen)
        store.send(.togglePast)
        #expect(store.state.isPastOpen)
        #expect(store.state.isMine(past.items[0]))
        let none = await make()
        #expect(!none.state.showsPast)
    }

    @Test("FR-ANNIV-04 AC4 처음 만난 날이 없는 커플은 안내 카드를 보이고 저장하면 PATCH space")
    func noStartDate() async {
        let couple = FakeCoupleRepository()
        let store = await make(me(startDate: nil), couple: couple)
        #expect(store.state.showsNoStartDate)
        #expect(!store.state.showsTogether)
        store.send(.tapStartDate)
        #expect(store.state.isStartDatePickerOpen)
        store.send(.startDateSaved(day(2026, 4, 7)))
        await store.waitForTasks()
        #expect(couple.calls == ["startDate 2026-04-07"])
        #expect(!store.state.isStartDatePickerOpen)
    }

    @Test("NFR-OFF-02 처음 만난 날 저장이 오프라인이면 안내하고 시트를 둔다")
    func saveStartDateOffline() async {
        let couple = FakeCoupleRepository()
        couple.fail("startDate", with: .offline)
        let store = await make(me(startDate: nil), couple: couple)
        store.send(.tapStartDate)
        store.send(.startDateSaved(day(2026, 4, 7)))
        await store.waitForTasks()
        #expect(store.state.snackbar?.text == "인터넷 연결이 필요해요")
        #expect(store.state.isStartDatePickerOpen)
    }

    @Test("FR-ANNIV-02 AC3 처음 만난 날이 바뀌면 목록을 다시 받는다")
    func startDateReloads() async {
        let anniversaries = FakeAnniversaryRepository()
        let meRepository = FakeMeRepository(me: me(startDate: nil))
        let store = await make(anniversaries: anniversaries, meRepository: meRepository)
        meRepository.emit(me(startDate: day(2026, 4, 7)))
        await settle()
        await store.waitForTasks()
        #expect(anniversaries.calls == ["upcoming", "past", "upcoming", "past"])
    }

    @Test("D-112 불러오기에 실패해도 안내하지 않는다")
    func refreshSilent() async {
        let anniversaries = FakeAnniversaryRepository()
        anniversaries.lock.withLock { $0.error = .offline }
        let store = await make(anniversaries: anniversaries)
        #expect(store.state.snackbar == nil)
    }

    @Test("SCR-ANNIV-01 뒤로 가기는 닫는다")
    func back() async {
        let store = await make()
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapBack)
        #expect(await effects.next() == .close)
    }

    @Test("SCR-ANNIV-01 처음 만난 날 표기")
    func fullDate() {
        #expect(AnniversaryListScreen.fullDate(day(2026, 4, 7)) == "2026년 4월 7일 (화)")
    }

    @Test("FR-ANNIV-03 AC1 추가 버튼은 새 기념일 화면을 연다")
    func openNew() async {
        let store = await make()
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapAdd)
        #expect(await effects.next() == .openNew)
    }

    @Test("FR-ANNIV-03 AC2 D-156 내가 만든 직접 기념일은 누른 항목의 발생일로 수정 화면을 연다")
    func openEdit() async {
        let store = await make()
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapItem(custom("생일")))
        #expect(await effects.next() == .openEdit(AnniversaryEditTarget(id: "생일", name: "생일", date: day(2026, 11, 20), repeatsYearly: true)))
    }

    @Test("FR-ANNIV-04 AC3 D-71 지난 기념일의 내 항목은 1회성으로 수정 화면을 연다")
    func openPast() async {
        let store = await make()
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapPastItem(PastAnniversary(anniversaryId: "p", name: "영화", date: day(2026, 6, 14), authorId: "partner")))
        store.send(.tapPastItem(PastAnniversary(anniversaryId: "p2", name: "여행", date: day(2026, 6, 1), authorId: "me")))
        #expect(await effects.next() == .openEdit(AnniversaryEditTarget(id: "p2", name: "여행", date: day(2026, 6, 1), repeatsYearly: false)))
    }

    @Test("FR-ANNIV-02 AC3 FR-ANNIV-03 AC2 자동·상대 기념일은 열지 않는다")
    func partnerNotOpen() async {
        let store = await make()
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapItem(auto("200일")))
        store.send(.tapItem(custom("여행", by: "partner")))
        store.send(.tapBack)
        #expect(await effects.next() == .close)
    }

    @Test("D-121 위 화면이 남긴 문구를 안내한다")
    func showMessage() async {
        let store = await make()
        store.send(.showMessage("문제가 생겼어요"))
        #expect(store.state.snackbar?.text == "문제가 생겼어요")
    }
}
