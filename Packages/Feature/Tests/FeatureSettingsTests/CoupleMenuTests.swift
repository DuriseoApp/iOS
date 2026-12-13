import CoreDesignSystem
import Domain
import Foundation
import Testing
@testable import FeatureSettings

private let now = Date(timeIntervalSince1970: 1_792_218_600) // 2026-10-17

@MainActor
private func settle() async {
    for _ in 0..<20 { await Task.yield() }
}

@MainActor
private func makeMenu(_ me: Me?, couple: FakeCoupleRepository = FakeCoupleRepository()) async -> MenuStore {
    let store = MenuStore(auth: FakeAuthRepository(signedIn: true), me: FakeMeRepository(me: me), couple: couple, clock: FixedClock(now))
    store.send(.appeared)
    await settle()
    return store
}

@MainActor
@Suite("전체 메뉴 커플 부분 (SCR-SET-01)")
struct CoupleMenuTests {
    @Test("FR-SET-01 AC1 커플이면 프로필 카드에 함께한 날이 보인다")
    func dday() async {
        let store = await makeMenu(SampleMe.make(guest: false, couple: true, startDate: LocalDate(year: 2026, month: 10, day: 1)))
        #expect(store.state.isCouple)
        #expect(store.state.daysTogether == 17)
    }

    @Test("D-99 처음 만난 날이 없는 커플은 D+N을 숨긴다")
    func noStartDate() async {
        let store = await makeMenu(SampleMe.make(guest: false, couple: true))
        #expect(store.state.daysTogether == nil)
    }

    @Test("FR-SET-01 AC1 상대와 연결하기는 커플 연결 화면으로 간다")
    func connectPartner() async {
        let store = await makeMenu(SampleMe.make(guest: false))
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapConnectPartner)
        #expect(await effects.next() == .openCoupleConnect)
    }

    @Test("FR-AUTH-04 AC2 게스트의 연결 정보는 커플 연결 게스트 화면으로 간다")
    func guestConnection() async {
        let store = await makeMenu(SampleMe.make(guest: true))
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapConnection)
        #expect(await effects.next() == .openCoupleConnect)
    }

    @Test("FR-SET-01 AC1 회원의 연결 정보는 연결 정보 화면으로 간다")
    func memberConnection() async {
        let store = await makeMenu(SampleMe.make(guest: false))
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapConnection)
        #expect(await effects.next() == .openConnectionInfo)
    }

    @Test("FR-COUPLE-04 AC1 처음 만난 날을 저장하면 PATCH space를 보내고 시트를 닫는다")
    func saveStartDate() async {
        let couple = FakeCoupleRepository()
        let store = await makeMenu(SampleMe.make(guest: false, couple: true), couple: couple)
        store.send(.tapEditStartDate)
        #expect(store.state.isStartDatePickerOpen)
        store.send(.startDateSaved(LocalDate(year: 2024, month: 5, day: 1)!))
        await store.waitForTasks()
        #expect(couple.calls == ["startDate 2024-05-01"])
        #expect(!store.state.isStartDatePickerOpen)
    }

    @Test("NFR-OFF-02 오프라인이면 처음 만난 날 저장을 안내하고 시트를 둔다")
    func saveStartDateOffline() async {
        let couple = FakeCoupleRepository()
        couple.fail("startDate", with: .offline)
        let store = await makeMenu(SampleMe.make(guest: false, couple: true), couple: couple)
        store.send(.tapEditStartDate)
        store.send(.startDateSaved(LocalDate(year: 2024, month: 5, day: 1)!))
        await store.waitForTasks()
        #expect(store.state.snackbar?.text == "인터넷 연결이 필요해요")
        #expect(store.state.isStartDatePickerOpen)
    }
}

@MainActor
@Suite("연결 정보 (SCR-SET-01)")
struct ConnectionInfoStoreTests {
    private func make(_ me: Me, couple: FakeCoupleRepository = FakeCoupleRepository()) async -> ConnectionInfoStore {
        let store = ConnectionInfoStore(me: FakeMeRepository(me: me), couple: couple, clock: FixedClock(now))
        store.send(.appeared)
        await settle()
        return store
    }

    @Test("FR-SET-01 연결 정보는 처음 만난 날과 함께한 지를 보여 준다")
    func rows() async {
        let store = await make(SampleMe.make(guest: false, couple: true, startDate: LocalDate(year: 2026, month: 10, day: 1)))
        #expect(store.state.isCouple)
        #expect(store.state.daysTogether == 17)
    }

    @Test("FR-COUPLE-05 AC1 연결 해제 다이얼로그 본문에 상대 이름이 들어간다")
    func dialogCopy() {
        let dialog = ConnectionInfoScreen.unlinkDialog(partnerName: "민지")
        #expect(dialog.title == "연결을 해제할까요?")
        #expect(dialog.message == "민지님과 함께 쓴 캘린더와 메모가 두 사람 화면에서 모두 사라지고, 각자 처음부터 다시 시작해요. 30일 안에 둘이 다시 연결하면 그대로 복구돼요.")
        #expect(dialog.role == .destructive)
    }

    @Test("FR-COUPLE-05 AC1 연결 해제를 확인하면 DELETE couple을 보낸다")
    func unlink() async {
        let couple = FakeCoupleRepository()
        let store = await make(SampleMe.make(guest: false, couple: true), couple: couple)
        store.send(.tapUnlink)
        #expect(store.state.isUnlinkDialogOpen)
        store.send(.confirmUnlink)
        await store.waitForTasks()
        #expect(couple.calls == ["unlink"])
        #expect(!store.state.isUnlinkDialogOpen)
    }

    @Test("FR-COUPLE-05 AC1 취소하면 아무것도 보내지 않는다")
    func cancel() async {
        let couple = FakeCoupleRepository()
        let store = await make(SampleMe.make(guest: false, couple: true), couple: couple)
        store.send(.tapUnlink)
        store.send(.cancelDialog)
        await store.waitForTasks()
        #expect(couple.calls.isEmpty)
    }

    @Test("D-124 오프라인이면 연결 해제 요청이 안내만 하고 연결은 그대로다")
    func unlinkOffline() async {
        let couple = FakeCoupleRepository()
        couple.fail("unlink", with: .offline)
        let store = await make(SampleMe.make(guest: false, couple: true), couple: couple)
        store.send(.confirmUnlink)
        store.send(.tapUnlink)
        store.send(.confirmUnlink)
        await store.waitForTasks()
        #expect(store.state.snackbar?.text == "인터넷 연결이 필요해요")
    }

    @Test("D-97 혼자 사용 중이면 초대코드 만들기와 입력하기로 간다")
    func solo() async {
        let store = await make(SampleMe.make(guest: false))
        var effects = store.effects.makeAsyncIterator()
        #expect(!store.state.isCouple)
        store.send(.tapMakeCode)
        #expect(await effects.next() == .openInviteCreate)
        store.send(.tapEnterCode)
        #expect(await effects.next() == .openInviteEnter)
    }
}

@MainActor
@Suite("우리 색상 (SCR-SET-03)")
struct ColorSettingsStoreTests {
    private func make(_ me: Me, couple: FakeCoupleRepository = FakeCoupleRepository()) async -> ColorSettingsStore {
        let store = ColorSettingsStore(me: FakeMeRepository(me: me), couple: couple, clock: FixedClock(now))
        store.send(.appeared)
        await settle()
        return store
    }

    private var coupleMe: Me { SampleMe.make(guest: false, couple: true) }

    @Test("FR-CAL-04 AC2 완료를 누르면 바꾼 색만 PATCH space colors로 보낸다")
    func changedOnly() async {
        let couple = FakeCoupleRepository()
        let store = await make(coupleMe, couple: couple)
        var effects = store.effects.makeAsyncIterator()
        store.send(.pickTarget(.together))
        store.send(.pickColor("pick-green"))
        store.send(.tapDone)
        await store.waitForRequest()
        #expect(couple.calls == ["colors - - pick-green"])
        #expect(await effects.next() == .close)
    }

    @Test("FR-CAL-04 AC2 바뀐 것이 없으면 요청하지 않고 닫는다")
    func nothing() async {
        let couple = FakeCoupleRepository()
        let store = await make(coupleMe, couple: couple)
        var effects = store.effects.makeAsyncIterator()
        store.send(.pickColor("pick-blue"))
        store.send(.pickColor("pick-orange"))
        store.send(.tapDone)
        #expect(couple.calls.isEmpty)
        #expect(await effects.next() == .close)
    }

    @Test("D-100 뒤로 가기는 저장하지 않고 닫는다")
    func back() async {
        let couple = FakeCoupleRepository()
        let store = await make(coupleMe, couple: couple)
        var effects = store.effects.makeAsyncIterator()
        store.send(.pickColor("pick-green"))
        store.send(.tapBack)
        #expect(couple.calls.isEmpty)
        #expect(await effects.next() == .close)
    }

    @Test("FR-CAL-04 AC4 같은 색이면 경고를 보여 주고 저장은 막지 않는다")
    func duplicate() async {
        let couple = FakeCoupleRepository()
        let store = await make(coupleMe, couple: couple)
        store.send(.pickColor("pick-blue"))
        #expect(store.state.hasDuplicate)
        store.send(.tapDone)
        await store.waitForRequest()
        #expect(couple.calls == ["colors pick-blue - -"])
    }

    @Test("FR-CAL-04 AC7 기본 색으로 되돌리기는 주황 파랑 보라로 돌린다")
    func reset() async {
        let store = await make(coupleMe)
        store.send(.pickColor("pick-ink"))
        store.send(.pickTarget(.partner))
        store.send(.pickColor("pick-rose"))
        store.send(.tapReset)
        #expect(store.state.selection == .defaults)
    }

    @Test("FR-CAL-04 AC5 개인 공간에서는 바꿀 대상이 나뿐이고 경고가 없다")
    func solo() async {
        let couple = FakeCoupleRepository()
        let store = await make(SampleMe.make(guest: false), couple: couple)
        #expect(store.state.targets == [.me])
        store.send(.pickTarget(.partner))
        #expect(store.state.target == .me)
        store.send(.pickColor("pick-blue"))
        #expect(!store.state.hasDuplicate)
        store.send(.tapDone)
        await store.waitForRequest()
        #expect(couple.calls == ["colors pick-blue - -"])
    }

    @Test("NFR-OFF-02 오프라인이면 색 저장을 안내하고 화면에 남는다")
    func offline() async {
        let couple = FakeCoupleRepository()
        couple.fail("colors", with: .offline)
        let store = await make(coupleMe, couple: couple)
        store.send(.pickColor("pick-green"))
        store.send(.tapDone)
        await store.waitForRequest()
        #expect(store.state.snackbar?.text == "인터넷 연결이 필요해요")
    }

    @Test("SCREENS SCR-SET-03 미리보기는 오늘이 든 주다")
    func previewWeek() {
        // 2026-10-17은 토요일 → 10-11(일)~10-17
        let days = PreviewWeek.days(containing: LocalDate(year: 2026, month: 10, day: 17)!)
        #expect(days.first == LocalDate(year: 2026, month: 10, day: 11))
        #expect(days.last == LocalDate(year: 2026, month: 10, day: 17))
        let yearEnd = PreviewWeek.days(containing: LocalDate(year: 2027, month: 1, day: 1)!)
        #expect(yearEnd.first == LocalDate(year: 2026, month: 12, day: 27))
    }
}
