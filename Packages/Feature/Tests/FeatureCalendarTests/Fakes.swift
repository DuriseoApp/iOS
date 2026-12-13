import Domain
import Foundation
import os

final class FakeMeRepository: MeRepository, @unchecked Sendable {
    private let value: OSAllocatedUnfairLock<(me: Me?, refreshOK: Bool, refreshes: Int)>

    init(me: Me?, refreshOK: Bool = true) {
        value = OSAllocatedUnfairLock(initialState: (me, refreshOK, 0))
    }

    var refreshes: Int { value.withLock { $0.refreshes } }

    func observeMe() -> AsyncStream<Me?> {
        let me = value.withLock { $0.me }
        return AsyncStream { $0.yield(me) }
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
    }

    let lock = OSAllocatedUnfairLock(initialState: State())

    init(_ events: [Event] = []) {
        lock.withLock { $0.stored = events }
    }

    var refreshed: [CalendarMonth] { lock.withLock { $0.refreshed } }
    var observed: [CalendarMonth] { lock.withLock { $0.observed } }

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
}
