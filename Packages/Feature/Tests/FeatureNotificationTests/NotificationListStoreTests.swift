import CoreDesignSystem
import Domain
import Foundation
import Testing
@testable import FeatureNotification

private let seoul = TimeZone(identifier: "Asia/Seoul")!
/// 서울 2026-10-12 15:00
private let now = Date(timeIntervalSince1970: 1_791_784_800)

private struct Network: NetworkMonitor {
    let isOnlineNow: Bool
    func onlineUpdates() -> AsyncStream<Bool> { AsyncStream { $0.yield(isOnlineNow) } }
}

private func item(_ id: String, _ type: String, target: String?, targetId: String? = nil, read: Bool = false, hoursAgo: Double = 1) -> AppNotification {
    AppNotification(id: id, type: type, title: id, body: nil, targetType: target, targetId: targetId, read: read, createdAt: now.addingTimeInterval(-hoursAgo * 3600))
}

private struct Harness {
    let store: NotificationListStore
    let notifications: FakeNotificationRepository
    let events: FakeEventRepository
    let memos: FakeMemoRepository
}

@MainActor
private func make(_ items: [AppNotification] = [], hasMore: Bool = false, online: Bool = true, events: FakeEventRepository = FakeEventRepository(), memos: FakeMemoRepository = FakeMemoRepository()) async -> Harness {
    let notifications = FakeNotificationRepository(items, hasMore: hasMore)
    let store = NotificationListStore(notifications: notifications, events: events, memos: memos, network: Network(isOnlineNow: online), clock: FixedClock(now), timeZone: seoul)
    store.send(.appeared)
    for _ in 0..<20 { await Task.yield() }
    await store.waitForTasks()
    return Harness(store: store, notifications: notifications, events: events, memos: memos)
}

@MainActor
@Suite("알림 목록 (SCR-NOTI-01, FR-NOTI-05)")
struct NotificationListStoreTests {
    @Test("FR-NOTI-05 AC2 들어오면 첫 페이지와 안 읽은 개수를 다시 받고 저장된 목록을 최신순 그대로 보인다")
    func list() async {
        let h = await make([item("b", "EVENT_REMINDER", target: "EVENT", targetId: "e"), item("a", "ANNIVERSARY", target: "ANNIVERSARY")])
        #expect(h.store.state.page.items.map(\.id) == ["b", "a"])
        #expect(h.notifications.calls == ["refresh", "count"])
        #expect(!h.store.state.isEmpty)
    }

    @Test("SCR-NOTI-01 받은 뒤 비었으면 빈 화면")
    func empty() async {
        let h = await make()
        #expect(h.store.state.isEmpty)
    }

    @Test("NFR-TIME-02 받은 시각 표기")
    func timeText() async {
        let h = await make()
        #expect(h.store.state.timeText(of: item("a", "EVENT_REMINDER", target: nil, hoursAgo: 5.8)) == "오늘 오전 9:12")
        #expect(h.store.state.timeText(of: item("a", "EVENT_REMINDER", target: nil, hoursAgo: 6 * 24)) == "10월 6일")
    }

    @Test("FR-NOTI-05 AC6 D-127 누르면 기기 목록을 읽음으로 바꾸고 관련 화면으로 간다")
    func markReadThenOpen() async {
        let h = await make()
        var effects = h.store.effects.makeAsyncIterator()
        h.store.send(.tap(item("n1", "ANNIVERSARY", target: "ANNIVERSARY")))
        #expect(await effects.next() == .open(.anniversaries))
        await h.store.waitForTasks()
        #expect(h.notifications.calls.last == "read n1")
    }

    @Test("FR-NOTI-05 AC3 이미 읽은 알림은 읽음 요청 없이 간다, 연결 알림은 설정")
    func destinations() async {
        let h = await make()
        var effects = h.store.effects.makeAsyncIterator()
        h.store.send(.tap(item("n1", "COUPLE_LINKED", target: "SETTINGS", read: true)))
        #expect(await effects.next() == .open(.settings))
        await h.store.waitForTasks()
        #expect(!h.notifications.calls.contains("read n1"))
    }

    @Test("FR-NOTI-05 AC3 일정·메모 알림은 대상을 받은 뒤 상세로 간다")
    func opensDetail() async {
        let h = await make()
        var effects = h.store.effects.makeAsyncIterator()
        h.store.send(.tap(item("n1", "EVENT_REMINDER", target: "EVENT", targetId: "e1")))
        #expect(await effects.next() == .open(.event(id: "e1")))
        #expect(h.events.calls.contains("get e1"))
        h.store.send(.tap(item("n2", "MEMO_PINNED", target: "MEMO", targetId: "m1")))
        #expect(await effects.next() == .open(.memo(id: "m1")))
    }

    @Test("FR-NOTI-05 AC5 D-43 일정이 지워졌으면 삭제된 일정이에요를 보이고 머문다")
    func eventDeleted() async {
        let events = FakeEventRepository()
        events.fail("get", with: .api(ApiError(code: "NOT_FOUND")))
        let h = await make(events: events)
        h.store.send(.tap(item("n1", "PARTNER_CREATED", target: "EVENT", targetId: "e1")))
        await h.store.waitForTasks()
        #expect(h.store.state.snackbar?.text == "삭제된 일정이에요")
        #expect(h.notifications.calls.contains("read n1"))
    }

    @Test("FR-NOTI-05 AC5 D-43 메모가 지워졌으면 삭제된 메모예요")
    func memoDeleted() async {
        let memos = FakeMemoRepository()
        memos.failReads(with: .api(ApiError(code: "NOT_FOUND")))
        let h = await make(memos: memos)
        h.store.send(.tap(item("n1", "PARTNER_CREATED", target: "MEMO", targetId: "m1")))
        await h.store.waitForTasks()
        #expect(h.store.state.snackbar?.text == "삭제된 메모예요")
    }

    @Test("FR-NOTI-05 AC6 오프라인이면 확인 없이 바로 간다")
    func offlineOpens() async {
        let h = await make(online: false)
        var effects = h.store.effects.makeAsyncIterator()
        h.store.send(.tap(item("n1", "EVENT_REMINDER", target: "EVENT", targetId: "e1")))
        #expect(await effects.next() == .open(.event(id: "e1")))
        #expect(!h.events.calls.contains("get e1"))
    }

    @Test("Q-27 앱으로 돌아오면 다시 불러오고, 스크롤 끝에서 다음 페이지가 있을 때만 받는다")
    func loadMore() async {
        let h = await make([item("a", "EVENT_REMINDER", target: nil)], hasMore: true)
        h.store.send(.becameActive)
        h.store.send(.reachedEnd)
        await h.store.waitForTasks()
        #expect(h.notifications.calls.contains("more"))
        #expect(h.notifications.calls.filter { $0 == "refresh" }.count == 2)
    }

    @Test("SCR-NOTI-01 뒤로 가기는 닫는다")
    func back() async {
        let h = await make()
        var effects = h.store.effects.makeAsyncIterator()
        h.store.send(.tapBack)
        #expect(await effects.next() == .close)
    }

    @Test("D-157 종류 이름과 보드 접근성 이름")
    func kindNames() {
        #expect(NotificationRow.kindName(.partnerMemo) == "상대 메모 추가")
        #expect(NotificationRow.kindName(.coupleUnlinked) == "연결 해제")
        #expect(NotificationRow.accessibilityLabel(kind: "일정 알림", time: "어제", unread: true) == "안 읽음, 일정 알림, 어제")
        #expect(NotificationRow.icon(.memoPinned) == .pin)
    }
}
