import CoreCommon
import CoreDesignSystem
import Domain
import SwiftUI

/// 전체 메뉴 → 계정 화면 흐름. 앱이 전체 화면으로 띄운다
public struct SettingsView: View {
    public enum Outcome: Equatable, Sendable {
        case closed
        /// 로그아웃·탈퇴 → 시작 화면
        case signedOut
        /// 그 계정으로 로그인 (FR-AUTH-03 AC3)
        case switchedAccount(isNewUser: Bool)
    }

    @State private var menu: MenuStore
    @State private var account: AccountStore?
    private let auth: any AuthRepository
    private let me: any MeRepository
    private let socialSignIn: any SocialSignIn
    private let onFinish: (Outcome) -> Void

    public init(auth: any AuthRepository, me: any MeRepository, socialSignIn: any SocialSignIn, onFinish: @escaping (Outcome) -> Void) {
        _menu = State(initialValue: MenuStore(auth: auth, me: me))
        self.auth = auth
        self.me = me
        self.socialSignIn = socialSignIn
        self.onFinish = onFinish
    }

    public var body: some View {
        NavigationStack {
            MenuScreen(state: menu.state, send: menu.send)
                .toolbar(.hidden, for: .navigationBar)
                .onAppear { menu.send(.appeared) }
                .snackbarAutoDismiss(menu.state.snackbar) { menu.send(.snackbarDismissed) }
                .navigationDestination(isPresented: Binding(get: { account != nil }, set: { if !$0 { account = nil } })) {
                    if let account {
                        AccountContainer(store: account, socialSignIn: socialSignIn) { effect in
                            switch effect {
                            case .back: self.account = nil
                            case .signedOut: onFinish(.signedOut)
                            case .switchedAccount(let isNewUser): onFinish(.switchedAccount(isNewUser: isNewUser))
                            case .requestSocialToken: break
                            }
                        }
                    }
                }
        }
        // 계정 화면을 띄워도 메뉴의 효과 구독이 끊기지 않게 바깥에 둔다 (AsyncStream은 구독이 취소되면 끝난다)
        .task {
            for await effect in menu.effects {
                switch effect {
                case .openAccount: account = AccountStore(auth: auth, me: me)
                case .close: onFinish(.closed)
                case .signedOut: onFinish(.signedOut)
                }
            }
        }
    }
}

private struct AccountContainer: View {
    let store: AccountStore
    let socialSignIn: any SocialSignIn
    let onEffect: (AccountEffect) -> Void

    var body: some View {
        AccountScreen(state: store.state, send: store.send)
            .toolbar(.hidden, for: .navigationBar)
            .task {
                store.send(.appeared)
                for await effect in store.effects {
                    if case .requestSocialToken(let provider) = effect {
                        do throws(SocialSignInError) {
                            let token = try await socialSignIn.token(for: provider)
                            store.send(.socialTokenReceived(provider, token))
                        } catch {
                            store.send(error == .cancelled ? .socialSignInCancelled : .socialSignInFailed)
                        }
                    } else {
                        onEffect(effect)
                    }
                }
            }
            .snackbarAutoDismiss(store.state.snackbar) { store.send(.snackbarDismissed) }
    }
}
