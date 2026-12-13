import CoreCommon
import CoreDesignSystem
import Domain
import FeatureAuth
import FeatureSettings
import SwiftUI

/// 앱이 `FeatureMain`에 넘기는 것 (docs/ARCHITECTURE.md 1장). 기능 단위에서 리포지토리 프로토콜이 더해진다.
public struct MainDependencies: Sendable {
    public let networkMonitor: any NetworkMonitor
    public let clock: any AppClock
    public let auth: any AuthRepository
    public let me: any MeRepository
    public let socialSignIn: any SocialSignIn

    public init(networkMonitor: any NetworkMonitor, clock: any AppClock, auth: any AuthRepository, me: any MeRepository, socialSignIn: any SocialSignIn) {
        self.networkMonitor = networkMonitor
        self.clock = clock
        self.auth = auth
        self.me = me
        self.socialSignIn = socialSignIn
    }
}

/// 앱의 맨 바깥 화면: 로그인 여부로 시작 화면(SCR-START-01)과 메인을 고른다
public struct RootView: View {
    private let dependencies: MainDependencies
    @State private var store: RootStore
    @State private var isMenuOpen = false
    @Environment(\.scenePhase) private var scenePhase

    public init(dependencies: MainDependencies) {
        self.dependencies = dependencies
        _store = State(initialValue: RootStore(auth: dependencies.auth, me: dependencies.me))
    }

    public var body: some View {
        Group {
            switch store.route {
            case .start(let sessionReplaced):
                StartView(auth: dependencies.auth, socialSignIn: dependencies.socialSignIn, sessionReplaced: sessionReplaced) { _ in
                    store.signedIn()
                }
                .id(store.startID)
            case .main:
                MainView { isMenuOpen = true }
            }
        }
        .onChange(of: store.route) { _, route in
            if route != .main { isMenuOpen = false }
        }
        .onChange(of: scenePhase) { old, phase in
            if old == .background, phase == .active { store.becameActive() }
        }
        .fullScreenCover(isPresented: $isMenuOpen) {
            SettingsView(auth: dependencies.auth, me: dependencies.me, socialSignIn: dependencies.socialSignIn) { outcome in
                isMenuOpen = false
                switch outcome {
                case .closed, .switchedAccount: break
                case .signedOut: store.signedOut()
                }
            }
        }
        .task { store.launched() }
    }
}
