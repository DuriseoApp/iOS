import Domain
import Foundation
import os

/// 가짜 인증 리포지토리. 부른 것을 기록하고 정한 결과를 돌려준다
final class FakeAuthRepository: AuthRepository, @unchecked Sendable {
    struct State {
        var signedIn = false
        var last: SocialProvider?
        var calls: [String] = []
        var result = LoginResult(isNewUser: false)
        var error: DataError?
    }

    let lock = OSAllocatedUnfairLock(initialState: State())

    init(signedIn: Bool = false, last: SocialProvider? = nil) {
        lock.withLock { $0.signedIn = signedIn; $0.last = last }
    }

    var calls: [String] { lock.withLock { $0.calls } }
    func fail(with error: DataError?) { lock.withLock { $0.error = error } }
    func willReturn(isNewUser: Bool) { lock.withLock { $0.result = LoginResult(isNewUser: isNewUser) } }

    var isSignedIn: Bool { lock.withLock { $0.signedIn } }
    var lastSignInProvider: SocialProvider? { lock.withLock { $0.last } }
    func sessionEvents() -> AsyncStream<SessionEndReason> { AsyncStream { _ in } }

    private func record(_ call: String) throws(DataError) -> LoginResult {
        let (error, result) = lock.withLock { state -> (DataError?, LoginResult) in
            state.calls.append(call)
            return (state.error, state.result)
        }
        if let error { throw error }
        return result
    }

    func startAsGuest() async throws(DataError) -> LoginResult { try record("guest") }
    func signIn(provider: SocialProvider, token: String) async throws(DataError) -> LoginResult { try record("signIn \(provider.rawValue) \(token)") }
    func link(provider: SocialProvider, token: String) async throws(DataError) { _ = try record("link \(provider.rawValue) \(token)") }
    func switchAccount(provider: SocialProvider, token: String) async throws(DataError) -> LoginResult { try record("switch \(provider.rawValue) \(token)") }
    func logout() async throws(DataError) { _ = try record("logout") }
    func withdraw() async throws(DataError) { _ = try record("withdraw") }
}

final class FakeMeRepository: MeRepository, @unchecked Sendable {
    let state: OSAllocatedUnfairLock<(me: Me?, refreshes: Int, acknowledged: Int, refreshResult: Me?)>
    private let mes = OSAllocatedUnfairLock(initialState: [AsyncStream<Me?>.Continuation]())

    init(me: Me?) { state = OSAllocatedUnfairLock(initialState: (me, 0, 0, nil)) }

    func set(_ me: Me?) {
        state.withLock { $0.me = me }
        for c in mes.withLock({ $0 }) { c.yield(me) }
    }

    /// 다음 `refreshMe`가 이 값으로 바꾼다
    func willRefresh(to me: Me?) { state.withLock { $0.refreshResult = me } }

    func observeMe() -> AsyncStream<Me?> {
        let current = state.withLock { $0.me }
        return AsyncStream { c in
            mes.withLock { $0.append(c) }
            c.yield(current)
        }
    }
    func currentMe() async -> Me? { state.withLock { $0.me } }
    func refreshMe() async -> Bool {
        let next = state.withLock { s -> Me?? in
            s.refreshes += 1
            return s.refreshResult.map { .some($0) }
        }
        if let next { set(next) }
        return true
    }
    func syncTimeZone(_ identifier: String) async {}
    func spaceChanges() -> AsyncStream<SpaceChange> { AsyncStream { _ in } }
    func linkedSheetNeeded() -> AsyncStream<Bool> { AsyncStream { _ in } }
    func acknowledgeSpace() async { state.withLock { $0.acknowledged += 1 } }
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

struct FakeNetwork: NetworkMonitor {
    let isOnlineNow: Bool
    func onlineUpdates() -> AsyncStream<Bool> { AsyncStream { $0.yield(isOnlineNow); $0.finish() } }
}

enum Sample {
    static let now = Date(timeIntervalSince1970: 1_792_218_600)

    static func me(type: MeSpace.SpaceType, guest: Bool = false, importPending: Bool = false, startDate: LocalDate? = nil, spaceId: String = "s1") -> Me {
        Me(
            id: "u1", accountType: guest ? .guest : .member, nickname: "주코", timeZone: "Asia/Seoul", providers: guest ? [] : [.google], hasProfileImage: false, profileImageVersion: nil,
            createdAt: now,
            space: MeSpace(
                id: spaceId, type: type, myColor: "pick-orange",
                partner: type == .couple ? MePartner(id: "u2", nickname: "민지", color: "pick-blue", hasProfileImage: false, profileImageVersion: nil) : nil,
                togetherColor: type == .couple ? "pick-purple" : nil, startDate: startDate, linkedAt: nil,
                importPending: importPending, importCounts: importPending ? ImportCounts(events: 3, anniversaries: 0, memos: 2) : nil
            )
        )
    }
}
