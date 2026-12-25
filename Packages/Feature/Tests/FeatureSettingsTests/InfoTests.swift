import CoreDesignSystem
import Domain
import Foundation
import Testing
@testable import FeatureSettings

private let info = AppInfo(version: "1.2.0", build: "120", osVersion: "17.4.1", deviceModel: "iPhone15,2")

@MainActor
@Suite("SCR-SET-01 정보 (FR-SET-02)")
struct MenuInfoTests {
    private func make() -> MenuStore {
        MenuStore(auth: FakeAuthRepository(signedIn: true), me: FakeMeRepository(me: SampleMe.make(guest: false)), couple: FakeCoupleRepository(), clock: FixedClock(Date(timeIntervalSince1970: 1_792_218_600)), appInfo: info)
    }

    @Test("FR-SET-02 AC5 튜토리얼 다시 보기는 메뉴를 닫고 튜토리얼을 다시 보여 준다 (D-169)")
    func tutorial() async {
        let store = make()
        store.send(.tapTutorial)
        var iterator = store.effects.makeAsyncIterator()
        #expect(await iterator.next() == .replayTutorial)
    }

    @Test("FR-SET-02 AC1 AC6 문의하기는 받는 주소·제목·세 줄 본문으로 메일 앱을 연다")
    func contact() async throws {
        let store = make()
        store.send(.tapContact)
        var iterator = store.effects.makeAsyncIterator()
        guard case .openMail(let url) = await iterator.next() else {
            Issue.record("메일을 열지 않았어요")
            return
        }
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        #expect(components.scheme == "mailto")
        #expect(components.path == "jucoding99@gmail.com")
        let query = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        #expect(query["subject"] == "[둘이서 문의]")
        #expect(query["body"] == "앱 버전: 1.2.0\niOS 버전: 17.4.1\n기기 모델: iPhone15,2")
    }

    @Test("FR-SET-02 AC1 메일 앱이 없으면 다이얼로그, [복사]는 주소를 복사하고 닫는다 (D-150, D-159)")
    func mailUnavailable() async {
        let store = make()
        store.send(.mailUnavailable)
        #expect(store.state.isMailDialogOpen)
        #expect(MailDialog.content.detail == "jucoding99@gmail.com")
        #expect(MailDialog.content.title == "메일 앱을 열 수 없어요")
        #expect(MailDialog.content.cancelTitle == "닫기")
        #expect(MailDialog.content.confirmTitle == "복사")
        store.send(.copyMailAddress)
        #expect(!store.state.isMailDialogOpen)
        var iterator = store.effects.makeAsyncIterator()
        #expect(await iterator.next() == .copy("jucoding99@gmail.com"))
    }

    @Test("FR-SET-02 AC1 [닫기]는 다이얼로그만 닫는다")
    func dismissMail() {
        let store = make()
        store.send(.mailUnavailable)
        store.send(.dismissMailDialog)
        #expect(!store.state.isMailDialogOpen)
    }

    @Test("FR-SET-02 AC2 이용약관 · 개인정보처리방침은 개인정보처리방침 페이지를 연다 (D-154)")
    func terms() async {
        let store = make()
        store.send(.tapTerms)
        var iterator = store.effects.makeAsyncIterator()
        #expect(await iterator.next() == .openURL(URL(string: "https://juco-io.notion.site/41e5430a43d18054aba8fcbd4cf6c515")!))
    }

    @Test("FR-SET-02 AC3 오픈소스 라이선스는 SCR-SET-05로")
    func licenses() async {
        let store = make()
        store.send(.tapLicenses)
        var iterator = store.effects.makeAsyncIterator()
        #expect(await iterator.next() == .openLicenses)
    }

    @Test("FR-SET-02 AC6 앱 정보 카드는 버전만 (iOS)")
    func appInfo() {
        let store = make()
        #expect(store.state.appInfo.version == "1.2.0")
        #expect(store.state.appInfo.versionLine == "버전 1.2.0 (120)")
    }
}

@MainActor
@Suite("SCR-SET-05 오픈소스 라이선스 (FR-SET-02 AC3, D-152)")
struct LicensesTests {
    @Test("FR-SET-02 AC3 넣어 둔 목록: 라이브러리 이름순, 글꼴 두 개가 끝")
    func catalog() {
        let entries = LicenseCatalog.load()
        let names = entries.map(\.name)
        #expect(names.suffix(2) == ["IBM Plex Sans KR", "IBM Plex Mono"])
        #expect(entries.suffix(2).allSatisfy { $0.license == "SIL OFL 1.1" && $0.body.contains("SIL OPEN FONT LICENSE") })
        let libraries = Array(names.dropLast(2))
        #expect(libraries == libraries.sorted { $0.lowercased() < $1.lowercased() })
        #expect(libraries.contains("GRDB"))
        #expect(libraries.contains("GoogleSignIn"))
        #expect(libraries.contains("KakaoOpenSDK"))
        #expect(entries.allSatisfy { !$0.body.isEmpty })
    }

    @Test("SCR-SET-05 이름순은 대소문자를 가리지 않는다")
    func ordering() {
        let ordered = LicenseCatalog.ordered(
            libraries: [LicenseEntry(name: "grdb", license: "MIT", body: "x"), LicenseEntry(name: "Alamofire", license: "MIT", body: "x")],
            fonts: [LicenseEntry(name: "IBM Plex Mono", license: "SIL OFL 1.1", body: "x")]
        )
        #expect(ordered.map(\.name) == ["Alamofire", "grdb", "IBM Plex Mono"])
    }

    @Test("SCR-SET-05 행을 누르면 펼치고 다시 누르면 접는다. 한 번에 하나만 (D-159)")
    func toggle() {
        let store = LicensesStore(entries: [LicenseEntry(name: "A", license: "MIT", body: "a"), LicenseEntry(name: "B", license: "MIT", body: "b")])
        store.send(.toggle("A"))
        #expect(store.state.expanded == "A")
        store.send(.toggle("B"))
        #expect(store.state.expanded == "B")
        store.send(.toggle("B"))
        #expect(store.state.expanded == nil)
    }
}
