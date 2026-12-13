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
    @State private var isAccountOpen = false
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
                .navigationDestination(isPresented: $isAccountOpen) {
                    AccountView(auth: auth, me: me, socialSignIn: socialSignIn, fromCouple: false) { effect in
                        switch effect {
                        case .back: isAccountOpen = false
                        case .signedOut: onFinish(.signedOut)
                        case .switchedAccount(let isNewUser): onFinish(.switchedAccount(isNewUser: isNewUser))
                        case .requestSocialToken, .returnToCouple: break
                        }
                    }
                }
        }
        // 계정 화면을 띄워도 메뉴의 효과 구독이 끊기지 않게 바깥에 둔다 (AsyncStream은 구독이 취소되면 끝난다)
        .task {
            for await effect in menu.effects {
                switch effect {
                case .openAccount: isAccountOpen = true
                case .close: onFinish(.closed)
                case .signedOut: onFinish(.signedOut)
                }
            }
        }
    }
}

/// SCR-SET-01 계정 화면을 Store·소셜 SDK와 잇는다. 전체 메뉴와 커플 연결(게스트, D-79)이 같이 쓴다
public struct AccountView: View {
    @State private var store: AccountStore
    private let socialSignIn: any SocialSignIn
    private let onEffect: (AccountEffect) -> Void

    public init(auth: any AuthRepository, me: any MeRepository, socialSignIn: any SocialSignIn, fromCouple: Bool, onEffect: @escaping (AccountEffect) -> Void) {
        _store = State(initialValue: AccountStore(auth: auth, me: me, fromCouple: fromCouple))
        self.socialSignIn = socialSignIn
        self.onEffect = onEffect
    }

    public var body: some View {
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
