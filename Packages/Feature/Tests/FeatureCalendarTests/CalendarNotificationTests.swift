import CoreDesignSystem
import Domain
import Foundation
import Testing
@testable import FeatureCalendar

private let seoul = TimeZone(identifier: "Asia/Seoul")!
private let now = Date(timeIntervalSince1970: 1_791_784_800)

private func me() -> Me {
    Me(
        id: "me", accountType: .member, nickname: "주코", timeZone: "Asia/Seoul", providers: [.google], hasProfileImage: false, profileImageVersion: nil,
        createdAt: Date(timeIntervalSince1970: 0),
        space: MeSpace(id: "p", type: .personal, myColor: "pick-orange", partner: nil, togetherColor: nil, startDate: nil, linkedAt: nil, importPending: false, importCounts: nil)
    )
}

@MainActor
private func settle() async {
    for _ in 0..<20 { await Task.yield() }
}

@MainActor
private func make(_ notifications: FakeNotificationRepository) async -> CalendarStore {
    let store = CalendarStore(me: FakeMeRepository(me: me()), events: FakeEventRepository(), anniversaries: FakeAnniversaryRepository(), notifications: notifications, couple: FakeCoupleRepository(), tutorial: FakeTutorialRepository(), clock: FixedClock(now), timeZone: { seoul })
    store.send(.appeared)
    await settle()
    await store.waitForTasks()
    return store
}

@MainActor
@Suite("캘린더 알림 버튼 (FR-CAL-01 AC4, FR-NOTI-05 AC7)")
struct CalendarNotificationTests {
    @Test("FR-CAL-01 AC4 안 읽은 알림이 있으면 점, 모두 읽으면 사라진다")
    func dot() async {
        let notifications = FakeNotificationRepository(unread: 2)
        let store = await make(notifications)
        #expect(store.state.unreadNotifications == 2)
        notifications.emitUnread(0)
        await settle()
        #expect(store.state.unreadNotifications == 0)
    }

    @Test("SCR-CAL-01 알림 버튼을 누르면 알림 목록")
    func openNotifications() async {
        let store = await make(FakeNotificationRepository())
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapNotifications)
        #expect(await effects.next() == .openNotifications)
    }

    @Test("Q-27 보일 때와 앱으로 돌아올 때 안 읽은 개수를 다시 받는다")
    func refreshesCount() async {
        let notifications = FakeNotificationRepository()
        let store = await make(notifications)
        #expect(notifications.calls == ["count"])
        store.send(.becameActive)
        await store.waitForTasks()
        store.send(.disappeared)
        store.send(.appeared)
        await store.waitForTasks()
        #expect(notifications.calls == ["count", "count", "count"])
    }
}
