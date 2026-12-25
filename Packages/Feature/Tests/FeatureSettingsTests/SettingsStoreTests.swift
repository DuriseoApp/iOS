import CoreDesignSystem
import Domain
import Foundation
import Testing
@testable import FeatureSettings

@MainActor
private func nextEffect<E: Sendable>(_ effects: AsyncStream<E>) async -> E? {
    var iterator = effects.makeAsyncIterator()
    return await iterator.next()
}

/// 구독한 내 정보가 상태에 들어올 때까지 기다린다
@MainActor
private func waitForMe(_ condition: @MainActor () -> Bool) async {
    for _ in 0..<100 where !condition() {
        await Task.yield()
    }
}

@MainActor
@Suite("전체 메뉴 계정 부분 (SCR-SET-01)")
struct MenuStoreTests {
    @Test("FR-AUTH-04 AC1 게스트는 전체 메뉴 맨 위에 안내 배너가 보인다")
    func guestBanner() async {
        let store = MenuStore(auth: FakeAuthRepository(signedIn: true), me: FakeMeRepository(me: SampleMe.make(guest: true)), couple: FakeCoupleRepository(), clock: FixedClock(Date(timeIntervalSince1970: 1_792_218_600)))
        store.send(.appeared)
        await waitForMe { store.state.me != nil }
        #expect(store.state.showsGuestBanner)
    }

    @Test("FR-AUTH-05 AC2 게스트에게는 로그아웃이 보이지 않는다")
    func guestNoLogout() async {
        let store = MenuStore(auth: FakeAuthRepository(signedIn: true), me: FakeMeRepository(me: SampleMe.make(guest: true)), couple: FakeCoupleRepository(), clock: FixedClock(Date(timeIntervalSince1970: 1_792_218_600)))
        store.send(.appeared)
        await waitForMe { store.state.me != nil }
        #expect(!store.state.showsLogout)
    }

    @Test("FR-SET-01 AC1 계정 행은 회원이면 로그인 수단을 보여 주고 로그아웃이 보인다")
    func member() async {
        let store = MenuStore(auth: FakeAuthRepository(signedIn: true), me: FakeMeRepository(me: SampleMe.make(guest: false, provider: .kakao)), couple: FakeCoupleRepository(), clock: FixedClock(Date(timeIntervalSince1970: 1_792_218_600)))
        store.send(.appeared)
        await waitForMe { store.state.me != nil }
        #expect(store.state.showsLogout)
        #expect(!store.state.showsGuestBanner)
        #expect(store.state.me?.providers == [.kakao])
    }

    @Test("FR-SET-01 AC3 iOS 전체 메뉴에는 알림 설정 행이 없다")
    func noNotificationRow() {
        // 효과를 빠짐없이 나열한다. 알림 설정(SCR-SET-02)으로 가는 효과가 생기면 이 switch가 컴파일되지 않는다
        func kind(_ effect: MenuEffect) -> String {
            switch effect {
            case .openAccount, .openProfileEdit, .openColors, .openConnectionInfo, .openCoupleConnect, .openLicenses: "screen"
            case .close, .signedOut, .replayTutorial: "close"
            case .openMail, .openURL, .copy: "system"
            }
        }
        #expect(kind(.openLicenses) == "screen")
    }

    @Test("FR-AUTH-05 AC1 로그아웃을 확인하면 로그아웃하고 시작 화면으로 간다")
    func logout() async {
        let auth = FakeAuthRepository(signedIn: true)
        let store = MenuStore(auth: auth, me: FakeMeRepository(me: SampleMe.make(guest: false)), couple: FakeCoupleRepository(), clock: FixedClock(Date(timeIntervalSince1970: 1_792_218_600)))
        store.send(.tapLogout)
        #expect(store.state.isLogoutDialogOpen)
        store.send(.confirmLogout)
        #expect(!store.state.isLogoutDialogOpen)
        await store.waitForTasks()
        #expect(auth.calls == ["logout"])
        #expect(await nextEffect(store.effects) == .signedOut)
    }

    @Test("FR-AUTH-05 AC4 서버 오류면 로그인 상태를 유지하고 공통 오류를 보여 준다")
    func logoutFails() async {
        let auth = FakeAuthRepository(signedIn: true)
        auth.fail(with: .api(.internalError()))
        let store = MenuStore(auth: auth, me: FakeMeRepository(me: SampleMe.make(guest: false)), couple: FakeCoupleRepository(), clock: FixedClock(Date(timeIntervalSince1970: 1_792_218_600)))
        store.send(.tapLogout)
        store.send(.confirmLogout)
        await store.waitForTasks()
        #expect(store.state.snackbar?.text == "문제가 생겼어요. 잠시 후 다시 시도해 주세요")
        #expect(!store.state.isLoading)
    }

    @Test("FR-AUTH-05 AC4 세션이 끊긴 오류는 스낵바 없이 세션 종료 흐름에 맡긴다")
    func logoutSessionEnded() async {
        let auth = FakeAuthRepository(signedIn: true)
        auth.fail(with: .api(ApiError(code: "SESSION_INVALID")))
        let store = MenuStore(auth: auth, me: FakeMeRepository(me: SampleMe.make(guest: false)), couple: FakeCoupleRepository(), clock: FixedClock(Date(timeIntervalSince1970: 1_792_218_600)))
        store.send(.tapLogout)
        store.send(.confirmLogout)
        await store.waitForTasks()
        #expect(store.state.snackbar == nil)
    }

    @Test("Q-14 내 정보가 없고 다시 읽기도 실패하면 공통 오류를 보여 준다")
    func noMe() async {
        let me = FakeMeRepository(me: nil, refreshOK: false)
        let store = MenuStore(auth: FakeAuthRepository(signedIn: true), me: me, couple: FakeCoupleRepository(), clock: FixedClock(Date(timeIntervalSince1970: 1_792_218_600)))
        store.send(.appeared)
        await store.waitForTasks()
        #expect(me.refreshes == 1)
        #expect(store.state.snackbar?.text == "문제가 생겼어요. 잠시 후 다시 시도해 주세요")
    }
}

@MainActor
@Suite("계정 화면 (SCR-SET-01 계정)")
struct AccountStoreTests {
    private func makeStore(_ auth: FakeAuthRepository, me: Me = SampleMe.make(guest: true)) -> AccountStore {
        AccountStore(auth: auth, me: FakeMeRepository(me: me))
    }

    @Test("FR-AUTH-03 AC1 연동이 끝나면 연동 성공 문구를 보여 준다")
    func link() async {
        let auth = FakeAuthRepository(signedIn: true)
        let store = makeStore(auth)
        store.send(.tapLink(.google))
        #expect(await nextEffect(store.effects) == .requestSocialToken(.google))
        store.send(.socialTokenReceived(.google, "g"))
        await store.waitForTasks()
        #expect(auth.calls == ["link GOOGLE g"])
        #expect(store.state.justLinked)
    }

    @Test("FR-AUTH-03 AC2 SOCIAL_ALREADY_USED면 이미 가입된 계정 다이얼로그를 보여 준다")
    func alreadyUsed() async {
        let auth = FakeAuthRepository(signedIn: true)
        auth.fail(with: .api(ApiError(code: "SOCIAL_ALREADY_USED")))
        let store = makeStore(auth)
        store.send(.socialTokenReceived(.kakao, "k"))
        await store.waitForTasks()
        #expect(store.state.dialog == .alreadyUsed)
        #expect(store.state.snackbar == nil)
    }

    @Test("FR-AUTH-03 AC3 삭제하고 로그인하면 같은 토큰으로 switch한다")
    func switchSameToken() async {
        let auth = FakeAuthRepository(signedIn: true)
        auth.fail(with: .api(ApiError(code: "SOCIAL_ALREADY_USED")))
        let store = makeStore(auth)
        store.send(.socialTokenReceived(.kakao, "k"))
        await store.waitForTasks()
        auth.fail(with: nil)
        store.send(.confirmDialog)
        #expect(store.state.dialog == .switchConfirm)
        store.send(.confirmDialog)
        await store.waitForTasks()
        #expect(auth.calls == ["link KAKAO k", "switch KAKAO k"])
        #expect(await nextEffect(store.effects) == .switchedAccount(isNewUser: false))
    }

    @Test("FR-AUTH-03 AC3 취소하면 게스트로 남는다")
    func switchCancelled() async {
        let auth = FakeAuthRepository(signedIn: true)
        auth.fail(with: .api(ApiError(code: "SOCIAL_ALREADY_USED")))
        let store = makeStore(auth)
        store.send(.socialTokenReceived(.kakao, "k"))
        await store.waitForTasks()
        store.send(.confirmDialog)
        store.send(.cancelDialog)
        #expect(store.state.dialog == nil)
        #expect(auth.calls == ["link KAKAO k"])
    }

    @Test("SCREENS switch 오류 SOCIAL_TOKEN_INVALID면 SDK 토큰을 한 번 다시 받아 보낸다")
    func switchRetry() async {
        let auth = FakeAuthRepository(signedIn: true)
        auth.fail(with: .api(ApiError(code: "SOCIAL_ALREADY_USED")))
        let store = makeStore(auth)
        var effects = store.effects.makeAsyncIterator()
        store.send(.socialTokenReceived(.google, "old"))
        await store.waitForTasks()
        auth.fail(with: .api(ApiError(code: "SOCIAL_TOKEN_INVALID")))
        store.send(.confirmDialog)
        store.send(.confirmDialog)
        await store.waitForTasks()
        #expect(await effects.next() == .requestSocialToken(.google))
        auth.fail(with: nil)
        store.send(.socialTokenReceived(.google, "new"))
        await store.waitForTasks()
        #expect(auth.calls == ["link GOOGLE old", "switch GOOGLE old", "switch GOOGLE new"])
        #expect(await effects.next() == .switchedAccount(isNewUser: false))
    }

    @Test("FR-AUTH-06 AC1 탈퇴를 확인하면 탈퇴하고 시작 화면으로 간다")
    func withdraw() async {
        let auth = FakeAuthRepository(signedIn: true)
        let store = makeStore(auth, me: SampleMe.make(guest: false))
        store.send(.tapWithdraw)
        #expect(store.state.dialog == .withdraw)
        store.send(.confirmDialog)
        await store.waitForTasks()
        #expect(auth.calls == ["withdraw"])
        #expect(await nextEffect(store.effects) == .signedOut)
    }

    @Test("FR-AUTH-06 AC5 탈퇴가 실패하면 다이얼로그를 닫고 로그인 상태 그대로다")
    func withdrawFails() async {
        let auth = FakeAuthRepository(signedIn: true)
        auth.fail(with: .offline)
        let store = makeStore(auth, me: SampleMe.make(guest: false))
        store.send(.tapWithdraw)
        store.send(.confirmDialog)
        await store.waitForTasks()
        #expect(store.state.dialog == nil)
        #expect(store.state.snackbar?.text == "인터넷 연결이 필요해요")
    }

    @Test("FR-AUTH-06 AC2 커플 공간이면 상대 이름이 들어간 탈퇴 문구를 쓴다")
    func withdrawCopy() {
        let couple = AccountScreen.withdrawDialog(me: SampleMe.make(guest: false, couple: true))
        #expect(couple.message == "먼저 민지님과의 연결이 해제되고, 내 계정이 삭제돼요. 탈퇴한 계정은 되돌릴 수 없어요.")
        let personal = AccountScreen.withdrawDialog(me: SampleMe.make(guest: false))
        #expect(personal.message == "내 계정과 모든 일정, 기념일, 메모가 바로 삭제돼요. 탈퇴한 계정은 되돌릴 수 없어요.")
        #expect(personal.role == .destructive)
    }

    @Test("FR-SET-01 가입일은 연·월·일로 앞자리 0 없이 보여 준다")
    func joinedDate() {
        // 2026-10-17T06:30Z
        let text = AccountScreen.joinedDate(Date(timeIntervalSince1970: 1_792_218_600), timeZone: TimeZone(identifier: "Asia/Seoul")!)
        #expect(text == "2026년 10월 17일")
    }

    @Test("FR-AUTH-03 AC4 D-79 커플 연결에서 시작한 연동이 끝나면 성공 안내 없이 돌아간다")
    func linkFromCouple() async {
        let auth = FakeAuthRepository(signedIn: true)
        let store = AccountStore(auth: auth, me: FakeMeRepository(me: SampleMe.make(guest: true)), fromCouple: true)
        store.send(.socialTokenReceived(.google, "g"))
        await store.waitForTasks()
        #expect(!store.state.justLinked)
        #expect(await nextEffect(store.effects) == .returnToCouple)
    }

    @Test("FR-AUTH-03 AC4 커플 연결에서 시작한 연동이 실패하면 돌아가지 않는다")
    func linkFromCoupleFails() async {
        let auth = FakeAuthRepository(signedIn: true)
        auth.fail(with: .offline)
        let store = AccountStore(auth: auth, me: FakeMeRepository(me: SampleMe.make(guest: true)), fromCouple: true)
        store.send(.socialTokenReceived(.google, "g"))
        await store.waitForTasks()
        #expect(store.state.snackbar?.text == "인터넷 연결이 필요해요")
    }
}

@MainActor
@Suite("전체 메뉴 프로필 카드 (SCR-SET-01, D-149)")
struct MenuProfileCardTests {
    @Test("FR-AUTH-07 [내 프로필 수정]·연필 배지는 SCR-SET-04로 간다")
    func editProfile() async {
        let store = MenuStore(auth: FakeAuthRepository(signedIn: true), me: FakeMeRepository(me: SampleMe.make(guest: false)), couple: FakeCoupleRepository(), clock: FixedClock(Date(timeIntervalSince1970: 1_792_218_600)))
        store.send(.tapEditProfile)
        var iterator = store.effects.makeAsyncIterator()
        #expect(await iterator.next() == .openProfileEdit)
    }
}
