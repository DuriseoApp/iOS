import DataLocal
import DataRemote
import Domain
import Foundation
import os
import Testing
@testable import DataRepository

private struct Monitor: NetworkMonitor {
    let isOnlineNow: Bool
    func onlineUpdates() -> AsyncStream<Bool> { AsyncStream { $0.yield(isOnlineNow); $0.finish() } }
}

private func tokens(_ access: String, isNewUser: Bool = false) -> AuthTokens {
    AuthTokens(accessToken: access, accessTokenExpiresAt: Date(timeIntervalSince1970: 1_792_218_600), refreshToken: "r-\(access)", refreshTokenExpiresAt: Date(timeIntervalSince1970: 1_794_810_600), isNewUser: isNewUser)
}

private func me(id: String = "u1", type: Me.AccountType = .guest, timeZone: String = "Asia/Seoul") -> Me {
    Me(
        id: id, accountType: type, nickname: "주코", timeZone: timeZone, providers: type == .member ? [.google] : [], hasProfileImage: false, profileImageVersion: nil,
        createdAt: Date(timeIntervalSince1970: 1_792_218_600),
        space: MeSpace(id: "s1", type: .personal, myColor: "pick-blue", partner: nil, togetherColor: nil, startDate: nil, linkedAt: nil, importPending: false, importCounts: nil)
    )
}

/// 가짜 서버 호출. 부른 경로를 기록한다
private final class FakeRemote: AuthRemote, @unchecked Sendable {
    private let lock = OSAllocatedUnfairLock(initialState: State())

    struct State {
        var calls: [String] = []
        var me: Me
        var linkError: DataError?
        var logoutError: DataError?
        var issued: AuthTokens = tokens("a-1", isNewUser: true)
    }

    init(me: Me) { lock.withLock { $0.me = me } }
    init() {}

    var calls: [String] { lock.withLock { $0.calls } }
    func set(_ change: @Sendable (inout State) -> Void) { lock.withLock { change(&$0) } }
    private func record(_ call: String) -> State { lock.withLock { $0.calls.append(call); return $0 } }

    func guest() async throws(DataError) -> AuthTokens { record("guest").issued }
    func social(provider: SocialProvider, token: String) async throws(DataError) -> AuthTokens { record("social \(provider.rawValue) \(token)").issued }
    func link(provider: SocialProvider, token: String) async throws(DataError) {
        if let error = record("link \(provider.rawValue)").linkError { throw error }
    }
    func switchAccount(provider: SocialProvider, token: String) async throws(DataError) -> AuthTokens { record("switch \(provider.rawValue)").issued }
    func logout() async throws(DataError) {
        if let error = record("logout").logoutError { throw error }
    }
    func me() async throws(DataError) -> Me { record("me").me }
    func updateTimeZone(_ identifier: String) async throws(DataError) -> Me {
        let state = record("timeZone \(identifier)")
        return state.me.with(timeZone: identifier)
    }
    func deleteMe() async throws(DataError) { _ = record("deleteMe") }
}

private extension FakeRemote.State {
    init() { me = Self.defaultMe }
    static let defaultMe = Me(
        id: "u1", accountType: .guest, nickname: "주코", timeZone: "Asia/Seoul", providers: [], hasProfileImage: false, profileImageVersion: nil,
        createdAt: Date(timeIntervalSince1970: 1_792_218_600),
        space: MeSpace(id: "s1", type: .personal, myColor: "pick-blue", partner: nil, togetherColor: nil, startDate: nil, linkedAt: nil, importPending: false, importCounts: nil)
    )
}

private final class FakeSocial: SocialSessionClearing {
    let clears = OSAllocatedUnfairLock(initialState: 0)
    func clearSocialSessions() async { clears.withLock { $0 += 1 } }
}

private struct Harness {
    let remote: FakeRemote
    let storage: KeychainTokenStorage
    let store: MeStore
    let settings: DeviceSettings
    let session: SessionManager
    let social = FakeSocial()
    let repository: AuthRepositoryImpl

    init(online: Bool = true, signedIn: Bool = false, deviceTimeZone: String = "Asia/Seoul", remoteMe: Me = me()) throws {
        let defaults = UserDefaults(suiteName: "test-\(UUID().uuidString)")!
        remote = FakeRemote(me: remoteMe)
        storage = KeychainTokenStorage(store: InMemorySecureStore(), defaults: defaults)
        if signedIn { try storage.save(tokens("a-0")) }
        let database = try DuriseoDatabase.inMemory()
        store = MeStore(database: database)
        settings = DeviceSettings(defaults: defaults)
        let acknowledged = AcknowledgedSpaceStore(defaults: defaults)
        let generation = CacheGeneration()
        session = SessionManager(tokenStorage: storage, database: database, social: social, acknowledged: acknowledged, generation: generation)
        repository = AuthRepositoryImpl(
            remote: remote, tokenStorage: storage, session: session,
            me: MeRepositoryImpl(remote: remote, store: store, session: session, acknowledged: acknowledged, generation: generation), settings: settings,
            networkMonitor: Monitor(isOnlineNow: online), currentTimeZone: { deviceTimeZone }
        )
    }
}

@Suite("인증 리포지토리 (FR-AUTH-01~06·10)")
struct AuthRepositoryTests {
    @Test("FR-AUTH-01 AC1 게스트 시작 응답의 토큰을 저장하고 내 정보를 저장소에 넣는다")
    func guest() async throws {
        let harness = try Harness()
        let result = try await harness.repository.startAsGuest()
        #expect(result.isNewUser)
        #expect(harness.repository.isSignedIn)
        #expect(harness.storage.current()?.accessToken == "a-1")
        #expect(try await harness.store.current()?.id == "u1")
        #expect(harness.remote.calls == ["guest", "me"])
    }

    @Test("NFR-OFF-02 오프라인이면 게스트 시작 요청을 보내지 않는다")
    func offline() async throws {
        let harness = try Harness(online: false)
        await #expect(throws: DataError.offline) { _ = try await harness.repository.startAsGuest() }
        #expect(harness.remote.calls.isEmpty)
        #expect(!harness.repository.isSignedIn)
    }

    @Test("FR-AUTH-02 AC2 기존 회원은 로그인 뒤 내 정보를 다시 읽고 수단을 기억한다")
    func social() async throws {
        let harness = try Harness(remoteMe: me(type: .member))
        harness.remote.set { $0.issued = tokens("a-2", isNewUser: false) }
        let result = try await harness.repository.signIn(provider: .google, token: "id-token")
        #expect(!result.isNewUser)
        #expect(harness.remote.calls == ["social GOOGLE id-token", "me"])
        #expect(harness.repository.lastSignInProvider == .google)
    }

    @Test("NFR-TIME-01 기기 시간대가 다르면 PATCH me로 맞춘다")
    func timeZoneDiffers() async throws {
        let harness = try Harness(deviceTimeZone: "Asia/Tokyo")
        _ = try await harness.repository.startAsGuest()
        #expect(harness.remote.calls == ["guest", "me", "timeZone Asia/Tokyo"])
        #expect(try await harness.store.current()?.timeZone == "Asia/Tokyo")
    }

    @Test("NFR-TIME-01 기기 시간대가 같으면 보내지 않는다")
    func timeZoneSame() async throws {
        let harness = try Harness()
        _ = try await harness.repository.startAsGuest()
        #expect(!harness.remote.calls.contains { $0.hasPrefix("timeZone") })
    }

    @Test("FR-AUTH-03 AC1 연동이 끝나면 내 정보를 다시 읽는다")
    func link() async throws {
        let harness = try Harness(signedIn: true)
        try await harness.repository.link(provider: .kakao, token: "k")
        #expect(harness.remote.calls == ["link KAKAO", "me"])
        #expect(harness.repository.lastSignInProvider == .kakao)
        #expect(harness.storage.current()?.accessToken == "a-0")
    }

    @Test("FR-AUTH-03 AC2 SOCIAL_ALREADY_USED면 오류를 그대로 돌려준다")
    func linkAlreadyUsed() async throws {
        let harness = try Harness(signedIn: true)
        harness.remote.set { $0.linkError = .api(ApiError(code: "SOCIAL_ALREADY_USED")) }
        await #expect(throws: DataError.api(ApiError(code: "SOCIAL_ALREADY_USED"))) {
            try await harness.repository.link(provider: .kakao, token: "k")
        }
        #expect(harness.remote.calls == ["link KAKAO"])
    }

    @Test("API 4.3 GUEST_ONLY면 내 정보를 다시 읽고 오류를 돌려준다")
    func linkGuestOnly() async throws {
        let harness = try Harness(signedIn: true)
        harness.remote.set { $0.linkError = .api(ApiError(code: "GUEST_ONLY")) }
        await #expect(throws: DataError.self) { try await harness.repository.link(provider: .google, token: "g") }
        #expect(harness.remote.calls == ["link GOOGLE", "me"])
    }

    @Test("FR-AUTH-03 AC3 switch하면 게스트 캐시를 지우고 새 토큰과 그 계정 정보로 바꾼다")
    func switchAccount() async throws {
        let harness = try Harness(signedIn: true, remoteMe: me(id: "u9", type: .member))
        try await harness.store.save(me(id: "guest-1"))
        harness.remote.set { $0.issued = tokens("a-9") }
        _ = try await harness.repository.switchAccount(provider: .google, token: "g")
        #expect(harness.storage.current()?.accessToken == "a-9")
        #expect(try await harness.store.current()?.id == "u9")
        #expect(harness.repository.lastSignInProvider == .google)
    }

    @Test("FR-AUTH-05 AC1 로그아웃하면 토큰·기기 데이터·소셜 상태를 지운다")
    func logout() async throws {
        let harness = try Harness(signedIn: true)
        try await harness.store.save(me())
        try await harness.repository.logout()
        #expect(!harness.repository.isSignedIn)
        #expect(try await harness.store.current() == nil)
        #expect(harness.social.clears.withLock { $0 } == 1)
    }

    @Test("FR-AUTH-05 AC4 서버 오류면 로그인 상태를 유지한다")
    func logoutFails() async throws {
        let harness = try Harness(signedIn: true)
        harness.remote.set { $0.logoutError = .api(.internalError()) }
        await #expect(throws: DataError.self) { try await harness.repository.logout() }
        #expect(harness.repository.isSignedIn)
    }

    @Test("Q-25 탈퇴하면 최근 수단을 지우고 로그아웃은 지우지 않는다")
    func lastProviderRules() async throws {
        let harness = try Harness(signedIn: true)
        harness.settings.lastSignInProvider = .kakao
        try await harness.repository.logout()
        #expect(harness.repository.lastSignInProvider == .kakao)
        try harness.storage.save(tokens("a-3"))
        try await harness.repository.withdraw()
        #expect(harness.repository.lastSignInProvider == nil)
        #expect(!harness.repository.isSignedIn)
        #expect(harness.remote.calls.last == "deleteMe")
    }

    @Test("FR-AUTH-02 AC3 세션이 끊기면 기기 데이터를 지우고 한 번만 알린다")
    func sessionEndsOnce() async throws {
        let harness = try Harness(signedIn: true)
        try await harness.store.save(me())
        var events = harness.repository.sessionEvents().makeAsyncIterator()
        async let first: Void = harness.session.endSession(.replaced)
        async let second: Void = harness.session.endSession(.replaced)
        _ = await (first, second)
        #expect(await events.next() == .replaced)
        #expect(!harness.repository.isSignedIn)
        #expect(try await harness.store.current() == nil)
        #expect(harness.social.clears.withLock { $0 } == 1)
    }
}
