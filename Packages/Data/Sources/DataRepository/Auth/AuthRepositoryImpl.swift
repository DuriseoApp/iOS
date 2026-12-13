import DataLocal
import DataRemote
import Domain
import Foundation

/// `AuthRepository` 구현 (FR-AUTH-01~06·10). 로그인이 끝나면 내 정보와 시간대를 맞춘다 (FR-AUTH-01 AC1, NFR-TIME-01).
public final class AuthRepositoryImpl: AuthRepository {
    private let remote: any AuthRemote
    private let tokenStorage: any TokenStorage
    private let session: SessionManager
    private let me: any MeRepository
    private let settings: DeviceSettings
    private let networkMonitor: any NetworkMonitor
    private let currentTimeZone: @Sendable () -> String

    public init(
        remote: any AuthRemote,
        tokenStorage: any TokenStorage,
        session: SessionManager,
        me: any MeRepository,
        settings: DeviceSettings,
        networkMonitor: any NetworkMonitor,
        currentTimeZone: @escaping @Sendable () -> String = { TimeZone.current.identifier }
    ) {
        self.remote = remote
        self.tokenStorage = tokenStorage
        self.session = session
        self.me = me
        self.settings = settings
        self.networkMonitor = networkMonitor
        self.currentTimeZone = currentTimeZone
    }

    public var isSignedIn: Bool { tokenStorage.current() != nil }

    public var lastSignInProvider: SocialProvider? { settings.lastSignInProvider }

    public func sessionEvents() -> AsyncStream<SessionEndReason> {
        session.sessionEvents()
    }

    public func startAsGuest() async throws(DataError) -> LoginResult {
        try await runOnlineWrite(networkMonitor) { () async throws(DataError) -> LoginResult in
            let tokens = try await remote.guest()
            return try await finishSignIn(tokens)
        }
    }

    public func signIn(provider: SocialProvider, token: String) async throws(DataError) -> LoginResult {
        try await runOnlineWrite(networkMonitor) { () async throws(DataError) -> LoginResult in
            let tokens = try await remote.social(provider: provider, token: token)
            let result = try await finishSignIn(tokens)
            settings.lastSignInProvider = provider
            return result
        }
    }

    public func link(provider: SocialProvider, token: String) async throws(DataError) {
        try await runOnlineWrite(networkMonitor) { () async throws(DataError) in
            do throws(DataError) {
                try await remote.link(provider: provider, token: token)
            } catch {
                // 이미 회원이면 화면 값이 오래된 것이니 다시 읽는다 (API 4.3)
                if case .api(let api) = error, api.knownCode == .guestOnly {
                    await me.refreshMe()
                }
                throw error
            }
            settings.lastSignInProvider = provider
            await me.refreshMe()
        }
    }

    public func switchAccount(provider: SocialProvider, token: String) async throws(DataError) -> LoginResult {
        try await runOnlineWrite(networkMonitor) { () async throws(DataError) -> LoginResult in
            let tokens = try await remote.switchAccount(provider: provider, token: token)
            // 게스트 기록은 서버에서 지워졌다. 기기의 게스트 캐시도 지우고 새 토큰으로 (FR-AUTH-03 AC3)
            await session.clearLocalData()
            let result = try await finishSignIn(tokens)
            settings.lastSignInProvider = provider
            return result
        }
    }

    public func logout() async throws(DataError) {
        try await runOnlineWrite(networkMonitor) { () async throws(DataError) in
            try await remote.logout()
            await session.clearLocalData()
        }
    }

    public func withdraw() async throws(DataError) {
        try await runOnlineWrite(networkMonitor) { () async throws(DataError) in
            try await remote.deleteMe()
            await session.clearLocalData()
            settings.lastSignInProvider = nil
        }
    }

    private func finishSignIn(_ tokens: AuthTokens) async throws(DataError) -> LoginResult {
        do {
            try tokenStorage.save(tokens)
        } catch {
            throw DataError.api(.internalError())
        }
        if await me.refreshMe() {
            await me.syncTimeZone(currentTimeZone())
        }
        return LoginResult(isNewUser: tokens.isNewUser)
    }
}
