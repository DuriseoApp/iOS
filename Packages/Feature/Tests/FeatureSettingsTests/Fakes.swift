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
