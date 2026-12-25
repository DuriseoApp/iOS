import Foundation

/// 두 곳의 값 → 지금 띄울 팝업 하나 → (필요하면) 이미지 미리 받기까지 묶는다 (D-178, D-179, D-190, Q-23, FR-APP-01·02).
/// 화면(FeatureAppOps)이 확인 시점(실행·돌아올 때·Remote Config 변경·426)마다 부른다.
///
/// 이미지 기다리는 시간 (Q-23): 앱 실행 때는 확인을 시작한 때부터 합쳐 3초, 그 밖은 이미지만 3초.
/// 못 받으면 이미지 없는 팝업으로 돌려준다(이미지만 넣은 팝업은 화면이 `imageAlt`를 제목 자리에 쓴다)
@MainActor
public final class AppPopupCoordinator {
    /// 서버를 기다리는 시간 (API.md 4.9 2단계)
    public nonisolated static let serverWait: Duration = .seconds(3)
    /// 앱 실행 때 확인을 시작한 때부터 이미지까지 합쳐 기다리는 시간 (Q-23)
    public nonisolated static let launchBudget: Duration = .seconds(3)
    /// 그 밖의 때 이미지만 기다리는 시간 (Q-23)
    public nonisolated static let imageBudget: Duration = .seconds(3)

    private let repository: any AppOpsRepository
    private let hiddenStore: any PopupHiddenTodayStore
    private let forceSignals: any ForceUpdateSignals
    private let images: any PopupImageLoading
    private let environment: AppEnvironment
    private let clock: any AppClock
    private let timeZone: @Sendable () -> TimeZone
    private let uptime: @Sendable () -> ContinuousClock.Instant

    /// [확인]·[닫기]로 이번에만 닫은 팝업
    private var dismissed: Set<PopupIdentity> = []
    private var lastSnapshot: AppOpsSnapshot?
    /// 마지막으로 **받은** 서버 값 (실패한 확인은 덮지 않는다)
    private var lastReceivedServer: AppOpsData?

    public init(
        repository: any AppOpsRepository,
        hiddenStore: any PopupHiddenTodayStore,
        forceSignals: any ForceUpdateSignals,
        images: any PopupImageLoading,
        environment: AppEnvironment,
        clock: any AppClock,
        timeZone: @escaping @Sendable () -> TimeZone = { .current },
        uptime: @escaping @Sendable () -> ContinuousClock.Instant = { ContinuousClock.now }
    ) {
        self.repository = repository
        self.hiddenStore = hiddenStore
        self.forceSignals = forceSignals
        self.images = images
        self.environment = environment
        self.clock = clock
        self.timeZone = timeZone
        self.uptime = uptime
    }

    /// 426 강제 신호가 아직 남아 있는지. 화면이 낡은 결과로 강제 팝업을 덮지 않게 볼 때 쓴다
    public var hasForceSignal: Bool { forceSignals.current != nil }

    /// 확인 한 번. 띄울 팝업이 없으면 nil.
    /// - Parameters:
    ///   - isLaunch: 앱 실행 때인지. 돌아올 때는 false
    ///   - current: 지금 떠 있는 팝업. 서버 값을 못 받은 확인에서 서버에만 있던 떠 있는 팝업이 바뀌지 않게 한다 (D-190 ④)
    public func check(isLaunch: Bool, current: AppPopup? = nil) async -> AppPopup? {
        // [확인]·[닫기]는 "이번만"이라 실행·돌아올 때 다시 확인하면 그 팝업이 다시 뜬다 (D-179)
        dismissed = []
        let start = uptime()
        let snapshot = await repository.check()
        lastSnapshot = snapshot
        if let server = snapshot.server { lastReceivedServer = server }
        let budget = isLaunch ? Self.launchBudget - (uptime() - start) : Self.imageBudget
        // 426 팝업을 닫아도 되는지는 방금 받은 서버 목록으로만 판단한다 (D-190 ②)
        return await present(snapshot, imageBudget: budget, allowCloseForced: true, keep: current)
    }

    /// [확인]·[닫기]: 이번에만 닫는다. 강제 업데이트·앱을 막는 공지는 닫을 수 없어 아무것도 하지 않는다
    public func dismissForNow(_ popup: AppPopup) {
        guard popup.kind.canHideToday else { return }
        dismissed.insert(popup.identity)
    }

    /// [오늘 하루 안 보기]. 숨길 수 없는 종류나 `id`가 없는 팝업이면 아무것도 하지 않는다
    public func hideToday(_ popup: AppPopup) {
        guard popup.kind.canHideToday, let id = popup.id else { return }
        hiddenStore.hideToday(popup.kind.idSpace, id: id, today: today())
    }

    /// 마지막으로 읽은 값으로 다음 팝업을 다시 고른다 (서버를 부르지 않는다). 닫거나 숨긴 뒤 다음 순서를 보일 때 쓴다
    public func next() async -> AppPopup? {
        guard let snapshot = lastSnapshot else { return nil }
        return await present(snapshot, imageBudget: Self.imageBudget)
    }

    /// Remote Config 값이 바뀔 때마다 다시 고른 팝업 (이미지는 3초까지). 이번에 닫은 팝업은 빼고 고른다.
    /// 서버를 못 받은 상태여도 마지막으로 받은 서버 값과 합친다 (서버에만 있는 공지를 내려간 것으로 보지 않는다).
    /// 426 팝업을 닫는 일은 새로 받은 서버 목록으로 하는 `check`에서만 한다 (D-190 ②)
    public func changes() -> AsyncStream<AppPopup?> {
        let source = repository.changes()
        let (stream, continuation) = AsyncStream<AppPopup?>.makeStream()
        let task = Task { [weak self] in
            for await changed in source {
                guard let self else { break }
                let snapshot = changed.server == nil ? AppOpsSnapshot(remote: changed.remote, server: lastReceivedServer) : changed
                lastSnapshot = snapshot
                continuation.yield(await present(snapshot, imageBudget: Self.imageBudget))
            }
            continuation.finish()
        }
        continuation.onTermination = { _ in task.cancel() }
        return stream
    }

    /// 426으로 받은 강제 업데이트 팝업 (이미지는 3초까지)
    public func forceUpdatePopup(_ signal: ForceUpdateSignal) async -> AppPopup {
        await withImageReady(signal.toPopup(), budget: Self.imageBudget)
    }

    private func present(_ snapshot: AppOpsSnapshot, imageBudget: Duration, allowCloseForced: Bool = false, keep: AppPopup? = nil) async -> AppPopup? {
        let now = clock.now
        let hidden = hiddenStore.hiddenIds(today: today())
        var forced = forceSignals.current
        if allowCloseForced, let signal = forced, shouldCloseForced(signal, snapshot: snapshot, now: now, hidden: hidden) {
            forceSignals.clear()
            forced = nil
        }
        let popup = AppPopupResolver.resolveAll(remote: snapshot.remote, server: snapshot.server, env: environment, now: now, hidden: hidden, forced: forced)
            .first { !dismissed.contains($0.identity) }
        if let keep, snapshot.server == nil, keepStillValid(keep, snapshot: snapshot, now: now, hidden: hidden, forced: forced, picked: popup) {
            return keep
        }
        guard let popup else { return nil }
        return await withImageReady(popup, budget: imageBudget)
    }

    /// 서버 값을 못 받았을 때, 떠 있던 팝업이 마지막으로 받은 서버 값까지 합치면 아직 유효하고 새로 고른 것에 밀리지 않으면 그대로 둔다
    private func keepStillValid(_ keep: AppPopup, snapshot: AppOpsSnapshot, now: Date, hidden: HiddenTodayIds, forced: ForceUpdateSignal?, picked: AppPopup?) -> Bool {
        if let picked, picked.kind.order < keep.kind.order { return false }
        let withOldServer = AppPopupResolver.resolveAll(remote: snapshot.remote, server: lastReceivedServer, env: environment, now: now, hidden: hidden, forced: forced)
        return withOldServer.contains { $0.identity == keep.identity && !dismissed.contains($0.identity) }
    }

    /// 426으로 띄운 강제 팝업은 서버 목록을 받았는데 그 `ruleId` 규칙이 없고 다른 강제 규칙도 없을 때만 닫는다 (D-190 ②)
    private func shouldCloseForced(_ forced: ForceUpdateSignal, snapshot: AppOpsSnapshot, now: Date, hidden: HiddenTodayIds) -> Bool {
        guard let server = snapshot.server else { return false }
        if let ruleId = forced.ruleId, server.rules.contains(where: { $0.id == ruleId }) { return false }
        let others = AppPopupResolver.resolveAll(remote: snapshot.remote, server: server, env: environment, now: now, hidden: hidden, forced: nil)
        return !others.contains { $0.kind == .forceUpdate }
    }

    /// `https://` 이미지를 `budget` 안에 받으면 그대로, 못 받으면 이미지 없는 팝업으로
    private func withImageReady(_ popup: AppPopup, budget: Duration) async -> AppPopup {
        guard case .web(let url) = popup.image else { return popup }
        let images = self.images
        guard budget > .zero, await withTimeout(budget, { await images.prefetch(url) }) == true else {
            return popup.withoutImage()
        }
        return popup
    }

    private func today() -> LocalDate {
        LocalDate.on(clock.now, in: timeZone())
    }
}

/// `operation`이 `limit` 안에 끝나면 그 값, 아니면 nil (끝나지 않은 일은 취소한다)
public func withTimeout<T: Sendable>(_ limit: Duration, _ operation: @escaping @Sendable () async -> T) async -> T? {
    await withTaskGroup(of: T?.self) { group in
        group.addTask { await operation() }
        group.addTask {
            try? await Task.sleep(for: limit)
            return nil
        }
        let first = await group.next() ?? nil
        group.cancelAll()
        return first
    }
}
