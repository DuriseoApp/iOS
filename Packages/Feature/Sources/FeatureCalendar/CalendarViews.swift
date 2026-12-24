import CoreCommon
import CoreDesignSystem
import Domain
import SwiftUI

/// FeatureCalendar가 쓰는 의존성 (앱이 만들어 넘긴다)
public struct CalendarDependencies: Sendable {
    public let me: any MeRepository
    public let events: any EventRepository
    public let anniversaries: any AnniversaryRepository
    public let notifications: any NotificationRepository
    public let couple: any CoupleRepository
    public let tutorial: any TutorialRepository
    public let clock: any AppClock

    public init(me: any MeRepository, events: any EventRepository, anniversaries: any AnniversaryRepository, notifications: any NotificationRepository, couple: any CoupleRepository, tutorial: any TutorialRepository, clock: any AppClock) {
        self.me = me
        self.events = events
        self.anniversaries = anniversaries
        self.notifications = notifications
        self.couple = couple
        self.tutorial = tutorial
        self.clock = clock
    }

    @MainActor
    public func makeStore() -> CalendarStore {
        CalendarStore(me: me, events: events, anniversaries: anniversaries, notifications: notifications, couple: couple, tutorial: tutorial, clock: clock)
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

/// 캘린더 튜토리얼 (SCR-CAL-01, FR-CAL-06). 하단 탭까지 덮도록 탭을 품은 화면 위에 `overlayPreferenceValue(CoachMarkTargetKey.self)`로 놓는다.
/// 대상은 `CalendarTutorialTarget`과 하단 탭의 메모 칸이다
public struct CalendarTutorialOverlay: View {
    private let store: CalendarStore
    private let anchors: [String: Anchor<CGRect>]
    private let memoTabID: String

    public init(store: CalendarStore, anchors: [String: Anchor<CGRect>], memoTabID: String) {
        self.store = store
        self.anchors = anchors
        self.memoTabID = memoTabID
    }

    public var body: some View {
        if let step = store.state.tutorialStep {
            GeometryReader { proxy in
                let target = CalendarTutorialTarget.step(step, isSolo: store.state.me.map { $0.space.type != .couple } ?? false)
                let id = target.id ?? memoTabID
                DuriseoCoachMark(
                    step: step,
                    total: CalendarStore.tutorialSteps,
                    text: target.text,
                    hole: anchors[id].map { proxy[$0] },
                    shape: target.shape,
                    onNext: { store.send(.tutorialNext) },
                    onSkip: { store.send(.tutorialSkip) }
                )
            }
            .ignoresSafeArea()
            .transition(.opacity)
        }
    }
}

/// 튜토리얼 단계별 대상·문구·구멍 모양 (FR-CAL-06 AC2, design-system "튜토리얼 (코치 마크)")
struct CalendarTutorialTarget: Equatable {
    static let calendar = "calendar.tutorial.grid"
    static let fab = "calendar.tutorial.fab"
    static let appBarLink = "calendar.tutorial.appBarLink"
    static let menu = "calendar.tutorial.menu"

    /// nil이면 하단 탭의 메모 칸
    let id: String?
    let text: String
    let shape: DuriseoCoachMark.HoleShape

    static func step(_ step: Int, isSolo: Bool) -> CalendarTutorialTarget {
        switch step {
        case 1: CalendarTutorialTarget(id: calendar, text: String(localized: "calendar.tutorial.calendar", bundle: .module), shape: .rounded(DuriseoRadius.lg))
        case 2: CalendarTutorialTarget(id: fab, text: String(localized: "calendar.tutorial.fab", bundle: .module), shape: .rounded(DuriseoRadius.fab))
        case 3: CalendarTutorialTarget(
            id: appBarLink,
            text: isSolo ? String(localized: "calendar.tutorial.anniversary.solo", bundle: .module) : String(localized: "calendar.tutorial.anniversary.couple", bundle: .module),
            shape: .capsule
        )
        case 4: CalendarTutorialTarget(id: nil, text: String(localized: "calendar.tutorial.memoTab", bundle: .module), shape: .capsule)
        default: CalendarTutorialTarget(id: menu, text: String(localized: "calendar.tutorial.menu", bundle: .module), shape: .capsule)
        }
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
