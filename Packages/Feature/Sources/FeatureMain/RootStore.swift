import Domain
import Foundation
import Observation

/// 시작 화면과 메인 사이 분기 (FR-AUTH-01 AC2·AC3, FR-AUTH-02 AC3, D-51)
@MainActor @Observable
final class RootStore {
    enum Route: Equatable {
        /// 시작 화면. `sessionReplaced`면 다른 기기 로그인 안내 (D-51)
        case start(sessionReplaced: Bool)
        case main
    }

    private(set) var route: Route
    /// 시작 화면을 새로 만들 때마다 바뀐다 (로그아웃 뒤 다시 들어오면 새 상태로)
    private(set) var startID = UUID()

    private let auth: any AuthRepository
    private let me: any MeRepository
    private let currentTimeZone: @Sendable () -> String
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []

    init(auth: any AuthRepository, me: any MeRepository, currentTimeZone: @escaping @Sendable () -> String = { TimeZone.current.identifier }) {
        self.auth = auth
        self.me = me
        self.currentTimeZone = currentTimeZone
        route = auth.isSignedIn ? .main : .start(sessionReplaced: false)
    }

    deinit {
        tasks.forEach { $0.cancel() }
    }

    /// 앱이 뜰 때 한 번. 로그인 상태면 내 정보와 시간대를 뒤에서 맞춘다 (FR-AUTH-01 AC2, NFR-TIME-01)
    func launched() {
        let events = auth.sessionEvents()
        tasks.append(Task { [weak self] in
            for await reason in events {
                self?.sessionEnded(reason)
            }
        })
        if route == .main {
            refreshInBackground()
        }
    }

    /// 앱으로 돌아올 때 다시 불러온다 (Q-27)
    func becameActive() {
        if route == .main {
            refreshInBackground()
        }
    }

    /// 로그인 화면에서 로그인함. 커플 연결(단위 3) 전까지는 어느 쪽이든 캘린더 (단위 2 "하지 않는 것")
    func signedIn() {
        route = .main
    }

    func signedOut() {
        startID = UUID()
        route = .start(sessionReplaced: false)
    }

    func sessionEnded(_ reason: SessionEndReason) {
        startID = UUID()
        route = .start(sessionReplaced: reason == .replaced)
    }

    private func refreshInBackground() {
        let me = self.me
        let zone = currentTimeZone()
        tasks.append(Task {
            if await me.refreshMe() {
                await me.syncTimeZone(zone)
            }
        })
    }

    func waitForTasks() async {
        // 세션 이벤트 구독은 끝나지 않으므로 첫 번째(구독)를 뺀 요청만 기다린다
        for task in tasks.dropFirst() { await task.value }
    }
}
