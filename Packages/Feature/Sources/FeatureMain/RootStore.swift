import CoreDesignSystem
import Domain
import Foundation
import Observation

/// 시작 화면·커플 연결·메인 사이 분기 (FR-AUTH-01 AC2·AC3, FR-AUTH-02 AC1·AC3, FR-COUPLE-05 AC3, D-51·D-103)
@MainActor @Observable
final class RootStore {
    enum Route: Equatable {
        /// 시작 화면. `sessionReplaced`면 다른 기기 로그인 안내 (D-51)
        case start(sessionReplaced: Bool)
        /// SCR-COUPLE-01이 맨 앞 (새 소셜 회원, 해제 뒤 초기화). 앞 화면이 없어 뒤로 버튼이 없다 (D-96)
        case coupleConnect
        case main
    }

    private(set) var route: Route
    /// 화면을 새로 만들 때마다 바뀐다 (로그아웃·초기화 뒤 다시 들어오면 새 상태로)
    private(set) var routeID = UUID()
    /// 연결 완료 시트(SCR-COUPLE-04)를 캘린더 위에 띄울지 (API 4.4의 8·10단계)
    private(set) var showsLinkedSheet = false
    /// 내 정보의 사람 색 (FR-CAL-04 AC1)
    private(set) var personColors = PersonColors.default

    private let auth: any AuthRepository
    private let me: any MeRepository
    private let currentTimeZone: @Sendable () -> String
    @ObservationIgnored private var subscriptions: [Task<Void, Never>] = []
    @ObservationIgnored private var requests: [Task<Void, Never>] = []

    init(auth: any AuthRepository, me: any MeRepository, currentTimeZone: @escaping @Sendable () -> String = { TimeZone.current.identifier }) {
        self.auth = auth
        self.me = me
        self.currentTimeZone = currentTimeZone
        route = auth.isSignedIn ? .main : .start(sessionReplaced: false)
    }

    deinit {
        subscriptions.forEach { $0.cancel() }
        requests.forEach { $0.cancel() }
    }

    /// 앱이 뜰 때 한 번. 구독을 먼저 걸고, 로그인 상태면 내 정보와 시간대를 뒤에서 맞춘다 (FR-AUTH-01 AC2, NFR-TIME-01)
    func launched() {
        guard subscriptions.isEmpty else { return }
        let sessionEvents = auth.sessionEvents()
        let spaceChanges = me.spaceChanges()
        let sheet = me.linkedSheetNeeded()
        let meStream = me.observeMe()
        subscriptions = [
            Task { [weak self] in for await reason in sessionEvents { self?.sessionEnded(reason) } },
            Task { [weak self] in for await change in spaceChanges { self?.spaceChanged(change) } },
            Task { [weak self] in for await needed in sheet { self?.showsLinkedSheet = needed } },
            Task { [weak self] in for await value in meStream { self?.personColors = Self.personColors(for: value) } },
        ]
        if !isStart {
            refreshInBackground()
        }
    }

    private var isStart: Bool {
        if case .start = route { return true }
        return false
    }

    /// 앱으로 돌아올 때 다시 불러온다 (Q-27). 해제·연결도 여기서 안다 (iOS는 푸시가 없음, D-191)
    func becameActive() {
        if !isStart {
            refreshInBackground()
        }
    }

    /// 로그인 화면에서 로그인함. 새 소셜 회원은 커플 연결로 (FR-AUTH-02 AC1, D-31)
    func signedIn(newMember: Bool) {
        routeID = UUID()
        route = newMember ? .coupleConnect : .main
    }

    /// 혼자 시작하기·연결됨 → 캘린더 (연결이면 시트가 저절로 뜬다)
    func showMain() {
        route = .main
    }

    func signedOut() {
        routeID = UUID()
        route = .start(sessionReplaced: false)
    }

    func sessionEnded(_ reason: SessionEndReason) {
        routeID = UUID()
        route = .start(sessionReplaced: reason == .replaced)
    }

    /// 해제를 알았다: 기기 데이터는 이미 지워졌고 SCR-COUPLE-01 하나로 다시 만든다 (D-103)
    func spaceChanged(_ change: SpaceChange) {
        guard !isStart else { return }
        switch change {
        case .unlinked:
            routeID = UUID()
            route = .coupleConnect
        }
    }

    /// 개인 공간은 나 색만 쓴다 (FR-CAL-04 AC1). 없으면 기본값
    static func personColors(for me: Me?) -> PersonColors {
        guard let space = me?.space else { return .default }
        if space.type == .personal {
            return PersonColors(myKey: space.myColor, partnerKey: nil, togetherKey: nil)
        }
        return PersonColors(myKey: space.myColor, partnerKey: space.partner?.color, togetherKey: space.togetherColor)
    }

    private func refreshInBackground() {
        let me = self.me
        let zone = currentTimeZone()
        requests.append(Task {
            if await me.refreshMe() {
                await me.syncTimeZone(zone)
            }
        })
    }

    func waitForTasks() async {
        for task in requests { await task.value }
    }
}
