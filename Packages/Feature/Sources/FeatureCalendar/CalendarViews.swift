import CoreDesignSystem
import Domain
import SwiftUI

/// FeatureCalendar가 쓰는 의존성 (앱이 만들어 넘긴다)
public struct CalendarDependencies: Sendable {
    public let me: any MeRepository
    public let events: any EventRepository
    public let couple: any CoupleRepository
    public let clock: any AppClock

    public init(me: any MeRepository, events: any EventRepository, couple: any CoupleRepository, clock: any AppClock) {
        self.me = me
        self.events = events
        self.couple = couple
        self.clock = clock
    }

    @MainActor
    public func makeStore() -> CalendarStore {
        CalendarStore(me: me, events: events, couple: couple, clock: clock)
    }
}

/// SCR-CAL-01 캘린더 홈 (하단 탭 안쪽). 효과(전체 메뉴 열기 등)는 store를 가진 쪽이 구독한다
public struct CalendarView: View {
    private let store: CalendarStore

    public init(store: CalendarStore) {
        self.store = store
    }

    public var body: some View {
        CalendarScreen(state: store.state, send: store.send, refresh: store.refresh)
    }
}

/// 캘린더 홈의 시트와 요청 중 덮개. 하단 탭까지 덮도록 탭을 품은 화면 위에 놓는다
public struct CalendarOverlays: View {
    private let store: CalendarStore

    public init(store: CalendarStore) {
        self.store = store
    }

    public var body: some View {
        CalendarOverlaysContent(state: store.state, send: store.send)
    }
}

/// Store의 효과를 화면이 살아 있는 동안 받는다. `.task`로 구독하면 위에 다른 화면이 쌓일 때 구독이 끊기고(AsyncStream이 끝남) 돌아와도 다시 받을 수 없어서,
/// 화면과 같은 수명의 객체가 한 번만 구독한다
@MainActor
final class EffectRelay<Effect: Sendable> {
    var handler: ((Effect) -> Void)?
    private var task: Task<Void, Never>?

    init(_ stream: AsyncStream<Effect>) {
        task = Task { [weak self] in
            for await effect in stream {
                self?.handler?(effect)
            }
        }
    }

    deinit {
        task?.cancel()
    }
}

@MainActor
final class StoreHolder<Store, Effect: Sendable> {
    let store: Store
    let relay: EffectRelay<Effect>

    init(_ store: Store, effects: AsyncStream<Effect>) {
        self.store = store
        relay = EffectRelay(effects)
    }
}

/// SCR-CAL-02 일정 상세. Store는 이 화면이 갖고, 효과는 `onEffect`로 넘긴다. `message`가 바뀌면 이 화면에 안내한다 (위 수정 화면이 닫히며 남긴 문구)
public struct EventDetailView: View {
    @State private var holder: StoreHolder<EventDetailStore, EventDetailEffect>
    private let message: SnackbarMessage?
    private let onEffect: (EventDetailEffect) -> Void

    public init(id: String, dependencies: CalendarDependencies, message: SnackbarMessage? = nil, onEffect: @escaping (EventDetailEffect) -> Void) {
        let store = EventDetailStore(id: id, me: dependencies.me, events: dependencies.events)
        _holder = State(initialValue: StoreHolder(store, effects: store.effects))
        self.message = message
        self.onEffect = onEffect
    }

    public var body: some View {
        let store = holder.store
        EventDetailScreen(state: store.state, send: store.send)
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                holder.relay.handler = onEffect
                store.send(.appeared)
            }
            .onChange(of: message) { _, message in
                if let message { store.send(.showMessage(message.text)) }
            }
    }
}

/// SCR-CAL-03 일정 작성·수정
public struct EventEditView: View {
    @State private var holder: StoreHolder<EventEditStore, EventEditEffect>
    private let onEffect: (EventEditEffect) -> Void

    public init(mode: EventEditState.Mode, dependencies: CalendarDependencies, onEffect: @escaping (EventEditEffect) -> Void) {
        let store = EventEditStore(mode: mode, me: dependencies.me, events: dependencies.events, clock: dependencies.clock)
        _holder = State(initialValue: StoreHolder(store, effects: store.effects))
        self.onEffect = onEffect
    }

    public var body: some View {
        let store = holder.store
        EventEditScreen(state: store.state, send: store.send)
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                holder.relay.handler = onEffect
                store.send(.appeared)
            }
    }
}
