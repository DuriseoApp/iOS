import CoreCommon
import CoreDesignSystem
import Domain
import SwiftUI

/// FeatureNotification이 쓰는 의존성 (앱이 만들어 넘긴다)
public struct NotificationDependencies: Sendable {
    public let notifications: any NotificationRepository
    public let events: any EventRepository
    public let memos: any MemoRepository
    public let network: any NetworkMonitor
    public let clock: any AppClock

    public init(notifications: any NotificationRepository, events: any EventRepository, memos: any MemoRepository, network: any NetworkMonitor, clock: any AppClock) {
        self.notifications = notifications
        self.events = events
        self.memos = memos
        self.network = network
        self.clock = clock
    }
}

/// SCR-NOTI-01 알림 목록. 효과는 `onEffect`로 넘긴다
public struct NotificationListView: View {
    @State private var holder: StoreHolder<NotificationListStore, NotificationListEffect>
    @Environment(\.scenePhase) private var scenePhase
    private let onEffect: (NotificationListEffect) -> Void

    public init(dependencies: NotificationDependencies, onEffect: @escaping (NotificationListEffect) -> Void) {
        let store = NotificationListStore(notifications: dependencies.notifications, events: dependencies.events, memos: dependencies.memos, network: dependencies.network, clock: dependencies.clock)
        _holder = State(initialValue: StoreHolder(store, effects: store.effects))
        self.onEffect = onEffect
    }

    public var body: some View {
        let store = holder.store
        NotificationListScreen(state: store.state, send: store.send, refresh: store.refresh)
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
