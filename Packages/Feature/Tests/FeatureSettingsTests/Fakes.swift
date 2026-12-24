import Domain
import Foundation
import os
@testable import FeatureSettings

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


/// 가짜 프로필 리포지토리 (단위 8-1). 부른 순서를 기록하고, 단계별로 정한 오류를 던진다
final class FakeProfileRepository: ProfileRepository, @unchecked Sendable {
    struct State {
        var calls: [String] = []
        var errors: [String: DataError] = [:]
    }
    private let state = OSAllocatedUnfairLock(initialState: State())

    var calls: [String] { state.withLock { $0.calls } }

    func fail(_ key: String, with error: DataError?) {
        state.withLock { $0.errors[key] = error }
    }

    private func record(_ call: String, key: String) throws(DataError) {
        let error = state.withLock { s -> DataError? in
            s.calls.append(call)
            return s.errors[key]
        }
        if let error { throw error }
    }

    func updateNickname(_ nickname: String) async throws(DataError) { try record("nickname \(nickname)", key: "nickname") }
    func uploadPhoto(_ jpegOrPng: Data, mimeType: String) async throws(DataError) { try record("upload \(mimeType)", key: "upload") }
    func deletePhoto() async throws(DataError) { try record("delete", key: "delete") }
    func photo(_ key: ProfilePhotoKey) async -> Data? { nil }
}

/// 고른 사진을 그대로 통과시키거나 정한 결과를 돌려준다
struct FakePhotoPreparer: PhotoPreparing {
    var result: (@Sendable (Data) -> PhotoPrepareResult)?

    func prepare(_ data: Data) async -> PhotoPrepareResult {
        if let result { return result(data) }
        return .ready(PickedPhoto(data: data, mimeType: "image/jpeg", preview: nil))
    }
}
