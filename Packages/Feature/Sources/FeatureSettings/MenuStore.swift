import CoreDesignSystem
import Domain
import Foundation
import Observation

/// SCR-SET-01 전체 메뉴의 계정 부분 상태 (단위 2, FR-SET-01·FR-AUTH-04·05)
public struct MenuState: Equatable, Sendable {
    public var me: Me?
    public var isLogoutDialogOpen = false
    public var isLoading = false
    public var snackbar: SnackbarMessage?

    public init(me: Me? = nil, isLogoutDialogOpen: Bool = false, isLoading: Bool = false, snackbar: SnackbarMessage? = nil) {
        self.me = me
        self.isLogoutDialogOpen = isLogoutDialogOpen
        self.isLoading = isLoading
        self.snackbar = snackbar
    }

    /// 게스트 배너 (FR-AUTH-04 AC1)
    public var showsGuestBanner: Bool { me?.isGuest == true }
    /// 로그아웃은 회원만 (FR-AUTH-05 AC2)
    public var showsLogout: Bool { me?.accountType == .member }
}

public enum MenuIntent: Sendable {
    case appeared
    case tapAccount
    case tapLogout
    case confirmLogout
    case cancelDialog
    case tapClose
    case snackbarDismissed
}

public enum MenuEffect: Equatable, Sendable, CaseIterable {
    case openAccount
    case close
    case signedOut
}

@MainActor @Observable
public final class MenuStore {
    public private(set) var state = MenuState()
    public let effects: AsyncStream<MenuEffect>

    private let auth: any AuthRepository
    private let meRepository: any MeRepository
    private let effectContinuation: AsyncStream<MenuEffect>.Continuation
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var observeTask: Task<Void, Never>?

    public init(auth: any AuthRepository, me: any MeRepository) {
        self.auth = auth
        meRepository = me
        (effects, effectContinuation) = AsyncStream.makeStream()
    }

    deinit {
        tasks.forEach { $0.cancel() }
        observeTask?.cancel()
        effectContinuation.finish()
    }

    public func send(_ intent: MenuIntent) {
        switch intent {
        case .appeared:
            startObserving()
            refresh()
        case .tapAccount:
            effectContinuation.yield(.openAccount)
        case .tapLogout:
            state.isLogoutDialogOpen = true
        case .cancelDialog:
            state.isLogoutDialogOpen = false
        case .confirmLogout:
            state.isLogoutDialogOpen = false
            logout()
        case .tapClose:
            effectContinuation.yield(.close)
        case .snackbarDismissed:
            state.snackbar = nil
        }
    }

    private func startObserving() {
        guard observeTask == nil else { return }
        let stream = meRepository.observeMe()
        observeTask = Task { [weak self] in
            for await me in stream {
                self?.state.me = me
            }
        }
    }

    /// 들어올 때마다 다시 읽는다. 저장된 내 정보도 없이 실패하면 공통 오류 (SCREENS SCR-SET-01 "내 정보를 한 번도 받지 못했을 때", Q-14)
    private func refresh() {
        let meRepository = self.meRepository
        tasks.append(Task { [weak self] in
            let ok = await meRepository.refreshMe()
            guard let self, !ok, state.me == nil else { return }
            state.snackbar = SnackbarMessage(DataError.api(.internalError()).message)
        })
    }

    private func logout() {
        guard !state.isLoading else { return }
        state.isLoading = true
        let auth = self.auth
        tasks.append(Task { [weak self] in
            let error: DataError?
            do throws(DataError) {
                try await auth.logout()
                error = nil
            } catch let failure {
                error = failure
            }
            guard let self else { return }
            state.isLoading = false
            if let error {
                // 로그인 상태 그대로 (FR-AUTH-05 AC4). 세션이 끊긴 오류는 세션 종료 흐름이 시작 화면으로 보낸다
                if let message = error.snackbarMessage {
                    state.snackbar = SnackbarMessage(message)
                }
            } else {
                effectContinuation.yield(.signedOut)
            }
        })
    }

    func waitForTasks() async {
        for task in tasks { await task.value }
    }
}
