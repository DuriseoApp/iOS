import CoreDesignSystem
import Domain
import SwiftUI
import UIKit

/// 커플 화면이 쓰는 것. 앱이 `FeatureMain`을 거쳐 넘긴다
public struct CoupleDependencies: Sendable {
    public let auth: any AuthRepository
    public let me: any MeRepository
    public let couple: any CoupleRepository
    public let networkMonitor: any NetworkMonitor
    public let clock: any AppClock

    public init(auth: any AuthRepository, me: any MeRepository, couple: any CoupleRepository, networkMonitor: any NetworkMonitor, clock: any AppClock) {
        self.auth = auth
        self.me = me
        self.couple = couple
        self.networkMonitor = networkMonitor
        self.clock = clock
    }
}

/// SCR-COUPLE-01을 Store와 잇는다. 이동은 부르는 쪽이 `onEffect`로 한다
public struct ConnectView: View {
    @State private var store: ConnectStore
    private let onEffect: (ConnectEffect) -> Void

    public init(showsBack: Bool, dependencies: CoupleDependencies, onEffect: @escaping (ConnectEffect) -> Void) {
        _store = State(initialValue: ConnectStore(showsBack: showsBack, auth: dependencies.auth, me: dependencies.me))
        self.onEffect = onEffect
    }

    public var body: some View {
        ConnectScreen(state: store.state, send: store.send)
            .toolbar(.hidden, for: .navigationBar)
            .task {
                store.send(.appeared)
                for await effect in store.effects { onEffect(effect) }
            }
            .snackbarAutoDismiss(store.state.snackbar) { store.send(.snackbarDismissed) }
    }
}

/// SCR-COUPLE-02. 화면이 보이고 앱이 활성일 때만 1초마다 시간을 넘기고 5초마다 확인한다
public struct InviteCreateView: View {
    @State private var store: InviteCreateStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var isVisible = false
    private let onEffect: (InviteCreateEffect) -> Void

    public init(dependencies: CoupleDependencies, onEffect: @escaping (InviteCreateEffect) -> Void) {
        _store = State(initialValue: InviteCreateStore(couple: dependencies.couple, me: dependencies.me, networkMonitor: dependencies.networkMonitor, clock: dependencies.clock))
        self.onEffect = onEffect
    }

    private var isActive: Bool { isVisible && scenePhase == .active }

    public var body: some View {
        InviteCreateScreen(state: store.state, send: store.send)
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { isVisible = true; store.send(.activeChanged(isActive)) }
            .onDisappear { isVisible = false; store.send(.activeChanged(false)) }
            .onChange(of: scenePhase) { _, _ in store.send(.activeChanged(isActive)) }
            .task {
                for await effect in store.effects {
                    if case .copyToPasteboard(let code) = effect {
                        UIPasteboard.general.string = code
                    } else {
                        onEffect(effect)
                    }
                }
            }
            .task {
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(1))
                    store.send(.tick)
                }
            }
            .snackbarAutoDismiss(store.state.snackbar) { store.send(.snackbarDismissed) }
    }
}

/// SCR-COUPLE-03. [붙여넣기]는 `UIPasteboard`를 읽는다 (iOS가 처음에 허용을 묻는다, 사용자 결정 2)
public struct InviteEnterView: View {
    @State private var store: InviteEnterStore
    private let onEffect: (InviteEnterEffect) -> Void

    public init(dependencies: CoupleDependencies, onEffect: @escaping (InviteEnterEffect) -> Void) {
        _store = State(initialValue: InviteEnterStore(couple: dependencies.couple, me: dependencies.me))
        self.onEffect = onEffect
    }

    public var body: some View {
        InviteEnterScreen(state: store.state, send: store.send) {
            store.send(.pasted(UIPasteboard.general.string))
        }
        .toolbar(.hidden, for: .navigationBar)
        .task {
            for await effect in store.effects {
                if case .scheduleRateLimitEnd(let seconds) = effect {
                    Task {
                        try? await Task.sleep(for: .seconds(seconds))
                        store.send(.rateLimitEnded)
                    }
                } else {
                    onEffect(effect)
                }
            }
        }
        .snackbarAutoDismiss(store.state.snackbar) { store.send(.snackbarDismissed) }
    }
}

/// SCR-COUPLE-04. 앱이 캘린더 위에 띄운다 (시트가 필요한 동안)
public struct LinkedSheetView: View {
    @State private var store: LinkedSheetStore
    private let clock: any AppClock

    public init(dependencies: CoupleDependencies) {
        _store = State(initialValue: LinkedSheetStore(couple: dependencies.couple, me: dependencies.me))
        clock = dependencies.clock
    }

    public var body: some View {
        LinkedSheetScreen(state: store.state, today: LocalDate.on(clock.now), send: store.send)
            .snackbarAutoDismiss(store.state.snackbar) { store.send(.snackbarDismissed) }
    }
}
