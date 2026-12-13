import CoreDesignSystem
import Domain
import Foundation
import Observation

/// SCR-SET-01 계정 화면 (FR-AUTH-03·05·06, FR-SET-01)
public struct AccountState: Equatable, Sendable {
    public enum Dialog: Equatable, Sendable {
        case logout
        case withdraw
        /// 이미 가입된 계정 ① (FR-AUTH-03 AC2)
        case alreadyUsed
        /// 그 계정으로 로그인할까요? ② (FR-AUTH-03 AC3)
        case switchConfirm
    }

    public var me: Me?
    public var dialog: Dialog?
    public var isLoading = false
    /// 연동 직후 상태 문구 (화면을 떠나면 사라짐)
    public var justLinked = false
    public var snackbar: SnackbarMessage?

    public init(me: Me? = nil, dialog: Dialog? = nil, isLoading: Bool = false, justLinked: Bool = false, snackbar: SnackbarMessage? = nil) {
        self.me = me
        self.dialog = dialog
        self.isLoading = isLoading
        self.justLinked = justLinked
        self.snackbar = snackbar
    }
}

public enum AccountIntent: Sendable {
    case appeared
    case tapLink(SocialProvider)
    case socialTokenReceived(SocialProvider, String)
    case socialSignInCancelled
    case socialSignInFailed
    case tapLogout
    case tapWithdraw
    case confirmDialog
    case cancelDialog
    case tapBack
    case snackbarDismissed
}

public enum AccountEffect: Equatable, Sendable {
    case requestSocialToken(SocialProvider)
    case back
    /// 로그아웃·탈퇴가 끝남 → 시작 화면
    case signedOut
    /// 그 계정으로 로그인함 → 그 계정의 현재 상태 (`isNewUser`면 커플 연결)
    case switchedAccount(isNewUser: Bool)
    /// 커플 연결(게스트)에서 시작한 연동이 끝남 → 성공 안내 없이 SCR-COUPLE-01로 돌아간다 (FR-AUTH-03 AC4, D-79)
    case returnToCouple
}

@MainActor @Observable
public final class AccountStore {
    public private(set) var state = AccountState()
    public let effects: AsyncStream<AccountEffect>

    private let auth: any AuthRepository
    private let meRepository: any MeRepository
    private let effectContinuation: AsyncStream<AccountEffect>.Continuation
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var observeTask: Task<Void, Never>?
    /// 연동하려다 이미 가입된 계정이었던 토큰. switch에 같은 토큰을 쓴다 (FR-AUTH-03 AC3)
    @ObservationIgnored private var pendingSwitch: (provider: SocialProvider, token: String)?
    /// `SOCIAL_TOKEN_INVALID`면 SDK에서 한 번만 다시 받는다 (SCREENS "POST /auth/switch 오류 처리")
    @ObservationIgnored private var isRetryingSwitch = false

    /// 커플 연결 화면(게스트)의 [로그인하고 연결하기]로 들어왔는지 (D-79, Android 결정 6)
    private let fromCouple: Bool

    public init(auth: any AuthRepository, me: any MeRepository, fromCouple: Bool = false) {
        self.auth = auth
        meRepository = me
        self.fromCouple = fromCouple
        (effects, effectContinuation) = AsyncStream.makeStream()
    }

    deinit {
        tasks.forEach { $0.cancel() }
        observeTask?.cancel()
        effectContinuation.finish()
    }

    public func send(_ intent: AccountIntent) {
        switch intent {
        case .appeared:
            guard observeTask == nil else { return }
            let stream = meRepository.observeMe()
            observeTask = Task { [weak self] in
                for await me in stream {
                    self?.state.me = me
                }
            }
        case .tapLink(let provider):
            guard !state.isLoading else { return }
            effectContinuation.yield(.requestSocialToken(provider))
        case .socialTokenReceived(let provider, let token):
            if isRetryingSwitch {
                isRetryingSwitch = false
                switchAccount(provider: provider, token: token, retried: true)
            } else {
                link(provider: provider, token: token)
            }
        case .socialSignInCancelled:
            isRetryingSwitch = false
        case .socialSignInFailed:
            isRetryingSwitch = false
            show(DataError.api(.internalError()).message)
        case .tapLogout:
            state.dialog = .logout
        case .tapWithdraw:
            state.dialog = .withdraw
        case .cancelDialog:
            state.dialog = nil
            pendingSwitch = nil
        case .confirmDialog:
            confirmDialog()
        case .tapBack:
            effectContinuation.yield(.back)
        case .snackbarDismissed:
            state.snackbar = nil
        }
    }

    private func confirmDialog() {
        switch state.dialog {
        case .logout:
            state.dialog = nil
            run({ (auth: any AuthRepository) async throws(DataError) in try await auth.logout() }, onSuccess: { $0.effectContinuation.yield(.signedOut) })
        case .withdraw:
            state.dialog = nil
            run({ (auth: any AuthRepository) async throws(DataError) in try await auth.withdraw() }, onSuccess: { $0.effectContinuation.yield(.signedOut) })
        case .alreadyUsed:
            state.dialog = .switchConfirm
        case .switchConfirm:
            state.dialog = nil
            if let pending = pendingSwitch {
                switchAccount(provider: pending.provider, token: pending.token, retried: false)
            }
        case nil:
            break
        }
    }

    private func link(provider: SocialProvider, token: String) {
        run({ (auth: any AuthRepository) async throws(DataError) in try await auth.link(provider: provider, token: token) }, onSuccess: { store in
            if store.fromCouple {
                store.effectContinuation.yield(.returnToCouple)
            } else {
                store.state.justLinked = true
            }
        }, onError: { store, error in
            if case .api(let api) = error, api.knownCode == .socialAlreadyUsed {
                store.pendingSwitch = (provider, token)
                store.state.dialog = .alreadyUsed
                return true
            }
            return false
        })
    }

    private func switchAccount(provider: SocialProvider, token: String, retried: Bool) {
        pendingSwitch = nil
        let box = ResultBox()
        run({ (auth: any AuthRepository) async throws(DataError) in
            box.isNewUser = try await auth.switchAccount(provider: provider, token: token).isNewUser
        }, onSuccess: { store in
            store.effectContinuation.yield(.switchedAccount(isNewUser: box.isNewUser))
        }, onError: { store, error in
            if !retried, case .api(let api) = error, api.knownCode == .socialTokenInvalid {
                store.pendingSwitch = (provider, token)
                store.isRetryingSwitch = true
                store.effectContinuation.yield(.requestSocialToken(provider))
                return true
            }
            return false
        })
    }

    /// 요청 중 덮개를 씌우고 쓰기를 한다. `onError`가 true면 기본 안내(스낵바)를 하지 않는다
    private func run(
        _ request: @escaping @Sendable (any AuthRepository) async throws(DataError) -> Void,
        onSuccess: @escaping @MainActor (AccountStore) -> Void,
        onError: @escaping @MainActor (AccountStore, DataError) -> Bool = { _, _ in false }
    ) {
        guard !state.isLoading else { return }
        state.isLoading = true
        state.justLinked = false
        let auth = self.auth
        tasks.append(Task { [weak self] in
            var failure: DataError?
            do throws(DataError) {
                try await request(auth)
            } catch {
                failure = error
            }
            guard let self else { return }
            state.isLoading = false
            guard let failure else {
                onSuccess(self)
                return
            }
            if !onError(self, failure), let message = failure.snackbarMessage {
                show(message)
            }
        })
    }

    private func show(_ text: String) {
        state.snackbar = SnackbarMessage(text)
    }

    func waitForTasks() async {
        var index = 0
        while index < tasks.count {
            await tasks[index].value
            index += 1
        }
    }
}

/// 요청 클로저가 결과를 넘기는 상자 (`run`은 결과 없는 쓰기만 받는다)
private final class ResultBox: @unchecked Sendable {
    var isNewUser = false
}
