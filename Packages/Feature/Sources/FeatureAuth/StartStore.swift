import CoreDesignSystem
import Domain
import Foundation
import Observation

/// SCR-START-01 (FR-AUTH-01·02·08·10)
@MainActor @Observable
public final class StartStore {
    public private(set) var state: StartState
    public let effects: AsyncStream<StartEffect>

    private let auth: any AuthRepository
    private let effectContinuation: AsyncStream<StartEffect>.Continuation
    @ObservationIgnored private var task: Task<Void, Never>?

    /// `sessionReplaced`: 다른 기기 로그인으로 이 화면에 왔다 (FR-AUTH-02 AC3)
    public init(auth: any AuthRepository, sessionReplaced: Bool = false) {
        self.auth = auth
        state = StartState(
            lastUsed: auth.lastSignInProvider,
            snackbar: sessionReplaced ? SnackbarMessage(String(localized: "start.sessionReplaced", bundle: .module)) : nil
        )
        (effects, effectContinuation) = AsyncStream.makeStream()
    }

    deinit {
        task?.cancel()
        effectContinuation.finish()
    }

    public func send(_ intent: StartIntent) {
        switch intent {
        case .tapSocial(let provider):
            guard !state.isLoading else { return }
            if let last = state.lastUsed, last != provider {
                state.otherMethodPressed = provider
            } else {
                effectContinuation.yield(.requestSocialToken(provider))
            }
        case .confirmOtherMethod:
            guard let provider = state.otherMethodPressed else { return }
            state.otherMethodPressed = nil
            effectContinuation.yield(.requestSocialToken(provider))
        case .cancelOtherMethod:
            state.otherMethodPressed = nil
        case .tapGuest:
            run { (auth: any AuthRepository) async throws(DataError) -> LoginDestination in
                _ = try await auth.startAsGuest()
                return .calendar
            }
        case .socialTokenReceived(let provider, let token):
            run { (auth: any AuthRepository) async throws(DataError) -> LoginDestination in
                let result = try await auth.signIn(provider: provider, token: token)
                return result.isNewUser ? .coupleConnect : .calendar
            }
        case .socialSignInCancelled:
            // 안내 없이 그대로 (D-88)
            break
        case .socialSignInFailed:
            show(DataError.api(.internalError()).message)
        case .snackbarDismissed:
            state.snackbar = nil
        }
    }

    private func run(_ request: @escaping @Sendable (any AuthRepository) async throws(DataError) -> LoginDestination) {
        guard !state.isLoading else { return }
        state.isLoading = true
        state.snackbar = nil
        let auth = self.auth
        task = Task { [weak self] in
            let result: Result<LoginDestination, DataError>
            do throws(DataError) {
                result = .success(try await request(auth))
            } catch {
                result = .failure(error)
            }
            guard let self else { return }
            state.isLoading = false
            switch result {
            case .success(let destination):
                effectContinuation.yield(.signedIn(destination))
            case .failure(let error):
                if let message = error.snackbarMessage {
                    show(message)
                }
            }
        }
    }

    private func show(_ text: String) {
        state.snackbar = SnackbarMessage(text)
    }

    /// 테스트에서 요청이 끝나길 기다린다
    func waitForRequest() async {
        await task?.value
    }
}
