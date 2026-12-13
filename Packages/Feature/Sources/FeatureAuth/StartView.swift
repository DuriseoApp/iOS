import CoreCommon
import CoreDesignSystem
import Domain
import SwiftUI

/// SCR-START-01을 Store·소셜 SDK와 잇는다. 스낵바는 잠시 뒤 걷힌다
public struct StartView: View {
    @State private var store: StartStore
    private let socialSignIn: any SocialSignIn
    private let onSignedIn: (LoginDestination) -> Void

    public init(auth: any AuthRepository, socialSignIn: any SocialSignIn, sessionReplaced: Bool, onSignedIn: @escaping (LoginDestination) -> Void) {
        _store = State(initialValue: StartStore(auth: auth, sessionReplaced: sessionReplaced))
        self.socialSignIn = socialSignIn
        self.onSignedIn = onSignedIn
    }

    public var body: some View {
        StartScreen(state: store.state, send: store.send)
            .task {
                for await effect in store.effects {
                    switch effect {
                    case .requestSocialToken(let provider):
                        do throws(SocialSignInError) {
                            let token = try await socialSignIn.token(for: provider)
                            store.send(.socialTokenReceived(provider, token))
                        } catch {
                            store.send(error == .cancelled ? .socialSignInCancelled : .socialSignInFailed)
                        }
                    case .signedIn(let destination):
                        onSignedIn(destination)
                    }
                }
            }
            .snackbarAutoDismiss(store.state.snackbar) { store.send(.snackbarDismissed) }
    }
}
