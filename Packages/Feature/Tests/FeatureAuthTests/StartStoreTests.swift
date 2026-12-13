import CoreDesignSystem
import Domain
import Foundation
import Testing
@testable import FeatureAuth

@MainActor
private func nextEffect(_ store: StartStore) async -> StartEffect? {
    var iterator = store.effects.makeAsyncIterator()
    return await iterator.next()
}

@MainActor
@Suite("시작 화면 (SCR-START-01)")
struct StartStoreTests {
    @Test("FR-AUTH-01 AC1 게스트로 시작하면 캘린더로 간다")
    func guest() async {
        let auth = FakeAuthRepository()
        let store = StartStore(auth: auth)
        store.send(.tapGuest)
        #expect(store.state.isLoading)
        await store.waitForRequest()
        #expect(!store.state.isLoading)
        #expect(auth.calls == ["guest"])
        #expect(await nextEffect(store) == .signedIn(.calendar))
    }

    @Test("FR-AUTH-02 AC1 isNewUser가 true면 커플 연결로 갈 곳을 고른다")
    func newSocialUser() async {
        let auth = FakeAuthRepository()
        auth.willReturn(isNewUser: true)
        let store = StartStore(auth: auth)
        store.send(.socialTokenReceived(.google, "id-token"))
        await store.waitForRequest()
        #expect(auth.calls == ["signIn GOOGLE id-token"])
        #expect(await nextEffect(store) == .signedIn(.coupleConnect))
    }

    @Test("FR-AUTH-02 AC2 기존 회원은 캘린더로 간다")
    func existingUser() async {
        let store = StartStore(auth: FakeAuthRepository())
        store.send(.socialTokenReceived(.kakao, "k"))
        await store.waitForRequest()
        #expect(await nextEffect(store) == .signedIn(.calendar))
    }

    @Test("FR-AUTH-02 소셜 로그인을 취소하면 요청하지 않는다")
    func cancelled() async {
        let auth = FakeAuthRepository()
        let store = StartStore(auth: auth)
        store.send(.socialSignInCancelled)
        #expect(auth.calls.isEmpty)
        #expect(store.state.snackbar == nil)
        #expect(!store.state.isLoading)
    }

    @Test("SCREENS 공통 오류 소셜 SDK가 실패하면 공통 오류를 보여 준다")
    func sdkFailed() {
        let store = StartStore(auth: FakeAuthRepository())
        store.send(.socialSignInFailed)
        #expect(store.state.snackbar?.text == "문제가 생겼어요. 잠시 후 다시 시도해 주세요")
    }

    @Test("NFR-OFF-02 오프라인이면 안내하고 시작 화면에 남는다")
    func offline() async {
        let auth = FakeAuthRepository()
        auth.fail(with: .offline)
        let store = StartStore(auth: auth)
        store.send(.tapGuest)
        await store.waitForRequest()
        #expect(store.state.snackbar?.text == "인터넷 연결이 필요해요")
    }

    @Test("FR-AUTH-02 AC3 시작 화면에 다른 기기 로그인 안내를 보여 준다")
    func sessionReplaced() {
        let store = StartStore(auth: FakeAuthRepository(), sessionReplaced: true)
        #expect(store.state.snackbar?.text == "다른 기기에서 로그인해서 로그아웃됐어요")
    }

    @Test("FR-AUTH-10 AC2 기억한 수단에 최근 사용 배지가 보인다")
    func lastUsed() {
        #expect(StartStore(auth: FakeAuthRepository(last: .kakao)).state.lastUsed == .kakao)
        #expect(StartStore(auth: FakeAuthRepository()).state.lastUsed == nil)
    }

    @Test("FR-AUTH-10 AC3 다른 수단을 누르면 확인 다이얼로그를 띄운다")
    func otherMethod() async {
        let store = StartStore(auth: FakeAuthRepository(last: .kakao))
        store.send(.tapSocial(.google))
        #expect(store.state.otherMethodPressed == .google)
        store.send(.confirmOtherMethod)
        #expect(store.state.otherMethodPressed == nil)
        #expect(await nextEffect(store) == .requestSocialToken(.google))
    }

    @Test("FR-AUTH-10 AC3 취소하면 다이얼로그만 닫는다")
    func otherMethodCancel() {
        let store = StartStore(auth: FakeAuthRepository(last: .kakao))
        store.send(.tapSocial(.google))
        store.send(.cancelOtherMethod)
        #expect(store.state.otherMethodPressed == nil)
    }

    @Test("FR-AUTH-10 AC4 같은 수단은 바로 로그인한다")
    func sameMethod() async {
        let store = StartStore(auth: FakeAuthRepository(last: .kakao))
        store.send(.tapSocial(.kakao))
        #expect(store.state.otherMethodPressed == nil)
        #expect(await nextEffect(store) == .requestSocialToken(.kakao))
    }

    @Test("FR-AUTH-08 AC2 링크 주소는 D-154의 Notion 주소다")
    func legalLinks() {
        #expect(LegalLinks.terms.absoluteString == "https://juco-io.notion.site/41e5430a43d180f594d3c09751a82ebc")
        #expect(LegalLinks.privacy.absoluteString == "https://juco-io.notion.site/41e5430a43d18054aba8fcbd4cf6c515")
    }

    @Test("FR-AUTH-10 다른 수단 다이얼로그 문구는 SCREENS 그대로다")
    func otherMethodCopy() {
        let dialog = StartScreen.otherMethodDialog(last: .kakao, pressed: .google)
        #expect(dialog.title == "이 기기에서는 카카오로 로그인했어요")
        #expect(dialog.message == "다른 계정으로 로그인하면 새 계정이 만들어질 수 있어요. Google로 계속할까요?")
        #expect(dialog.confirmTitle == "Google로 계속")
        #expect(dialog.role == .normal)
    }
}
