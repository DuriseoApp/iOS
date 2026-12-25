import Foundation
import os
import Testing
@testable import Domain

final class FakeAppOpsRepository: AppOpsRepository, @unchecked Sendable {
    private let state = OSAllocatedUnfairLock(initialState: [AppOpsSnapshot]())
    private let fallback: AppOpsSnapshot

    init(_ snapshots: [AppOpsSnapshot]) {
        fallback = snapshots.last ?? AppOpsSnapshot(remote: .empty, server: nil)
        state.withLock { $0 = snapshots }
    }

    func check() async -> AppOpsSnapshot {
        state.withLock { $0.isEmpty ? fallback : $0.removeFirst() }
    }
}

final class FakeForceSignals: ForceUpdateSignals, @unchecked Sendable {
    private let state = OSAllocatedUnfairLock<ForceUpdateSignal?>(initialState: nil)
    var current: ForceUpdateSignal? { state.withLock { $0 } }
    func received(_ signal: ForceUpdateSignal) { state.withLock { $0 = signal } }
    func clear() { state.withLock { $0 = nil } }
    func updates() -> AsyncStream<ForceUpdateSignal> { AsyncStream { $0.finish() } }
}

final class FakeHiddenStore: PopupHiddenTodayStore, @unchecked Sendable {
    private let state = OSAllocatedUnfairLock(initialState: [LocalDate: HiddenTodayIds]())
    func hiddenIds(today: LocalDate) -> HiddenTodayIds { state.withLock { $0[today] ?? .none } }
    func hideToday(_ space: PopupIdSpace, id: String, today: LocalDate) {
        state.withLock {
            var ids = $0[today] ?? .none
            if space == .notice { ids.notices.insert(id) } else { ids.rules.insert(id) }
            $0[today] = ids
        }
    }
}

struct FakeImages: PopupImageLoading {
    var succeeds: Bool
    func prefetch(_ url: String) async -> Bool { succeeds }
    func cached(_ url: String) -> Data? { succeeds ? Data([1]) : nil }
}

struct FixedOpsClock: AppClock {
    let now: Date
}

@MainActor
@Suite("팝업 조정자 (D-178, D-179, D-190, Q-23)")
struct AppPopupCoordinatorTests {
    private func make(_ snapshots: [AppOpsSnapshot], force: FakeForceSignals = FakeForceSignals(), hidden: FakeHiddenStore = FakeHiddenStore(), images: Bool = true) -> AppPopupCoordinator {
        AppPopupCoordinator(repository: FakeAppOpsRepository(snapshots), hiddenStore: hidden, forceSignals: force, images: FakeImages(succeeds: images), environment: opsEnv, clock: FixedOpsClock(now: opsNow), timeZone: { TimeZone(identifier: "Asia/Seoul")! })
    }

    private func server(_ notices: [AppNotice], _ rules: [AppUpdateRule] = []) -> AppOpsSnapshot {
        AppOpsSnapshot(remote: .empty, server: AppOpsData(notices: notices, rules: rules))
    }

    @Test("D-179 [확인]은 이번에만 닫고 다음 것을 보이며, 다시 확인하면 다시 뜬다")
    func dismissForNow() async {
        let coordinator = make([server([notice("a"), notice("b")])])
        let first = await coordinator.check(isLaunch: true)
        #expect(first?.id == "a")
        coordinator.dismissForNow(first!)
        #expect(await coordinator.next()?.id == "b")
        #expect(await coordinator.check(isLaunch: false)?.id == "a")
    }

    @Test("D-179 오늘 하루 안 보기는 그 id만 오늘 숨긴다")
    func hideToday() async {
        let coordinator = make([server([notice("a"), notice("b")])])
        let first = await coordinator.check(isLaunch: true)
        coordinator.hideToday(first!)
        #expect(await coordinator.check(isLaunch: false)?.id == "b")
    }

    @Test("FR-APP-01 AC2 강제·앱을 막는 공지는 닫거나 숨겨도 그대로다")
    func cannotDismissBlock() async {
        let coordinator = make([server([notice("block", closable: false)])])
        let block = await coordinator.check(isLaunch: true)!
        coordinator.dismissForNow(block)
        coordinator.hideToday(block)
        #expect(await coordinator.next()?.id == "block")
    }

    @Test("D-190 ④ 돌아올 때 서버를 못 받으면 떠 있던 서버 공지를 닫지 않는다")
    func keepOnServerFailure() async {
        let coordinator = make([server([notice("a")]), AppOpsSnapshot(remote: .empty, server: nil)])
        let shown = await coordinator.check(isLaunch: true)
        #expect(shown?.id == "a")
        #expect(await coordinator.check(isLaunch: false, current: shown)?.id == "a")
    }

    @Test("FR-APP-01 AC7 받은 서버 목록에 없으면 닫는다")
    func closeWhenGone() async {
        let coordinator = make([server([notice("a")]), server([])])
        let shown = await coordinator.check(isLaunch: true)
        #expect(await coordinator.check(isLaunch: false, current: shown) == nil)
    }

    @Test("D-190 ② 426 팝업은 서버 목록에 그 규칙이 없고 다른 강제도 없을 때만 닫는다")
    func forcedLifetime() async {
        let force = FakeForceSignals()
        force.received(.fromDetails(ruleId: "f", title: "426", body: nil, image: nil, imageAlt: nil))
        let coordinator = make([AppOpsSnapshot(remote: .empty, server: nil), server([], [rule("f", mode: .force, build: .gte(999))]), server([])], force: force)
        #expect(await coordinator.check(isLaunch: true)?.title == "426")
        // 목록에 같은 id가 있으면(이 앱에 안 맞아도) 유지
        #expect(await coordinator.check(isLaunch: false)?.title == "426")
        #expect(await coordinator.check(isLaunch: false) == nil)
        #expect(force.current == nil)
    }

    @Test("Q-23 웹 이미지를 받지 못하면 이미지 없이 띄운다")
    func imageFails() async {
        let withImage = AppNotice(id: "a", closable: true, title: "제목", body: nil, image: .web("https://x.com/a.png"), imageAlt: nil, link: nil, platform: nil, startsAt: nil, endsAt: nil)
        #expect(await make([server([withImage])], images: false).check(isLaunch: true)?.image == PopupImage.none)
        #expect(await make([server([withImage])], images: true).check(isLaunch: true)?.image == .web("https://x.com/a.png"))
    }
}

final class ChangingRepository: AppOpsRepository, @unchecked Sendable {
    let first: AppOpsSnapshot
    let stream: AsyncStream<AppOpsSnapshot>
    let continuation: AsyncStream<AppOpsSnapshot>.Continuation

    init(first: AppOpsSnapshot) {
        self.first = first
        (stream, continuation) = AsyncStream<AppOpsSnapshot>.makeStream()
    }

    func check() async -> AppOpsSnapshot { first }
    func changes() -> AsyncStream<AppOpsSnapshot> { stream }
}

@MainActor
@Suite("Remote Config 변경 (단위 9-2, D-178)")
struct AppPopupCoordinatorChangeTests {
    @Test("FR-APP-01 AC1 값이 바뀌면 마지막으로 받은 서버 값과 합쳐 다시 고른다")
    func remoteChange() async {
        let repository = ChangingRepository(first: AppOpsSnapshot(remote: .empty, server: AppOpsData(notices: [notice("server")], rules: [])))
        let coordinator = AppPopupCoordinator(repository: repository, hiddenStore: FakeHiddenStore(), forceSignals: FakeForceSignals(), images: FakeImages(succeeds: true), environment: opsEnv, clock: FixedOpsClock(now: opsNow))
        #expect(await coordinator.check(isLaunch: true)?.id == "server")
        var changes = coordinator.changes().makeAsyncIterator()
        // Remote Config에 앱을 막는 공지가 생김 → 앞 순서라 바뀐다
        repository.continuation.yield(AppOpsSnapshot(remote: AppOpsData(notices: [notice("block", closable: false)], rules: []), server: nil))
        #expect(await changes.next()??.id == "block")
        // 그 항목이 사라지면 서버 공지로 돌아온다 (서버 값은 마지막으로 받은 것)
        repository.continuation.yield(AppOpsSnapshot(remote: .empty, server: nil))
        #expect(await changes.next()??.id == "server")
    }
}
