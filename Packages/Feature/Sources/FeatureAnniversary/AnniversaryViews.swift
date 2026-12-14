import CoreCommon
import CoreDesignSystem
import Domain
import SwiftUI

/// FeatureAnniversary가 쓰는 의존성 (앱이 만들어 넘긴다)
public struct AnniversaryDependencies: Sendable {
    public let me: any MeRepository
    public let anniversaries: any AnniversaryRepository
    public let couple: any CoupleRepository
    public let clock: any AppClock

    public init(me: any MeRepository, anniversaries: any AnniversaryRepository, couple: any CoupleRepository, clock: any AppClock) {
        self.me = me
        self.anniversaries = anniversaries
        self.couple = couple
        self.clock = clock
    }
}

/// SCR-ANNIV-01 기념일 목록. 효과는 `onEffect`로 넘긴다. `message`가 바뀌면 이 화면에 안내한다 (위 작성·수정 화면이 닫히며 남긴 문구)
public struct AnniversaryListView: View {
    @State private var holder: StoreHolder<AnniversaryListStore, AnniversaryListEffect>
    @Environment(\.scenePhase) private var scenePhase
    private let message: SnackbarMessage?
    private let onEffect: (AnniversaryListEffect) -> Void

    public init(dependencies: AnniversaryDependencies, message: SnackbarMessage? = nil, onEffect: @escaping (AnniversaryListEffect) -> Void) {
        let store = AnniversaryListStore(me: dependencies.me, anniversaries: dependencies.anniversaries, couple: dependencies.couple, clock: dependencies.clock)
        _holder = State(initialValue: StoreHolder(store, effects: store.effects))
        self.message = message
        self.onEffect = onEffect
    }

    public var body: some View {
        let store = holder.store
        AnniversaryListScreen(state: store.state, send: store.send, refresh: store.refresh)
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                holder.relay.handler = onEffect
                store.send(.appeared)
            }
            .onChange(of: scenePhase) { old, phase in
                if old == .background, phase == .active { store.send(.becameActive) }
            }
            .onChange(of: message) { _, message in
                if let message { store.send(.showMessage(message.text)) }
            }
    }
}

/// SCR-ANNIV-02 직접 기념일 작성·수정. 효과는 `onEffect`로 넘긴다
public struct AnniversaryEditView: View {
    @State private var holder: StoreHolder<AnniversaryEditStore, AnniversaryEditEffect>
    private let onEffect: (AnniversaryEditEffect) -> Void

    public init(mode: AnniversaryEditMode, dependencies: AnniversaryDependencies, onEffect: @escaping (AnniversaryEditEffect) -> Void) {
        let store = AnniversaryEditStore(mode: mode, me: dependencies.me, anniversaries: dependencies.anniversaries, clock: dependencies.clock)
        _holder = State(initialValue: StoreHolder(store, effects: store.effects))
        self.onEffect = onEffect
    }

    public var body: some View {
        let store = holder.store
        AnniversaryEditScreen(state: store.state, send: store.send)
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                holder.relay.handler = onEffect
                store.send(.appeared)
            }
    }
}
