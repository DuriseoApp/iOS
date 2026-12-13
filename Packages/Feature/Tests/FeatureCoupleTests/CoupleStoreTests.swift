import CoreDesignSystem
import Domain
import Foundation
import Testing
@testable import FeatureCouple

@MainActor
private func settle() async {
    for _ in 0..<20 { await Task.yield() }
}

@MainActor
@Suite("커플 연결 선택 (SCR-COUPLE-01)")
struct ConnectStoreTests {
    @Test("FR-AUTH-04 AC2 게스트에게는 카드 대신 로그인 안내가 보인다")
    func guest() async {
        let store = ConnectStore(showsBack: true, auth: FakeAuthRepository(signedIn: true), me: FakeMeRepository(me: Sample.me(type: .personal, guest: true)))
        store.send(.appeared)
        await settle()
        #expect(store.state.isGuest)
        store.send(.tapOtherAccount)
        #expect(!store.state.isLogoutDialogOpen)
    }

    @Test("FR-COUPLE-01 혼자 시작하기를 누르면 캘린더로 간다")
    func solo() async {
        let store = ConnectStore(showsBack: false, auth: FakeAuthRepository(signedIn: true), me: FakeMeRepository(me: nil))
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapSolo)
        #expect(await effects.next() == .startSolo)
        #expect(!store.state.showsBack)
    }

    @Test("FR-AUTH-05 AC3 다른 계정으로 로그인을 확인하면 로그아웃하고 시작 화면으로 간다")
    func otherAccount() async {
        let auth = FakeAuthRepository(signedIn: true)
        let store = ConnectStore(showsBack: false, auth: auth, me: FakeMeRepository(me: Sample.me(type: .personal)))
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapOtherAccount)
        #expect(store.state.isLogoutDialogOpen)
        store.send(.confirmLogout)
        await store.waitForRequest()
        #expect(auth.calls == ["logout"])
        #expect(await effects.next() == .signedOut)
    }

    @Test("NFR-OFF-02 오프라인이면 다른 계정으로 로그인의 로그아웃이 안내만 한다")
    func otherAccountOffline() async {
        let auth = FakeAuthRepository(signedIn: true)
        auth.fail(with: .offline)
        let store = ConnectStore(showsBack: false, auth: auth, me: FakeMeRepository(me: nil))
        store.send(.tapOtherAccount)
        store.send(.confirmLogout)
        await store.waitForRequest()
        #expect(store.state.snackbar?.text == "인터넷 연결이 필요해요")
    }
}

@MainActor
@Suite("초대코드 만들기 (SCR-COUPLE-02)")
struct InviteCreateStoreTests {
    private func make(_ couple: FakeCoupleRepository = FakeCoupleRepository(), me: FakeMeRepository = FakeMeRepository(me: Sample.me(type: .personal)), online: Bool = true, clock: FixedClock = FixedClock(Sample.now)) -> InviteCreateStore {
        InviteCreateStore(couple: couple, me: me, networkMonitor: FakeNetwork(isOnlineNow: online), clock: clock)
    }

    @Test("FR-COUPLE-01 AC1 들어오면 유효한 코드가 있으면 그대로 보여 준다")
    func existing() async {
        let couple = FakeCoupleRepository()
        couple.lock.withLock { $0.current = InviteCode(code: "K7Q29X", expiresAt: Sample.now.addingTimeInterval(300), reissueAvailableAt: Sample.now) }
        let store = make(couple)
        store.send(.activeChanged(true))
        await store.waitForTasks()
        #expect(store.state.code?.code == "K7Q29X")
        #expect(couple.calls == ["current"])
        #expect(store.state.remaining?.minutes == 5)
    }

    @Test("FR-COUPLE-01 AC1 유효한 코드가 없으면 새 코드를 만든다")
    func create() async {
        let couple = FakeCoupleRepository()
        let store = make(couple)
        store.send(.activeChanged(true))
        await store.waitForTasks()
        #expect(couple.calls == ["current", "create"])
        #expect(store.state.code?.code == "NEW001")
        #expect(!store.state.renewed)
    }

    @Test("D-42 백그라운드에서는 코드를 만들지 않는다")
    func background() async {
        let couple = FakeCoupleRepository()
        let store = make(couple)
        store.send(.activeChanged(false))
        store.send(.tick)
        await store.waitForTasks()
        #expect(couple.calls.isEmpty)
    }

    @Test("FR-COUPLE-01 AC5 남은 시간이 0이 되면 새 코드와 안내를 보여 준다")
    func expiry() async {
        let couple = FakeCoupleRepository()
        couple.lock.withLock { $0.current = InviteCode(code: "OLD001", expiresAt: Sample.now.addingTimeInterval(2), reissueAvailableAt: Sample.now) }
        let clock = FixedClock(Sample.now)
        let store = make(couple, clock: clock)
        store.send(.activeChanged(true))
        await store.waitForTasks()
        couple.lock.withLock { $0.current = nil }
        clock.advance(3)
        store.send(.tick)
        await store.waitForTasks()
        #expect(store.state.code?.code == "NEW001")
        #expect(store.state.renewed)
    }

    @Test("FR-COUPLE-01 AC3 1분이 지나기 전에는 재요청 버튼이 꺼지고 남은 초를 보여 준다")
    func cooldown() async {
        let couple = FakeCoupleRepository()
        couple.lock.withLock { $0.current = InviteCode(code: "K7Q29X", expiresAt: Sample.now.addingTimeInterval(540), reissueAvailableAt: Sample.now.addingTimeInterval(18)) }
        let store = make(couple)
        store.send(.activeChanged(true))
        await store.waitForTasks()
        #expect(store.state.reissueWaitSeconds == 18)
        store.send(.tapReissue)
        await store.waitForTasks()
        #expect(!couple.calls.contains("create"))
    }

    @Test("FR-COUPLE-01 AC3 429 INVITE_REISSUE_TOO_SOON이면 retryAfterSeconds만큼 기다린다")
    func tooSoon() async {
        let couple = FakeCoupleRepository()
        couple.lock.withLock { $0.current = InviteCode(code: "K7Q29X", expiresAt: Sample.now.addingTimeInterval(540), reissueAvailableAt: Sample.now) }
        let store = make(couple)
        store.send(.activeChanged(true))
        await store.waitForTasks()
        couple.fail("create", with: .api(ApiError(code: "INVITE_REISSUE_TOO_SOON", details: .retryAfter(seconds: 30))))
        store.send(.tapReissue)
        await store.waitForTasks()
        #expect(store.state.reissueWaitSeconds == 30)
        #expect(store.state.snackbar == nil)
    }

    @Test("D-102 코드 복사는 클립보드에 넘기고 복사됨으로 바뀐다")
    func copy() async {
        let couple = FakeCoupleRepository()
        couple.lock.withLock { $0.current = InviteCode(code: "K7Q29X", expiresAt: Sample.now.addingTimeInterval(540), reissueAvailableAt: Sample.now) }
        let store = make(couple)
        var effects = store.effects.makeAsyncIterator()
        store.send(.activeChanged(true))
        await store.waitForTasks()
        store.send(.tapCopy)
        #expect(store.state.copied)
        #expect(await effects.next() == .copyToPasteboard("K7Q29X"))
    }

    @Test("FR-COUPLE-02 AC5 공간이 커플이 되면 캘린더로 간다")
    func linked() async {
        let me = FakeMeRepository(me: Sample.me(type: .personal))
        let store = make(me: me)
        var effects = store.effects.makeAsyncIterator()
        store.send(.activeChanged(true))
        await store.waitForTasks()
        me.set(Sample.me(type: .couple))
        #expect(await effects.next() == .linked)
    }

    @Test("FR-COUPLE-02 AC5 연결 확인하기를 누르면 바로 확인하고 아직이면 안내한다")
    func checkNotYet() async {
        let me = FakeMeRepository(me: Sample.me(type: .personal))
        let store = make(me: me)
        store.send(.tapCheck)
        await store.waitForTasks()
        #expect(me.state.withLock { $0.refreshes } == 1)
        #expect(store.state.snackbar?.text == "아직 연결되지 않았어요")
    }

    @Test("FR-COUPLE-02 AC5 5초마다 내 정보를 확인한다")
    func poll() async {
        let me = FakeMeRepository(me: Sample.me(type: .personal))
        let clock = FixedClock(Sample.now)
        let store = make(me: me, clock: clock)
        store.send(.activeChanged(true))
        store.send(.tick)
        await store.waitForTasks()
        clock.advance(2)
        store.send(.tick)
        await store.waitForTasks()
        clock.advance(3)
        store.send(.tick)
        await store.waitForTasks()
        #expect(me.state.withLock { $0.refreshes } == 2)
        #expect(store.state.snackbar == nil)
    }

    @Test("D-95 연결 확인하기가 오프라인이면 인터넷 연결 안내")
    func checkOffline() async {
        let store = make(online: false)
        store.send(.tapCheck)
        #expect(store.state.snackbar?.text == "인터넷 연결이 필요해요")
    }

    @Test("D-95 ALREADY_COUPLED면 공통 오류 뒤 내 정보를 다시 읽는다")
    func alreadyCoupled() async {
        let couple = FakeCoupleRepository()
        couple.fail("current", with: .api(ApiError(code: "ALREADY_COUPLED")))
        let me = FakeMeRepository(me: Sample.me(type: .personal))
        let store = make(couple, me: me)
        store.send(.activeChanged(true))
        await store.waitForTasks()
        #expect(store.state.snackbar?.text == "문제가 생겼어요. 잠시 후 다시 시도해 주세요")
        #expect(me.state.withLock { $0.refreshes } == 1)
    }
}

@MainActor
@Suite("초대코드 입력 (SCR-COUPLE-03)")
struct InviteEnterStoreTests {
    @Test("FR-COUPLE-01 AC4 소문자로 입력하면 대문자로 보인다")
    func uppercase() {
        let store = InviteEnterStore(couple: FakeCoupleRepository(), me: FakeMeRepository(me: nil))
        store.send(.codeChanged("k7q2"))
        #expect(store.state.code == "K7Q2")
    }

    @Test("FR-COUPLE-01 AC4 영문과 숫자가 아닌 글자는 넣지 않고 6자리까지만 받는다")
    func clean() {
        #expect(InviteEnterStore.clean(" k7-q2 9xAB ") == "K7Q29X")
        #expect(InviteEnterStore.clean("가나다") == "")
    }

    @Test("FR-COUPLE-02 AC1 6자리가 차기 전에는 연결 버튼이 꺼져 있다")
    func canSubmit() {
        let store = InviteEnterStore(couple: FakeCoupleRepository(), me: FakeMeRepository(me: nil))
        store.send(.codeChanged("K7Q29"))
        #expect(!store.state.canSubmit)
        store.send(.codeChanged("K7Q29X"))
        #expect(store.state.canSubmit)
    }

    @Test("FR-COUPLE-02 AC1 연결이 되면 캘린더로 간다")
    func join() async {
        let couple = FakeCoupleRepository()
        let store = InviteEnterStore(couple: couple, me: FakeMeRepository(me: nil))
        var effects = store.effects.makeAsyncIterator()
        store.send(.codeChanged("K7Q29X"))
        store.send(.tapConnect)
        await store.waitForRequest()
        #expect(couple.calls == ["join K7Q29X"])
        #expect(await effects.next() == .linked)
    }

    @Test("FR-COUPLE-02 AC2 코드 오류는 종류마다 다른 문구를 보여 준다", arguments: [
        ("INVITE_NOT_FOUND", "없는 코드예요. 코드를 다시 확인해 주세요."),
        ("INVITE_EXPIRED", "만료된 코드예요. 상대에게 새 코드를 받아 주세요."),
        ("INVITE_USED", "이미 사용된 코드예요. 상대에게 새 코드를 받아 주세요."),
        ("INVITE_SELF", "내가 만든 코드예요. 상대에게 받은 코드를 입력해 주세요."),
        ("INVITE_UNAVAILABLE", "사용할 수 없는 코드예요. 상대에게 새 코드를 받아 주세요."),
    ])
    func codeErrors(code: String, message: String) async {
        let couple = FakeCoupleRepository()
        couple.fail("join", with: .api(ApiError(code: code)))
        let store = InviteEnterStore(couple: couple, me: FakeMeRepository(me: nil))
        store.send(.codeChanged("K7Q29X"))
        store.send(.tapConnect)
        await store.waitForRequest()
        let error = try? #require(store.state.error)
        #expect(error.map(InviteEnterScreen.message(for:)) == message)
        #expect(error?.marksBoxes == true)
        store.send(.codeChanged("K7Q29"))
        #expect(store.state.error == nil)
    }

    @Test("FR-COUPLE-02 AC4 입력 제한이면 안내를 보여 주고 연결을 시도하지 않는다")
    func rateLimited() async {
        let couple = FakeCoupleRepository()
        couple.fail("join", with: .api(ApiError(code: "INVITE_RATE_LIMITED", details: .retryAfter(seconds: 661))))
        let store = InviteEnterStore(couple: couple, me: FakeMeRepository(me: nil))
        var effects = store.effects.makeAsyncIterator()
        store.send(.codeChanged("K7Q29X"))
        store.send(.tapConnect)
        await store.waitForRequest()
        #expect(store.state.error == .rateLimited(minutes: 12))
        #expect(InviteEnterScreen.message(for: .rateLimited(minutes: 12)) == "코드를 너무 많이 틀렸어요. 12분 뒤에 다시 입력해 주세요.")
        #expect(!store.state.canSubmit)
        #expect(await effects.next() == .scheduleRateLimitEnd(seconds: 661))
        // 코드를 고쳐도 제한 문구는 남는다
        store.send(.codeChanged("AAAAAA"))
        #expect(store.state.isRateLimited)
        store.send(.tapConnect)
        #expect(couple.calls.count == 1)
        store.send(.rateLimitEnded)
        #expect(store.state.canSubmit)
    }

    @Test("NFR-OFF-02 오프라인이면 연결 요청을 보내지 않고 안내한다")
    func offline() async {
        let couple = FakeCoupleRepository()
        couple.fail("join", with: .offline)
        let store = InviteEnterStore(couple: couple, me: FakeMeRepository(me: nil))
        store.send(.codeChanged("K7Q29X"))
        store.send(.tapConnect)
        await store.waitForRequest()
        #expect(store.state.snackbar?.text == "인터넷 연결이 필요해요")
        #expect(store.state.error == nil)
    }

    @Test("사용자 결정 2 붙여넣기는 같은 정리를 거치고 비어 있으면 그대로다")
    func paste() {
        let store = InviteEnterStore(couple: FakeCoupleRepository(), me: FakeMeRepository(me: nil))
        store.send(.codeChanged("AB"))
        store.send(.pasted(nil))
        #expect(store.state.code == "AB")
        store.send(.pasted(" k7q29x "))
        #expect(store.state.code == "K7Q29X")
    }
}

@MainActor
@Suite("연결 완료 시트 (SCR-COUPLE-04)")
struct LinkedSheetStoreTests {
    private func make(_ me: Me, couple: FakeCoupleRepository = FakeCoupleRepository()) async -> (LinkedSheetStore, FakeCoupleRepository, FakeMeRepository) {
        let repo = FakeMeRepository(me: me)
        let store = LinkedSheetStore(couple: couple, me: repo)
        await settle()
        return (store, couple, repo)
    }

    @Test("FR-COUPLE-03 AC5 시트를 처음 열면 가져오기가 선택돼 있다")
    func defaultChoice() async {
        let (store, _, _) = await make(Sample.me(type: .couple, importPending: true))
        #expect(store.state.choice == .keep)
        #expect(store.state.hasRecords)
        #expect(store.state.counts == ImportCounts(events: 3, anniversaries: 0, memos: 2))
    }

    @Test("FR-COUPLE-03 AC1 가져오기로 시작하면 import true를 보내고 확인을 기록한다")
    func keep() async {
        let (store, couple, me) = await make(Sample.me(type: .couple, importPending: true))
        store.send(.tapStart)
        await store.waitForRequest()
        #expect(couple.calls == ["import true"])
        #expect(me.state.withLock { $0.acknowledged } == 1)
    }

    @Test("FR-COUPLE-03 AC2 가져오지 않기로 시작하면 확인 다이얼로그를 먼저 보여 준다")
    func dropAsks() async {
        let (store, couple, _) = await make(Sample.me(type: .couple, importPending: true))
        store.send(.choose(.drop))
        store.send(.tapStart)
        #expect(store.state.isDropDialogOpen)
        #expect(couple.calls.isEmpty)
        store.send(.cancelDrop)
        #expect(!store.state.isDropDialogOpen)
        #expect(couple.calls.isEmpty)
    }

    @Test("FR-COUPLE-03 AC2 삭제하고 시작을 누르면 import false를 보낸다")
    func drop() async {
        let (store, couple, _) = await make(Sample.me(type: .couple, importPending: true))
        store.send(.choose(.drop))
        store.send(.tapStart)
        store.send(.confirmDrop)
        await store.waitForRequest()
        #expect(couple.calls == ["import false"])
        let dialog = LinkedSheetScreen.dropDialog(ImportCounts(events: 3, anniversaries: 0, memos: 2))
        #expect(dialog.message == "가져오지 않으면 혼자 쓴 일정 3개, 기념일 0개, 메모 2개가 삭제되고 되돌릴 수 없어요.")
    }

    @Test("FR-COUPLE-04 AC4 고른 날짜는 시작하기에서 기록 선택보다 먼저 저장한다")
    func dateFirst() async {
        let (store, couple, _) = await make(Sample.me(type: .couple, importPending: true))
        store.send(.tapDateField)
        #expect(store.state.isDatePickerOpen)
        store.send(.dateSaved(LocalDate(year: 2024, month: 5, day: 1)!))
        #expect(!store.state.isDatePickerOpen)
        #expect(couple.calls.isEmpty)
        store.send(.tapStart)
        await store.waitForRequest()
        #expect(couple.calls == ["startDate 2024-05-01", "import true"])
    }

    @Test("FR-COUPLE-04 AC3 처음 만난 날을 고르지 않고 시작해도 된다")
    func laterSkips() async {
        let (store, couple, _) = await make(Sample.me(type: .couple))
        store.send(.dateSaved(LocalDate(year: 2024, month: 5, day: 1)!))
        store.send(.tapLater)
        store.send(.tapStart)
        await store.waitForRequest()
        #expect(couple.calls.isEmpty)
    }

    @Test("D-98 날짜 저장이 실패하면 멈추고 시트를 둔다")
    func failStops() async {
        let couple = FakeCoupleRepository()
        couple.fail("startDate", with: .api(.internalError()))
        let (store, _, me) = await make(Sample.me(type: .couple, importPending: true), couple: couple)
        store.send(.dateSaved(LocalDate(year: 2024, month: 5, day: 1)!))
        store.send(.tapStart)
        await store.waitForRequest()
        #expect(couple.calls == ["startDate 2024-05-01"])
        #expect(me.state.withLock { $0.acknowledged } == 0)
        #expect(store.state.snackbar?.text == "문제가 생겼어요. 잠시 후 다시 시도해 주세요")
        #expect(store.state.pickedDate == LocalDate(year: 2024, month: 5, day: 1))
    }

    @Test("D-103 NO_IMPORT_PENDING이면 정한 것으로 보고 닫은 뒤 내 정보를 다시 읽는다")
    func noImportPending() async {
        let couple = FakeCoupleRepository()
        couple.fail("import", with: .api(ApiError(code: "NO_IMPORT_PENDING")))
        let (store, _, me) = await make(Sample.me(type: .couple, importPending: true), couple: couple)
        store.send(.tapStart)
        await store.waitForRequest()
        #expect(me.state.withLock { $0.acknowledged } == 1)
        #expect(me.state.withLock { $0.refreshes } == 1)
        #expect(store.state.snackbar == nil)
    }

    @Test("FR-COUPLE-03 AC4 가져올 기록이 있으면 시작하기 전에는 시트를 닫을 수 없다")
    func cannotClose() async {
        let (store, _, me) = await make(Sample.me(type: .couple, importPending: true))
        store.send(.tapClose)
        await store.waitForRequest()
        #expect(me.state.withLock { $0.acknowledged } == 0)
    }

    @Test("FR-COUPLE-03 AC4 기록이 없으면 닫을 수 있다")
    func canClose() async {
        let (store, _, me) = await make(Sample.me(type: .couple))
        store.send(.tapClose)
        await store.waitForRequest()
        #expect(me.state.withLock { $0.acknowledged } == 1)
    }

    @Test("FR-COUPLE-04 AC4 처음 만난 날이 이미 있으면 칸에 보여 주고 나중에 하기를 숨긴다")
    func existingDate() async {
        let (store, _, _) = await make(Sample.me(type: .couple, startDate: LocalDate(year: 2026, month: 3, day: 14)))
        #expect(store.state.shownDate == LocalDate(year: 2026, month: 3, day: 14))
        #expect(!store.state.showsLater)
    }

    @Test("Android 결정 21 공간이 바뀌면 화면 안 선택을 처음으로 되돌린다")
    func resetOnNewSpace() async {
        let (store, _, me) = await make(Sample.me(type: .couple, importPending: true))
        store.send(.choose(.drop))
        store.send(.dateSaved(LocalDate(year: 2024, month: 5, day: 1)!))
        me.set(Sample.me(type: .couple, importPending: true, spaceId: "c2"))
        await settle()
        #expect(store.state.choice == .keep)
        #expect(store.state.pickedDate == nil)
    }
}
