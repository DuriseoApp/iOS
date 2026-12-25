import DataRemote
import Domain
import Foundation
import Testing
@testable import DataRepository

private struct Remote: AppOpsRemote {
    var delay: Duration = .zero
    var fails = false

    func notices() async throws(DataError) -> [AppNotice] {
        try? await Task.sleep(for: delay)
        if fails { throw .offline }
        return [AppNotice(id: "a", closable: true, title: "t", body: nil, image: .none, imageAlt: nil, link: nil, platform: nil, startsAt: nil, endsAt: nil)]
    }

    func rules() async throws(DataError) -> [AppUpdateRule] {
        try? await Task.sleep(for: delay)
        return []
    }
}

@Suite("운영 값 원천 (API.md 4.9 2단계)")
struct AppOpsRepositoryTests {
    @Test("FR-APP-01 AC6 서버 두 목록을 받아 합친다. Remote Config 자리는 비어 있다(9-1)")
    func received() async {
        let snapshot = await AppOpsRepositoryImpl(remote: Remote()).check()
        #expect(snapshot.server?.notices.map(\.id) == ["a"])
        #expect(snapshot.remote == .empty)
    }

    @Test("FR-APP-01 AC6 실패하면 서버 값 없음")
    func failure() async {
        #expect(await AppOpsRepositoryImpl(remote: Remote(fails: true)).check().server == nil)
    }

    @Test("FR-APP-01 AC6 시간 제한을 넘기면 기다리지 않고 서버 값 없음")
    func timeout() async {
        let snapshot = await AppOpsRepositoryImpl(remote: Remote(delay: .seconds(5)), wait: .milliseconds(100)).check()
        #expect(snapshot.server == nil)
    }
}
