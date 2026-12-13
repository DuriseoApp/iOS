import CoreDesignSystem
import Domain
import Foundation
import Observation

/// SCR-COUPLE-01 상태 (FR-COUPLE-01·02, FR-AUTH-04 AC2, FR-AUTH-05 AC3)
public struct ConnectState: Equatable, Sendable {
    /// 앞 화면이 있는 진입에서만 뒤로 버튼 (D-96)
    public var showsBack: Bool
    public var isGuest = false
    public var isLogoutDialogOpen = false
    public var isLoading = false
    public var snackbar: SnackbarMessage?

    public init(showsBack: Bool, isGuest: Bool = false, isLogoutDialogOpen: Bool = false, isLoading: Bool = false, snackbar: SnackbarMessage? = nil) {
        self.showsBack = showsBack
        self.isGuest = isGuest
        self.isLogoutDialogOpen = isLogoutDialogOpen
        self.isLoading = isLoading
        self.snackbar = snackbar
    }
}

public enum ConnectIntent: Sendable {
    case appeared
    case tapBack
    case tapMakeCode
    case tapEnterCode
    case tapSolo
    case tapOtherAccount
    case confirmLogout
    case cancelDialog
    case tapGuestLogin
    case snackbarDismissed
}

public enum ConnectEffect: Equatable, Sendable {
    case back
    case openInviteCreate
    case openInviteEnter
    /// 혼자 시작하기·혼자 계속 쓰기 → 캘린더
    case startSolo
    /// 게스트: 계정 화면으로 (연동 뒤 이 화면으로 돌아온다, D-79)
    case openAccountForLink
    case signedOut
}

@MainActor @Observable
public final class ConnectStore {
    public private(set) var state: ConnectState
    public let effects: AsyncStream<ConnectEffect>

    private let auth: any AuthRepository
    private let meRepository: any MeRepository
    private let effectContinuation: AsyncStream<ConnectEffect>.Continuation
    @ObservationIgnored private var observeTask: Task<Void, Never>?
    @ObservationIgnored private var requestTask: Task<Void, Never>?

    public init(showsBack: Bool, auth: any AuthRepository, me: any MeRepository) {
        state = ConnectState(showsBack: showsBack)
        self.auth = auth
        meRepository = me
        (effects, effectContinuation) = AsyncStream.makeStream()
    }

    deinit {
        observeTask?.cancel()
        requestTask?.cancel()
        effectContinuation.finish()
    }

    public func send(_ intent: ConnectIntent) {
        switch intent {
        case .appeared:
            guard observeTask == nil else { return }
            let stream = meRepository.observeMe()
            observeTask = Task { [weak self] in
                for await me in stream {
                    self?.state.isGuest = me?.isGuest == true
                }
            }
        case .tapBack: effectContinuation.yield(.back)
        case .tapMakeCode: effectContinuation.yield(.openInviteCreate)
        case .tapEnterCode: effectContinuation.yield(.openInviteEnter)
        case .tapSolo: effectContinuation.yield(.startSolo)
        case .tapGuestLogin: effectContinuation.yield(.openAccountForLink)
        case .tapOtherAccount:
            guard !state.isGuest else { return }
            state.isLogoutDialogOpen = true
        case .cancelDialog:
            state.isLogoutDialogOpen = false
        case .confirmLogout:
            state.isLogoutDialogOpen = false
            logout()
        case .snackbarDismissed:
            state.snackbar = nil
        }
    }

    private func logout() {
        guard !state.isLoading else { return }
        state.isLoading = true
        let auth = self.auth
        requestTask = Task { [weak self] in
            var failure: DataError?
            do throws(DataError) {
                try await auth.logout()
            } catch {
                failure = error
            }
            guard let self else { return }
            state.isLoading = false
            if let failure {
                if let message = failure.snackbarMessage { state.snackbar = SnackbarMessage(message) }
            } else {
                effectContinuation.yield(.signedOut)
            }
        }
    }

    func waitForRequest() async {
        await requestTask?.value
    }
}
