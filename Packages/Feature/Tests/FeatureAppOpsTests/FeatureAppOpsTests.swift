import Domain
import Foundation
import os
import Testing
@testable import FeatureAppOps

private final class Repo: AppOpsRepository, @unchecked Sendable {
    private let state: OSAllocatedUnfairLock<[AppOpsSnapshot]>
    private let last: AppOpsSnapshot
    init(_ snapshots: [AppOpsSnapshot]) {
        state = OSAllocatedUnfairLock(initialState: snapshots)
        last = snapshots.last ?? AppOpsSnapshot(remote: .empty, server: nil)
    }
    func check() async -> AppOpsSnapshot { state.withLock { $0.isEmpty ? last : $0.removeFirst() } }
}

private final class Signals: ForceUpdateSignals, @unchecked Sendable {
    private let state = OSAllocatedUnfairLock<(ForceUpdateSignal?, [AsyncStream<ForceUpdateSignal>.Continuation])>(initialState: (nil, []))
    var current: ForceUpdateSignal? { state.withLock { $0.0 } }
    func received(_ signal: ForceUpdateSignal) {
        let listeners = state.withLock { s -> [AsyncStream<ForceUpdateSignal>.Continuation] in
            s.0 = signal
            return s.1
        }
        listeners.forEach { $0.yield(signal) }
    }
    func clear() { state.withLock { $0.0 = nil } }
    func updates() -> AsyncStream<ForceUpdateSignal> {
        let (stream, continuation) = AsyncStream<ForceUpdateSignal>.makeStream()
        state.withLock { $0.1.append(continuation) }
        return stream
    }
}

private final class Hidden: PopupHiddenTodayStore, @unchecked Sendable {
    private let state = OSAllocatedUnfairLock(initialState: HiddenTodayIds.none)
    func hiddenIds(today: LocalDate) -> HiddenTodayIds { state.withLock { $0 } }
    func hideToday(_ space: PopupIdSpace, id: String, today: LocalDate) {
        state.withLock { if space == .notice { $0.notices.insert(id) } else { $0.rules.insert(id) } }
    }
}

private struct Images: PopupImageLoading {
    func prefetch(_ url: String) async -> Bool { true }
    func cached(_ url: String) -> Data? { nil }
}

private struct Clock: AppClock {
    var now: Date { Date(timeIntervalSince1970: 1_800_000_000) }
}

private func notice(_ id: String, closable: Bool = true, link: Bool = false) -> AppNotice {
    AppNotice(id: id, closable: closable, title: id, body: nil, image: .none, imageAlt: nil, link: link ? PopupLink(text: "보기", url: "https://a.com") : nil, platform: nil, startsAt: nil, endsAt: nil)
}

private func server(_ notices: [AppNotice], _ rules: [AppUpdateRule] = []) -> AppOpsSnapshot {
    AppOpsSnapshot(remote: .empty, server: AppOpsData(notices: notices, rules: rules))
}

private let storeURL = URL(string: "itms-apps://apps.apple.com/app/id1")!

@MainActor
private func make(_ snapshots: [AppOpsSnapshot], signals: Signals = Signals()) -> AppPopupStore {
    let coordinator = AppPopupCoordinator(repository: Repo(snapshots), hiddenStore: Hidden(), forceSignals: signals, images: Images(), environment: AppEnvironment(build: 10, osVersion: 17), clock: Clock())
    return AppPopupStore(coordinator: coordinator, forceSignals: signals, appStoreURL: storeURL)
}

@MainActor
private func settle(_ store: AppPopupStore) async {
    for _ in 0..<5 {
        await store.waitForWork()
        await Task.yield()
    }
}

@MainActor
@Suite("SCR-APP-01·02 팝업 (FR-APP-01·02)")
struct AppPopupStoreTests {
    @Test("FR-APP-01 AC1 실행 때 확인해 띄우고, [확인]은 닫고 다음 것을 보인다")
    func launchAndConfirm() async {
        let store = make([server([notice("a"), notice("b")])])
        store.send(.launched)
        await settle(store)
        #expect(store.popup?.id == "a")
        store.send(.tapConfirm)
        #expect(store.popup == nil)
        await settle(store)
        #expect(store.popup?.id == "b")
    }

    @Test("D-179 [오늘 하루 안 보기]는 다시 확인해도 그 id를 띄우지 않는다")
    func hideToday() async {
        let store = make([server([notice("a")])])
        store.send(.launched)
        await settle(store)
        store.send(.tapHideToday)
        await settle(store)
        #expect(store.popup == nil)
        store.send(.returned)
        await settle(store)
        #expect(store.popup == nil)
    }

    @Test("FR-APP-01 AC2 앱을 막는 공지는 닫히지 않고, 내려가면 돌아올 때 닫힌다 (iOS는 [앱 종료] 없음)")
    func block() async {
        let store = make([server([notice("block", closable: false)]), server([])])
        store.send(.launched)
        await settle(store)
        store.send(.tapConfirm)
        store.send(.tapHideToday)
        #expect(store.popup?.id == "block")
        store.send(.returned)
        await settle(store)
        #expect(store.popup == nil)
    }

    @Test("D-190 ③ 링크로 나갔다 돌아온 한 번은 다시 확인하지 않는다")
    func linkReturn() async {
        let store = make([server([notice("a", link: true)]), server([])])
        store.send(.launched)
        await settle(store)
        store.send(.tapLink)
        var iterator = store.effects.makeAsyncIterator()
        #expect(await iterator.next() == .open(URL(string: "https://a.com")!, isLink: true))
        store.send(.returned)
        await settle(store)
        #expect(store.popup?.id == "a")
        store.send(.returned)
        await settle(store)
        #expect(store.popup == nil)
    }

    @Test("Q-26 ② [업데이트]는 App Store 앱 페이지를 열고 팝업은 그대로")
    func update() async {
        let rule = AppUpdateRule(id: "r", mode: .force, platform: .ios, build: .lte(10), os: nil, title: "t", body: nil, image: .preset(.update), imageAlt: nil)
        let store = make([server([], [rule])])
        store.send(.launched)
        await settle(store)
        #expect(store.popup?.kind == .forceUpdate)
        store.send(.tapUpdate)
        var iterator = store.effects.makeAsyncIterator()
        #expect(await iterator.next() == .open(storeURL, isLink: false))
        store.send(.tapClose)
        #expect(store.popup?.kind == .forceUpdate)
    }

    @Test("FR-APP-02 AC6 426을 받으면 지금 팝업 위에 강제 업데이트를 바로 띄운다")
    func forced() async {
        let signals = Signals()
        let store = make([server([notice("a")])], signals: signals)
        store.send(.launched)
        await settle(store)
        #expect(store.popup?.id == "a")
        signals.received(.fromDetails(ruleId: "r", title: nil, body: nil, image: nil, imageAlt: nil))
        for _ in 0..<50 where store.popup?.kind != .forceUpdate { await Task.yield() }
        #expect(store.popup?.kind == .forceUpdate)
        #expect(store.popup?.image == .preset(.update))
    }
}

private final class LiveRepo: AppOpsRepository, @unchecked Sendable {
    let stream: AsyncStream<AppOpsSnapshot>
    let continuation: AsyncStream<AppOpsSnapshot>.Continuation
    init() { (stream, continuation) = AsyncStream<AppOpsSnapshot>.makeStream() }
    func check() async -> AppOpsSnapshot { AppOpsSnapshot(remote: .empty, server: AppOpsData(notices: [], rules: [])) }
    func changes() -> AsyncStream<AppOpsSnapshot> { stream }
}

@MainActor
@Suite("Remote Config 변경 (단위 9-2)")
struct AppPopupStoreRemoteTests {
    @Test("FR-APP-01 AC1 앱을 쓰는 중에 Remote Config 값이 바뀌면 바로 띄우고, 사라지면 닫는다")
    func liveChange() async {
        let repo = LiveRepo()
        let signals = Signals()
        let coordinator = AppPopupCoordinator(repository: repo, hiddenStore: Hidden(), forceSignals: signals, images: Images(), environment: AppEnvironment(build: 10, osVersion: 17), clock: Clock())
        let store = AppPopupStore(coordinator: coordinator, forceSignals: signals, appStoreURL: storeURL)
        store.send(.launched)
        await settle(store)
        #expect(store.popup == nil)
        repo.continuation.yield(AppOpsSnapshot(remote: AppOpsData(notices: [notice("rc", closable: false)], rules: []), server: nil))
        for _ in 0..<100 where store.popup == nil { await Task.yield() }
        #expect(store.popup?.id == "rc")
        repo.continuation.yield(AppOpsSnapshot(remote: .empty, server: nil))
        for _ in 0..<100 where store.popup != nil { await Task.yield() }
        #expect(store.popup == nil)
    }
}
