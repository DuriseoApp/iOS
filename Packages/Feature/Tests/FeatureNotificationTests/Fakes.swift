import Domain
import Foundation
import os

final class FakeMeRepository: MeRepository, @unchecked Sendable {
    private let value: OSAllocatedUnfairLock<(me: Me?, refreshOK: Bool, refreshes: Int)>

    init(me: Me?, refreshOK: Bool = true) {
        value = OSAllocatedUnfairLock(initialState: (me, refreshOK, 0))
    }

    var refreshes: Int { value.withLock { $0.refreshes } }

    private let watchers = OSAllocatedUnfairLock<[AsyncStream<Me?>.Continuation]>(initialState: [])

    func observeMe() -> AsyncStream<Me?> {
        let me = value.withLock { $0.me }
        return AsyncStream { continuation in
            watchers.withLock { $0.append(continuation) }
            continuation.yield(me)
        }
    }

    /// 기기 저장소의 내 정보가 바뀐 것처럼 알린다
    func emit(_ me: Me?) {
        value.withLock { $0.me = me }
        watchers.withLock { $0 }.forEach { $0.yield(me) }
    }

    func refreshMe() async -> Bool { value.withLock { $0.refreshes += 1; return $0.refreshOK } }
    func syncTimeZone(_ identifier: String) async {}
    func currentMe() async -> Me? { value.withLock { $0.me } }
    func spaceChanges() -> AsyncStream<SpaceChange> { AsyncStream { _ in } }
    func linkedSheetNeeded() -> AsyncStream<Bool> { AsyncStream { $0.yield(false) } }
    func acknowledgeSpace() async {}
    func resetAfterUnlink() async {}
}

final class FakeCoupleRepository: CoupleRepository, @unchecked Sendable {
    struct State {
        var calls: [String] = []
        var current: InviteCode?
        var created: [InviteCode] = []
        var errors: [String: DataError] = [:]
    }

    let lock = OSAllocatedUnfairLock(initialState: State())

    var calls: [String] { lock.withLock { $0.calls } }
    func fail(_ call: String, with error: DataError?) { lock.withLock { $0.errors[call] = error } }

    private func record(_ call: String, key: String) throws(DataError) {
        let error = lock.withLock { s -> DataError? in
            s.calls.append(call)
            return s.errors[key]
        }
        if let error { throw error }
    }

    func currentInviteCode() async throws(DataError) -> InviteCode? {
        try record("current", key: "current")
        return lock.withLock { $0.current }
    }

    func createInviteCode() async throws(DataError) -> InviteCode {
        try record("create", key: "create")
        return lock.withLock { s in
            let code = s.created.isEmpty ? InviteCode(code: "NEW001", expiresAt: .distantFuture, reissueAvailableAt: .distantPast) : s.created.removeFirst()
            s.current = code
            return code
        }
    }

    func join(code: String) async throws(DataError) -> CoupleJoinResult {
        try record("join \(code)", key: "join")
        return CoupleJoinResult(spaceId: "c1", restored: false, importPending: false)
    }

    func decideImport(_ importRecords: Bool) async throws(DataError) {
        try record("import \(importRecords)", key: "import")
    }

    func updateStartDate(_ date: LocalDate) async throws(DataError) {
        try record("startDate \(date.isoString)", key: "startDate")
    }

    func updateColors(_ change: ColorChange) async throws(DataError) {
        try record("colors \(change.me ?? "-") \(change.partner ?? "-") \(change.together ?? "-")", key: "colors")
    }

    func unlink() async throws(DataError) {
        try record("unlink", key: "unlink")
    }
}

final class FixedClock: AppClock, @unchecked Sendable {
    private let value: OSAllocatedUnfairLock<Date>
    init(_ date: Date) { value = OSAllocatedUnfairLock(initialState: date) }
    var now: Date { value.withLock { $0 } }
    func advance(_ seconds: TimeInterval) { value.withLock { $0 = $0.addingTimeInterval(seconds) } }
}


final class FakeEventRepository: EventRepository, @unchecked Sendable {
    struct State {
        var stored: [Event] = []
        var refreshed: [CalendarMonth] = []
        var observed: [CalendarMonth] = []
        var error: DataError?
        var calls: [String] = []
        var errors: [String: DataError] = [:]
        var created: Event?
        var watchers: [String: [AsyncStream<Event?>.Continuation]] = [:]
    }

    let lock = OSAllocatedUnfairLock(initialState: State())

    init(_ events: [Event] = []) {
        lock.withLock { $0.stored = events }
    }

    var refreshed: [CalendarMonth] { lock.withLock { $0.refreshed } }
    var observed: [CalendarMonth] { lock.withLock { $0.observed } }
    var calls: [String] { lock.withLock { $0.calls } }
    func fail(_ call: String, with error: DataError?) { lock.withLock { $0.errors[call] = error } }

    func observeMonth(_ month: CalendarMonth) -> AsyncStream<[Event]> {
        let events = lock.withLock { s -> [Event] in
            s.observed.append(month)
            return s.stored
        }
        return AsyncStream { $0.yield(events) }
    }

    func refreshMonth(_ month: CalendarMonth) async throws(DataError) {
        let error = lock.withLock { s -> DataError? in
            s.refreshed.append(month)
            return s.error
        }
        if let error { throw error }
    }

    func observeEvent(id: String) -> AsyncStream<Event?> {
        AsyncStream { continuation in
            let current = lock.withLock { s -> Event? in
                s.watchers[id, default: []].append(continuation)
                return s.stored.first { $0.id == id }
            }
            continuation.yield(current)
        }
    }

    /// 기기 저장소가 바뀐 것처럼 구독자에게 알린다
    func store(_ event: Event?, id: String) {
        let watchers = lock.withLock { s -> [AsyncStream<Event?>.Continuation] in
            s.stored.removeAll { $0.id == id }
            if let event { s.stored.append(event) }
            return s.watchers[id] ?? []
        }
        watchers.forEach { $0.yield(event) }
    }

    private func record(_ call: String, key: String) throws(DataError) {
        let error = lock.withLock { s -> DataError? in
            s.calls.append(call)
            return s.errors[key]
        }
        if let error { throw error }
    }

    func refreshEvent(id: String) async throws(DataError) {
        try record("get \(id)", key: "get")
    }

    func create(_ event: NewEvent) async throws(DataError) -> Event {
        let together = event.isTogether.map { String($0) } ?? "-"
        let notify = event.notifyPartner.map { String($0) } ?? "-"
        try record("create \(event.title) \(event.note ?? "-") \(together) \(notify)", key: "create")
        return Event(id: "new-id", title: event.title, note: event.note, timing: event.timing, isTogether: event.isTogether ?? false, authorId: "me", updatedBy: nil, reminder: nil, createdAt: .distantPast, updatedAt: .distantPast)
    }

    func update(id: String, _ patch: EventPatch) async throws(DataError) -> Event {
        var parts: [String] = []
        if let title = patch.title { parts.append("title=\(title)") }
        switch patch.note {
        case .keep: break
        case .clear: parts.append("note=nil")
        case .set(let note): parts.append("note=\(note)")
        }
        if patch.timing != nil { parts.append("timing") }
        if let together = patch.isTogether { parts.append("together=\(together)") }
        try record("update \(id) \(parts.joined(separator: ","))", key: "update")
        return lock.withLock { $0.stored.first { $0.id == id } }!
    }

    func delete(id: String) async throws(DataError) {
        try record("delete \(id)", key: "delete")
    }

    func setReminder(id: String, _ option: ReminderOption?) async throws(DataError) {
        try record("reminder \(id) \(option?.rawValue ?? "none")", key: "reminder")
    }
}

final class FakeTutorialRepository: TutorialRepository, @unchecked Sendable {
    let first = OSAllocatedUnfairLock(initialState: false)
    let asked = OSAllocatedUnfairLock(initialState: 0)

    /// - Parameter firstTime: 이 기기에서 처음인지 (기본은 이미 봄)
    init(firstTime: Bool = false) {
        first.withLock { $0 = firstTime }
    }

    func markCalendarTutorialShownIfFirst() -> Bool {
        asked.withLock { $0 += 1 }
        return first.withLock { value in
            defer { value = false }
            return value
        }
    }
}

final class FakeAnniversaryRepository: AnniversaryRepository, @unchecked Sendable {
    struct State {
        var month: [AnniversaryOccurrence] = []
        var upcoming = UpcomingAnniversaries(items: [], hasMore: false)
        var past = PastAnniversaries(items: [], totalCount: 0, hasMore: false)
        var calls: [String] = []
        var error: DataError?
        var writeError: DataError?
    }

    let lock = OSAllocatedUnfairLock(initialState: State())

    init(month: [AnniversaryOccurrence] = [], upcoming: [AnniversaryOccurrence] = [], hasMore: Bool = false, past: PastAnniversaries? = nil) {
        lock.withLock {
            $0.month = month
            $0.upcoming = UpcomingAnniversaries(items: upcoming, hasMore: hasMore)
            if let past { $0.past = past }
        }
    }

    var calls: [String] { lock.withLock { $0.calls } }

    private func record(_ call: String) throws(DataError) {
        let error = lock.withLock { s -> DataError? in
            s.calls.append(call)
            return s.error
        }
        if let error { throw error }
    }

    func observeMonth(_ month: CalendarMonth) -> AsyncStream<[AnniversaryOccurrence]> {
        let items = lock.withLock { $0.month }
        return AsyncStream { $0.yield(items) }
    }

    func refreshMonth(_ month: CalendarMonth) async throws(DataError) { try record("month \(month)") }

    func observeUpcoming() -> AsyncStream<UpcomingAnniversaries> {
        let value = lock.withLock { $0.upcoming }
        return AsyncStream { $0.yield(value) }
    }

    func refreshUpcoming() async throws(DataError) { try record("upcoming") }
    func loadMoreUpcoming() async throws(DataError) { try record("upcoming more") }

    func observePast() -> AsyncStream<PastAnniversaries> {
        let value = lock.withLock { $0.past }
        return AsyncStream { $0.yield(value) }
    }

    func refreshPast() async throws(DataError) { try record("past") }
    func loadMorePast() async throws(DataError) { try record("past more") }

    /// 쓰기에서 던질 오류 (읽기 오류 `error`와 따로)
    func failWrites(with error: DataError?) { lock.withLock { $0.writeError = error } }

    private func write(_ call: String) throws(DataError) {
        let error = lock.withLock { s -> DataError? in
            s.calls.append(call)
            return s.writeError
        }
        if let error { throw error }
    }

    func create(_ anniversary: NewAnniversary) async throws(DataError) {
        try write("create \(anniversary.name) \(anniversary.date.isoString) \(anniversary.repeatsYearly)")
    }

    func update(id: String, _ patch: AnniversaryPatch) async throws(DataError) {
        try write("update \(id) name=\(patch.name ?? "-") date=\(patch.date?.isoString ?? "-") yearly=\(patch.repeatsYearly.map(String.init) ?? "-")")
    }

    func delete(id: String) async throws(DataError) { try write("delete \(id)") }
}

final class FakeMemoRepository: MemoRepository, @unchecked Sendable {
    struct State {
        var pages: [MemoView: MemoPage] = [:]
        var pinned: [Memo] = []
        var calls: [String] = []
        var writeError: DataError?
        var pageWatchers: [MemoView: [AsyncStream<MemoPage>.Continuation]] = [:]
        var pinnedWatchers: [AsyncStream<[Memo]>.Continuation] = []
        var details: [String: Memo] = [:]
        var detailWatchers: [String: [AsyncStream<Memo?>.Continuation]] = [:]
        var readError: DataError?
    }

    let lock = OSAllocatedUnfairLock(initialState: State())

    init(pages: [MemoView: MemoPage] = [:], pinned: [Memo] = []) {
        lock.withLock {
            $0.pages = pages
            $0.pinned = pinned
        }
    }

    var calls: [String] { lock.withLock { $0.calls } }

    func failWrites(with error: DataError?) { lock.withLock { $0.writeError = error } }

    func observe(_ view: MemoView) -> AsyncStream<MemoPage> {
        AsyncStream { continuation in
            let page = lock.withLock { s -> MemoPage in
                s.pageWatchers[view, default: []].append(continuation)
                return s.pages[view] ?? .empty
            }
            continuation.yield(page)
        }
    }

    func refresh(_ view: MemoView) async throws(DataError) { lock.withLock { $0.calls.append("refresh \(view.rawValue)") } }
    func loadMore(_ view: MemoView) async throws(DataError) { lock.withLock { $0.calls.append("more \(view.rawValue)") } }

    func observePinned() -> AsyncStream<[Memo]> {
        AsyncStream { continuation in
            let pinned = lock.withLock { s -> [Memo] in
                s.pinnedWatchers.append(continuation)
                return s.pinned
            }
            continuation.yield(pinned)
        }
    }

    func refreshPinned() async throws(DataError) { lock.withLock { $0.calls.append("refresh pinned") } }

    private func write(_ call: String) throws(DataError) {
        let error = lock.withLock { s -> DataError? in
            s.calls.append(call)
            return s.writeError
        }
        if let error { throw error }
    }

    func setPinned(id: String, _ pinned: Bool) async throws(DataError) {
        try write("pin \(id) \(pinned)")
    }

    func setFavorite(id: String, _ favorite: Bool) async throws(DataError) {
        try write("favorite \(id) \(favorite)")
    }

    func failReads(with error: DataError?) { lock.withLock { $0.readError = error } }

    /// 기기 저장소의 상세가 바뀐 것처럼 알린다
    func emitDetail(_ id: String, _ memo: Memo?) {
        let watchers = lock.withLock { s -> [AsyncStream<Memo?>.Continuation] in
            s.details[id] = memo
            return s.detailWatchers[id] ?? []
        }
        watchers.forEach { $0.yield(memo) }
    }

    func observeDetail(id: String) -> AsyncStream<Memo?> {
        AsyncStream { continuation in
            let memo = lock.withLock { s -> Memo? in
                s.detailWatchers[id, default: []].append(continuation)
                return s.details[id]
            }
            continuation.yield(memo)
        }
    }

    func refreshDetail(id: String) async throws(DataError) {
        let error = lock.withLock { s -> DataError? in
            s.calls.append("detail \(id)")
            return s.readError
        }
        if let error { throw error }
    }

    func create(_ memo: NewMemo) async throws(DataError) {
        try write("create \(memo.title ?? "-") \(memo.body ?? "-") \(memo.notifyPartner.map(String.init) ?? "-")")
    }

    func update(id: String, _ patch: MemoPatch) async throws(DataError) {
        func text(_ value: String??) -> String {
            switch value {
            case .none: "-"
            case .some(.none): "null"
            case .some(.some(let v)): v
            }
        }
        try write("update \(id) title=\(text(patch.title)) body=\(text(patch.body))")
    }

    func delete(id: String) async throws(DataError) { try write("delete \(id)") }
}

final class FakeNotificationRepository: NotificationRepository, @unchecked Sendable {
    struct State {
        var page: NotificationPage = .empty
        var unread = 0
        var calls: [String] = []
        var pageWatchers: [AsyncStream<NotificationPage>.Continuation] = []
        var unreadWatchers: [AsyncStream<Int>.Continuation] = []
    }

    let lock = OSAllocatedUnfairLock(initialState: State())

    init(_ items: [AppNotification] = [], hasMore: Bool = false, unread: Int = 0) {
        lock.withLock {
            $0.page = NotificationPage(items: items, hasMore: hasMore)
            $0.unread = unread
        }
    }

    var calls: [String] { lock.withLock { $0.calls } }

    /// 기기 저장소의 안 읽은 개수가 바뀐 것처럼 알린다
    func emitUnread(_ count: Int) {
        let watchers = lock.withLock { s -> [AsyncStream<Int>.Continuation] in
            s.unread = count
            return s.unreadWatchers
        }
        watchers.forEach { $0.yield(count) }
    }

    func observe() -> AsyncStream<NotificationPage> {
        AsyncStream { continuation in
            let page = lock.withLock { s -> NotificationPage in
                s.pageWatchers.append(continuation)
                return s.page
            }
            continuation.yield(page)
        }
    }

    func refresh() async throws(DataError) { lock.withLock { $0.calls.append("refresh") } }
    func loadMore() async throws(DataError) { lock.withLock { $0.calls.append("more") } }

    func observeUnreadCount() -> AsyncStream<Int> {
        AsyncStream { continuation in
            let count = lock.withLock { s -> Int in
                s.unreadWatchers.append(continuation)
                return s.unread
            }
            continuation.yield(count)
        }
    }

    func refreshUnreadCount() async { lock.withLock { $0.calls.append("count") } }
    func markRead(id: String) async { lock.withLock { $0.calls.append("read \(id)") } }
}
