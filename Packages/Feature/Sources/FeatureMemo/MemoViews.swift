import CoreCommon
import CoreDesignSystem
import Domain
import SwiftUI

/// FeatureMemo가 쓰는 의존성 (앱이 만들어 넘긴다)
public struct MemoDependencies: Sendable {
    public let me: any MeRepository
    public let memos: any MemoRepository
    public let clock: any AppClock

    public init(me: any MeRepository, memos: any MemoRepository, clock: any AppClock) {
        self.me = me
        self.memos = memos
        self.clock = clock
    }

    /// 메모 탭 루트의 Store. 탭을 오가도 상태가 남게 앱이 한 번 만들어 둔다
    @MainActor
    public func makeListStore() -> MemoListStore {
        MemoListStore(me: me, memos: memos, clock: clock)
    }
}

/// SCR-MEMO-01 메모 목록 (탭 내용). 효과는 루트가 `store.effects`로 받는다 (탭 루트라 위에 쌓이는 화면이 없다)
public struct MemoListView: View {
    private let store: MemoListStore

    public init(store: MemoListStore) {
        self.store = store
    }

    public var body: some View {
        MemoListScreen(state: store.state, send: store.send, refresh: store.refresh)
    }
}

/// SCR-MEMO-02 고정 메모 전체. 효과는 `onEffect`로 넘긴다. `message`가 바뀌면 이 화면에 안내한다
public struct PinnedMemosView: View {
    @State private var holder: StoreHolder<PinnedMemosStore, PinnedMemosEffect>
    @Environment(\.scenePhase) private var scenePhase
    private let message: SnackbarMessage?
    private let onEffect: (PinnedMemosEffect) -> Void

    public init(dependencies: MemoDependencies, message: SnackbarMessage? = nil, onEffect: @escaping (PinnedMemosEffect) -> Void) {
        let store = PinnedMemosStore(me: dependencies.me, memos: dependencies.memos, clock: dependencies.clock)
        _holder = State(initialValue: StoreHolder(store, effects: store.effects))
        self.message = message
        self.onEffect = onEffect
    }

    public var body: some View {
        let store = holder.store
        PinnedMemosScreen(state: store.state, send: store.send, refresh: store.refresh)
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

/// SCR-MEMO-03 메모 상세. 효과는 `onEffect`로 넘긴다. `message`가 바뀌면 이 화면에 안내한다 (위 수정 화면이 닫히며 남긴 문구)
public struct MemoDetailView: View {
    @State private var holder: StoreHolder<MemoDetailStore, MemoDetailEffect>
    @Environment(\.scenePhase) private var scenePhase
    private let message: SnackbarMessage?
    private let onEffect: (MemoDetailEffect) -> Void

    public init(id: String, dependencies: MemoDependencies, message: SnackbarMessage? = nil, onEffect: @escaping (MemoDetailEffect) -> Void) {
        let store = MemoDetailStore(id: id, me: dependencies.me, memos: dependencies.memos, clock: dependencies.clock)
        _holder = State(initialValue: StoreHolder(store, effects: store.effects))
        self.message = message
        self.onEffect = onEffect
    }

    public var body: some View {
        let store = holder.store
        MemoDetailScreen(state: store.state, send: store.send)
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

/// SCR-MEMO-04 메모 작성·수정. 효과는 `onEffect`로 넘긴다
public struct MemoEditView: View {
    @State private var holder: StoreHolder<MemoEditStore, MemoEditEffect>
    private let onEffect: (MemoEditEffect) -> Void

    public init(mode: MemoEditMode, dependencies: MemoDependencies, onEffect: @escaping (MemoEditEffect) -> Void) {
        let store = MemoEditStore(mode: mode, me: dependencies.me, memos: dependencies.memos)
        _holder = State(initialValue: StoreHolder(store, effects: store.effects))
        self.onEffect = onEffect
    }

    public var body: some View {
        let store = holder.store
        MemoEditScreen(state: store.state, send: store.send)
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                holder.relay.handler = onEffect
                store.send(.appeared)
            }
    }
}
