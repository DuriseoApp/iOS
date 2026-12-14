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

/// SCR-ANNIV-01 기념일 목록. 효과는 `onEffect`로 넘긴다
public struct AnniversaryListView: View {
    @State private var holder: StoreHolder<AnniversaryListStore, AnniversaryListEffect>
    @Environment(\.scenePhase) private var scenePhase
    private let onEffect: (AnniversaryListEffect) -> Void

    public init(dependencies: AnniversaryDependencies, onEffect: @escaping (AnniversaryListEffect) -> Void) {
        let store = AnniversaryListStore(me: dependencies.me, anniversaries: dependencies.anniversaries, couple: dependencies.couple, clock: dependencies.clock)
        _holder = State(initialValue: StoreHolder(store, effects: store.effects))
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
    }
}
