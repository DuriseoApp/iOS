import CoreCommon
import CoreDesignSystem
import Domain
import SwiftUI

/// 전체 메뉴 화면이 쓰는 것. 앱이 `FeatureMain`을 거쳐 넘긴다
public struct SettingsDependencies: Sendable {
    public let auth: any AuthRepository
    public let me: any MeRepository
    public let couple: any CoupleRepository
    public let profile: any ProfileRepository
    public let socialSignIn: any SocialSignIn
    public let clock: any AppClock

    public init(auth: any AuthRepository, me: any MeRepository, couple: any CoupleRepository, profile: any ProfileRepository, socialSignIn: any SocialSignIn, clock: any AppClock) {
        self.auth = auth
        self.me = me
        self.couple = couple
        self.profile = profile
        self.socialSignIn = socialSignIn
        self.clock = clock
    }
}

/// SCR-SET-01 전체 메뉴를 Store와 잇는다. 이동은 부르는 쪽(`FeatureMain`의 메뉴 흐름)이 `onEffect`로 한다.
/// 효과 구독은 화면이 아니라 이 뷰를 감싼 스택 쪽에 둬야 다른 화면을 띄워도 끊기지 않는다 (AsyncStream은 구독이 취소되면 끝남) — 그래서 `effects`를 바깥에 넘긴다
public struct MenuView: View {
    private let store: MenuStore

    public init(store: MenuStore) {
        self.store = store
    }

    public var body: some View {
        MenuScreen(state: store.state, send: store.send)
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { store.send(.appeared) }
            .snackbarAutoDismiss(store.state.snackbar) { store.send(.snackbarDismissed) }
    }
}

/// SCR-SET-01 연결 정보
public struct ConnectionInfoView: View {
    @State private var store: ConnectionInfoStore
    private let onEffect: (ConnectionInfoEffect) -> Void

    public init(dependencies: SettingsDependencies, onEffect: @escaping (ConnectionInfoEffect) -> Void) {
        _store = State(initialValue: ConnectionInfoStore(me: dependencies.me, couple: dependencies.couple, clock: dependencies.clock))
        self.onEffect = onEffect
    }

    public var body: some View {
        ConnectionInfoScreen(state: store.state, send: store.send)
            .toolbar(.hidden, for: .navigationBar)
            .task {
                store.send(.appeared)
                for await effect in store.effects { onEffect(effect) }
            }
            .snackbarAutoDismiss(store.state.snackbar) { store.send(.snackbarDismissed) }
    }
}

/// SCR-SET-03 우리 색상
public struct ColorSettingsView: View {
    @State private var store: ColorSettingsStore
    private let onClose: () -> Void

    public init(dependencies: SettingsDependencies, onClose: @escaping () -> Void) {
        _store = State(initialValue: ColorSettingsStore(me: dependencies.me, couple: dependencies.couple, clock: dependencies.clock))
        self.onClose = onClose
    }

    public var body: some View {
        ColorSettingsScreen(state: store.state, send: store.send)
            .toolbar(.hidden, for: .navigationBar)
            .task {
                store.send(.appeared)
                for await _ in store.effects { onClose() }
            }
            .snackbarAutoDismiss(store.state.snackbar) { store.send(.snackbarDismissed) }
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
