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
