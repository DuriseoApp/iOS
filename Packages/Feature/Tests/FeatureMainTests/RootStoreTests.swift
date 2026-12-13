import CoreDesignSystem
import Domain
import Foundation
import Testing
@testable import FeatureMain

@MainActor
private func settle() async {
    for _ in 0..<20 { await Task.yield() }
}

@MainActor
@Suite("시작 분기 (FR-AUTH-01, D-51, D-103)")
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
        let before = store.routeID
        store.signedOut()
        #expect(store.route == .start(sessionReplaced: false))
        #expect(store.routeID != before)
    }

    @Test("FR-AUTH-02 AC1 신규 회원은 로그인 뒤 커플 연결 화면으로 간다")
    func newMember() {
        let store = RootStore(auth: FakeAuthRepository(signedIn: false), me: FakeMeRepository())
        store.signedIn(newMember: true)
        #expect(store.route == .coupleConnect)
        store.showMain()
        #expect(store.route == .main)
        store.signedIn(newMember: false)
        #expect(store.route == .main)
    }

    @Test("FR-COUPLE-05 AC3 해제를 알면 커플 연결 화면 하나로 다시 만든다")
    func unlinked() async {
        let me = FakeMeRepository()
        let store = RootStore(auth: FakeAuthRepository(signedIn: true), me: me)
        store.launched()
        await settle()
        let before = store.routeID
        me.emit(.unlinked)
        await settle()
        #expect(store.route == .coupleConnect)
        #expect(store.routeID != before)
    }

    @Test("FR-COUPLE-02 AC5 시트가 필요하면 캘린더 위에 연결 완료 시트를 띄운다")
    func linkedSheet() async {
        let me = FakeMeRepository()
        let store = RootStore(auth: FakeAuthRepository(signedIn: true), me: me)
        store.launched()
        await settle()
        me.emitSheet(true)
        await settle()
        #expect(store.showsLinkedSheet)
        me.emitSheet(false)
        await settle()
        #expect(!store.showsLinkedSheet)
    }

    @Test("Q-27 앱으로 돌아오면 내 정보를 다시 읽는다")
    func becameActive() async {
        let me = FakeMeRepository()
        let store = RootStore(auth: FakeAuthRepository(signedIn: true), me: me, currentTimeZone: { "Asia/Seoul" })
        store.becameActive()
        await store.waitForTasks()
        #expect(me.calls.withLock { $0 }.first == "refresh")
    }

    @Test("FR-CAL-04 AC1 내 정보의 색으로 PersonColors를 만든다")
    func personColors() {
        let couple = SampleMe.make(type: .couple)
        let colors = RootStore.personColors(for: couple)
        #expect(colors.me == PickPalette.token(for: "pick-green"))
        #expect(colors.partner == PickPalette.token(for: "pick-teal"))
        #expect(colors.together == PickPalette.token(for: "pick-rose"))
    }

    @Test("FR-CAL-04 AC1 개인 공간은 나 색만 쓰고 모르는 키는 기본 색이다")
    func personColorsSolo() {
        let solo = SampleMe.make(type: .personal, myColor: "pick-unknown")
        let colors = RootStore.personColors(for: solo)
        #expect(colors == PersonColors.default)
        #expect(RootStore.personColors(for: nil) == .default)
    }
}

enum SampleMe {
    static func make(type: MeSpace.SpaceType, myColor: String = "pick-green") -> Me {
        Me(
            id: "u1", accountType: .member, nickname: "주코", timeZone: "Asia/Seoul", providers: [.google], hasProfileImage: false, profileImageVersion: nil,
            createdAt: Date(timeIntervalSince1970: 1_792_218_600),
            space: MeSpace(
                id: "s1", type: type, myColor: myColor,
                partner: type == .couple ? MePartner(id: "u2", nickname: "민지", color: "pick-teal", hasProfileImage: false, profileImageVersion: nil) : nil,
                togetherColor: type == .couple ? "pick-rose" : nil, startDate: nil, linkedAt: nil, importPending: false, importCounts: nil
            )
        )
    }
}
