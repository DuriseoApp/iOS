import Domain
import Foundation
import Observation

/// 앱 전체 공지·업데이트 팝업 (SCR-APP-01·02, FR-APP-01·02, D-178·D-179·D-190). 판단은 `AppPopupCoordinator`가 하고
/// 이 Store는 확인 시점과 버튼 동작을 잇는다.
///
/// 확인 시점 (D-178): 앱 실행(`launched`), 앱으로 돌아올 때(`returned`), Remote Config 값이 바뀔 때, 서버가 426을 줄 때.
/// 새로 고른 결과가 지금 팝업과 다르면 바꾸고(앞 순서가 생기면 바뀜), 없으면 닫는다(떠 있던 공지가 내려감).
/// iOS는 [앱 종료]가 없고(Q-26 ③) 뒤로 가기도 없다
@MainActor @Observable
public final class AppPopupStore {
    public private(set) var popup: AppPopup?
    public let effects: AsyncStream<AppPopupEffect>

    private let coordinator: AppPopupCoordinator
    private let forceSignals: any ForceUpdateSignals
    private let appStoreURL: URL
    private let effectContinuation: AsyncStream<AppPopupEffect>.Continuation
    @ObservationIgnored private var started = false
    @ObservationIgnored private var checkTask: Task<Void, Never>?
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var listenTask: Task<Void, Never>?
    @ObservationIgnored private var changesTask: Task<Void, Never>?
    /// 링크 버튼으로 앱을 나갔다 돌아오는 한 번은 "앱으로 돌아옴" 확인으로 세지 않는다 (D-190 ③)
    @ObservationIgnored private var skipNextReturn = false
    /// 결과 순번. 실행·돌아올 때 확인은 시작할 때, 426·다음 팝업은 도착할 때 번호를 받는다.
    /// 이미 나중 번호의 결과를 보인 뒤에 도착한 이전 번호의 결과는 버린다 (늦게 끝난 확인이 426 강제를 덮지 않게)
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var appliedGeneration = 0

    public init(coordinator: AppPopupCoordinator, forceSignals: any ForceUpdateSignals, appStoreURL: URL) {
        self.coordinator = coordinator
        self.forceSignals = forceSignals
        self.appStoreURL = appStoreURL
        (effects, effectContinuation) = AsyncStream.makeStream()
    }

    deinit {
        checkTask?.cancel()
        tasks.forEach { $0.cancel() }
        listenTask?.cancel()
        changesTask?.cancel()
        effectContinuation.finish()
    }

    public func send(_ intent: AppPopupIntent) {
        switch intent {
        case .launched:
            guard !started else { return }
            started = true
            check(isLaunch: true)
            // 앱을 쓰는 중에 Remote Config 값이 바뀌면 바로 다시 고른다 (FR-APP-01 AC1, D-178)
            let changes = coordinator.changes()
            changesTask = Task { [weak self] in
                for await next in changes {
                    guard let self else { return }
                    generation += 1
                    apply(generation, next)
                }
            }
            let updates = forceSignals.updates()
            listenTask = Task { [weak self] in
                for await signal in updates {
                    guard let self else { return }
                    let shown = await coordinator.forceUpdatePopup(signal)
                    generation += 1
                    apply(generation, shown)
                }
            }
        case .returned:
            guard started else { return }
            if skipNextReturn {
                skipNextReturn = false
            } else if checkTask == nil {
                check(isLaunch: false)
            }
        case .tapConfirm, .tapClose:
            guard let popup, popup.kind.canHideToday else { return }
            coordinator.dismissForNow(popup)
            closeThenShowNext()
        case .tapHideToday:
            guard let popup, popup.kind.canHideToday else { return }
            coordinator.hideToday(popup)
            closeThenShowNext()
        case .tapLink:
            guard let link = popup?.link, let url = URL(string: link.url) else { return }
            skipNextReturn = true
            effectContinuation.yield(.open(url, isLink: true))
        case .linkOpenFailed:
            // 열 앱이 없어 나가지 못했다: 돌아옴이 없으니 건너뛰기를 거둔다
            skipNextReturn = false
        case .tapUpdate:
            guard let popup, popup.kind == .forceUpdate || popup.kind == .recommendUpdate else { return }
            // App Store 앱 페이지 (D-191, Q-26 ②). 팝업은 그대로 둔다(돌아오면 다시 확인한다)
            effectContinuation.yield(.open(appStoreURL, isLink: false))
        }
    }

    private func check(isLaunch: Bool) {
        generation += 1
        let gen = generation
        // 지금 떠 있는 팝업을 알려 준다: 서버를 못 받은 확인이 서버에만 있던 떠 있는 팝업을 바꾸지 않게 (D-190 ④)
        let current = popup
        checkTask = Task { [weak self] in
            guard let self else { return }
            let result = await coordinator.check(isLaunch: isLaunch, current: current)
            apply(gen, result)
            checkTask = nil
        }
    }

    /// 먼저 지금 팝업을 내리고(다음 팝업 이미지를 받는 동안 기다리지 않는다, 버튼 중복 누름도 막힌다) 다음 것은 받은 뒤 보인다
    private func closeThenShowNext() {
        popup = nil
        tasks.removeAll { $0.isCancelled }
        tasks.append(Task { [weak self] in
            guard let self else { return }
            let next = await coordinator.next()
            generation += 1
            apply(generation, next)
        })
    }

    /// 이미 나중 번호의 결과를 보였으면 버리고, 426 강제 팝업이 떠 있고 신호가 남아 있으면 강제가 아닌 결과로 바꾸지 않는다
    private func apply(_ gen: Int, _ next: AppPopup?) {
        guard gen >= appliedGeneration else { return }
        if popup?.kind == .forceUpdate, coordinator.hasForceSignal, next?.kind != .forceUpdate { return }
        appliedGeneration = gen
        popup = next
    }

    func waitForWork() async {
        await checkTask?.value
        for task in tasks { await task.value }
    }
}

public enum AppPopupIntent: Sendable {
    /// 앱 실행 (처음 한 번)
    case launched
    /// 앱으로 돌아옴 (백그라운드 → 활성)
    case returned
    /// 알리는 공지 [확인]: 이번에만 닫는다 (D-179)
    case tapConfirm
    /// 권장 업데이트 [닫기]: 이번에만 닫는다 (D-179)
    case tapClose
    /// [오늘 하루 안 보기]: 그 `id`를 오늘 자정까지(기기 시간대) 다시 띄우지 않는다
    case tapHideToday
    /// 링크 버튼: 브라우저로 열고 팝업은 그대로 둔다 (FR-APP-01 AC3)
    case tapLink
    case linkOpenFailed
    /// [업데이트]: App Store 앱 페이지 (Q-26 ②)
    case tapUpdate
}

public enum AppPopupEffect: Equatable, Sendable {
    /// 앱 밖에서 연다. `isLink`면 열지 못했을 때 `.linkOpenFailed`를 보낸다
    case open(URL, isLink: Bool)
}
