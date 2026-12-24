import CoreDesignSystem
import Domain
import Foundation
import Testing
@testable import FeatureCalendar

private let seoul = TimeZone(identifier: "Asia/Seoul")!
private let now = Date(timeIntervalSince1970: 1_791_784_800)

private func me(couple: Bool) -> Me {
    Me(
        id: "me", accountType: .member, nickname: "주코", timeZone: "Asia/Seoul", providers: [.google], hasProfileImage: false, profileImageVersion: nil,
        createdAt: Date(timeIntervalSince1970: 0),
        space: MeSpace(
            id: "s", type: couple ? .couple : .personal, myColor: "pick-orange",
            partner: couple ? MePartner(id: "partner", nickname: "민지", color: "pick-blue", hasProfileImage: false, profileImageVersion: nil) : nil,
            togetherColor: couple ? "pick-purple" : nil, startDate: nil, linkedAt: nil, importPending: false, importCounts: nil
        )
    )
}

@MainActor
private func make(_ tutorial: FakeTutorialRepository, appear: Bool = true) -> CalendarStore {
    let store = CalendarStore(me: FakeMeRepository(me: me(couple: true)), events: FakeEventRepository(), anniversaries: FakeAnniversaryRepository(), notifications: FakeNotificationRepository(), couple: FakeCoupleRepository(), tutorial: tutorial, clock: FixedClock(now), timeZone: { seoul })
    if appear { store.send(.appeared) }
    return store
}

@MainActor
@Suite("캘린더 튜토리얼 (FR-CAL-06)")
struct CalendarTutorialTests {
    @Test("FR-CAL-06 AC1 이 기기에서 처음이면 캘린더에 들어올 때 1단계부터 뜬다")
    func firstTime() {
        let store = make(FakeTutorialRepository(firstTime: true))
        #expect(store.state.tutorialStep == 1)
    }

    @Test("FR-CAL-06 AC4 한 번 본 기기에서는 뜨지 않고 다시 들어와도 뜨지 않는다")
    func once() {
        let tutorial = FakeTutorialRepository(firstTime: true)
        let store = make(tutorial)
        store.send(.tutorialSkip)
        store.send(.disappeared)
        store.send(.appeared)
        #expect(store.state.tutorialStep == nil)
        #expect(make(FakeTutorialRepository()).state.tutorialStep == nil)
    }

    @Test("FR-CAL-06 AC1 캘린더가 가려져 있으면 기다렸다가 보일 때 뜬다")
    func blocked() {
        let tutorial = FakeTutorialRepository(firstTime: true)
        let store = make(tutorial, appear: false)
        #expect(store.state.tutorialStep == nil)
        #expect(tutorial.asked.withLock { $0 } == 0)
        store.send(.appeared)
        #expect(store.state.tutorialStep == 1)
    }

    @Test("FR-CAL-06 AC1 캘린더 시트가 떠 있으면 뜨지 않는다")
    func waitsForSheet() {
        let tutorial = FakeTutorialRepository(firstTime: true)
        let store = make(tutorial, appear: false)
        store.send(.tapMonthTitle)
        store.send(.appeared)
        #expect(store.state.tutorialStep == nil)
        store.send(.dismissMonthPicker)
        store.send(.disappeared)
        store.send(.appeared)
        #expect(store.state.tutorialStep == 1)
    }

    @Test("FR-CAL-06 AC3 누르면 다음 단계, 5단계에서 닫힌다")
    func next() {
        let store = make(FakeTutorialRepository(firstTime: true))
        for step in 2...5 {
            store.send(.tutorialNext)
            #expect(store.state.tutorialStep == step)
        }
        store.send(.tutorialNext)
        #expect(store.state.tutorialStep == nil)
    }

    @Test("FR-CAL-06 AC3 건너뛰기는 바로 닫는다")
    func skip() {
        let store = make(FakeTutorialRepository(firstTime: true))
        store.send(.tutorialNext)
        store.send(.tutorialSkip)
        #expect(store.state.tutorialStep == nil)
    }

    @Test("FR-SET-02 AC5 D-169 다시 보기는 본 기록과 상관없이 1단계부터")
    func replay() {
        let store = make(FakeTutorialRepository(), appear: false)
        store.send(.showTutorial)
        #expect(store.state.tutorialStep == nil)
        store.send(.appeared)
        #expect(store.state.tutorialStep == 1)
    }

    @Test("FR-CAL-06 AC2 단계별 대상과 문구")
    func steps() {
        #expect(CalendarTutorialTarget.step(1, isSolo: false).id == CalendarTutorialTarget.calendar)
        #expect(CalendarTutorialTarget.step(1, isSolo: false).text == "옆으로 쓸면 다른 달로 가고, 아래로 쓸어 내리면 달력을 크게 볼 수 있어요.")
        #expect(CalendarTutorialTarget.step(2, isSolo: false).text == "여기를 누르면 일정을 추가할 수 있어요.")
        #expect(CalendarTutorialTarget.step(2, isSolo: false).shape == .rounded(DuriseoRadius.fab))
        #expect(CalendarTutorialTarget.step(3, isSolo: false).text == "함께한 날과 기념일은 여기서 볼 수 있어요.")
        #expect(CalendarTutorialTarget.step(4, isSolo: false).id == nil)
        #expect(CalendarTutorialTarget.step(4, isSolo: false).text == "메모는 여기서 모아 볼 수 있어요.")
        #expect(CalendarTutorialTarget.step(5, isSolo: false).id == CalendarTutorialTarget.menu)
        #expect(CalendarTutorialTarget.step(5, isSolo: false).text == "프로필과 알림 설정은 전체 메뉴에서 바꿀 수 있어요.")
    }

    @Test("FR-CAL-06 AC2 개인 공간의 3단계 문구")
    func soloText() {
        #expect(CalendarTutorialTarget.step(3, isSolo: true).text == "기념일은 여기서 볼 수 있어요.")
    }
}
