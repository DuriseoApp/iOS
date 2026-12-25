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
    @Test("FR-APP-01 AC6 서버 두 목록을 받아 합친다. Firebase가 없으면 Remote Config 자리는 비어 있다")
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

private final class Gateway: RemoteConfigGateway, @unchecked Sendable {
    let delay: Duration
    let ok: Bool
    let values: RemoteConfigValues
    let pushes: AsyncStream<Void>
    let push: AsyncStream<Void>.Continuation

    init(delay: Duration = .zero, ok: Bool = true, notices: String? = nil) {
        self.delay = delay
        self.ok = ok
        values = RemoteConfigValues(notices: notices.map { Data($0.utf8) }, rules: nil)
        (pushes, push) = AsyncStream<Void>.makeStream()
    }

    func fetchAndActivate() async -> Bool {
        try? await Task.sleep(for: delay)
        return ok
    }

    func currentValues() -> RemoteConfigValues { values }
    func updates() -> AsyncStream<Void> { pushes }
}

private let rcNotice = #"{"items":[{"id":"rc","closable":true,"title":"RC"}]}"#

@Suite("Remote Config와 합치기 (단위 9-2, D-176, D-190 ①)")
struct AppOpsRemoteConfigTests {
    @Test("FR-APP-01 AC6 Remote Config 값과 서버 값을 함께 낸다")
    func both() async {
        let snapshot = await AppOpsRepositoryImpl(remote: Remote(), gateway: Gateway(notices: rcNotice)).check()
        #expect(snapshot.remote.notices.map(\.id) == ["rc"])
        #expect(snapshot.server?.notices.map(\.id) == ["a"])
    }

    @Test("FR-APP-01 AC6 Remote Config 가져오기에 실패해도 마지막으로 활성화한 값을 쓴다")
    func fetchFails() async {
        let snapshot = await AppOpsRepositoryImpl(remote: Remote(fails: true), gateway: Gateway(ok: false, notices: rcNotice)).check()
        #expect(snapshot.remote.notices.map(\.id) == ["rc"])
        #expect(snapshot.server == nil)
    }

    @Test("D-190 ① 3초 안에 못 받은 Remote Config가 늦게 도착하면 changes로 알린다")
    func late() async {
        let repository = AppOpsRepositoryImpl(remote: Remote(), gateway: Gateway(delay: .milliseconds(300), notices: rcNotice), wait: .milliseconds(50))
        var changes = repository.changes().makeAsyncIterator()
        _ = await repository.check()
        let changed = await changes.next()
        #expect(changed?.remote.notices.map(\.id) == ["rc"])
        #expect(changed?.server == nil)
    }

    @Test("FR-APP-01 AC1 실시간 리스너가 활성화하면 changes로 알린다")
    func realtime() async {
        let gateway = Gateway(notices: rcNotice)
        let repository = AppOpsRepositoryImpl(remote: Remote(), gateway: gateway)
        var changes = repository.changes().makeAsyncIterator()
        gateway.push.yield(())
        #expect(await changes.next()?.remote.notices.map(\.id) == ["rc"])
    }
}
