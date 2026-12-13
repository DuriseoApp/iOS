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
    let calls = OSAllocatedUnfairLock(initialState: [String]())
    private let changes = OSAllocatedUnfairLock(initialState: [AsyncStream<SpaceChange>.Continuation]())
    private let sheets = OSAllocatedUnfairLock(initialState: [AsyncStream<Bool>.Continuation]())
    private let mes = OSAllocatedUnfairLock(initialState: [AsyncStream<Me?>.Continuation]())

    func observeMe() -> AsyncStream<Me?> { AsyncStream { c in mes.withLock { $0.append(c) } } }
    func currentMe() async -> Me? { nil }
    func refreshMe() async -> Bool { calls.withLock { $0.append("refresh") }; return true }
    func syncTimeZone(_ identifier: String) async { calls.withLock { $0.append("timeZone \(identifier)") } }
    func spaceChanges() -> AsyncStream<SpaceChange> { AsyncStream { c in changes.withLock { $0.append(c) } } }
    func linkedSheetNeeded() -> AsyncStream<Bool> { AsyncStream { c in sheets.withLock { $0.append(c) } } }
    func acknowledgeSpace() async {}
    func resetAfterUnlink() async {}

    func emit(_ change: SpaceChange) { for c in changes.withLock({ $0 }) { c.yield(change) } }
    func emitSheet(_ needed: Bool) { for c in sheets.withLock({ $0 }) { c.yield(needed) } }
    func emitMe(_ me: Me?) { for c in mes.withLock({ $0 }) { c.yield(me) } }
}
