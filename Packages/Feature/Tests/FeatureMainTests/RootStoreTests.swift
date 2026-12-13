import Domain
import Foundation
import Testing
@testable import FeatureMain

@MainActor
@Suite("시작 분기 (FR-AUTH-01, D-51)")
struct RootStoreTests {
    @Test("FR-AUTH-01 AC2 저장된 토큰이 있으면 시작 화면 없이 캘린더로 가고 내 정보를 다시 읽는다")
    func signedIn() async {
        let me = FakeMeRepository()
        let store = RootStore(auth: FakeAuthRepository(signedIn: true), me: me, currentTimeZone: { "Asia/Seoul" })
        #expect(store.route == .main)
        store.launched()
        await store.waitForTasks()
        #expect(me.calls.withLock { $0 } == ["refresh", "timeZone Asia/Seoul"])
    }

    @Test("FR-AUTH-01 AC3 저장된 토큰이 없으면 시작 화면을 보여 준다")
    func signedOut() async {
        let me = FakeMeRepository()
        let store = RootStore(auth: FakeAuthRepository(signedIn: false), me: me)
        #expect(store.route == .start(sessionReplaced: false))
        store.launched()
        await store.waitForTasks()
        #expect(me.calls.withLock { $0 }.isEmpty)
    }

    @Test("FR-AUTH-02 AC3 다른 기기 로그인으로 세션이 끝나면 안내와 함께 시작 화면으로 간다")
    func replaced() {
        let store = RootStore(auth: FakeAuthRepository(signedIn: true), me: FakeMeRepository())
        store.sessionEnded(.replaced)
        #expect(store.route == .start(sessionReplaced: true))
    }

    @Test("D-51 SESSION_INVALID면 안내 없이 시작 화면으로 간다")
    func invalid() {
        let store = RootStore(auth: FakeAuthRepository(signedIn: true), me: FakeMeRepository())
        store.sessionEnded(.invalid)
        #expect(store.route == .start(sessionReplaced: false))
    }

    @Test("FR-AUTH-05 AC1 로그아웃하면 시작 화면을 새로 연다")
    func logout() {
        let store = RootStore(auth: FakeAuthRepository(signedIn: true), me: FakeMeRepository())
        let before = store.startID
        store.signedOut()
        #expect(store.route == .start(sessionReplaced: false))
        #expect(store.startID != before)
        store.signedIn()
        #expect(store.route == .main)
    }
}
