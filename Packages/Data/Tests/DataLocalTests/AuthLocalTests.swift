import Domain
import Foundation
import Testing
@testable import DataLocal

private func freshDefaults() -> UserDefaults {
    UserDefaults(suiteName: "test-\(UUID().uuidString)")!
}

private func sampleTokens(_ access: String = "a-1") -> AuthTokens {
    AuthTokens(accessToken: access, accessTokenExpiresAt: Date(timeIntervalSince1970: 1_792_218_600), refreshToken: "r-1", refreshTokenExpiresAt: Date(timeIntervalSince1970: 1_794_810_600), isNewUser: false)
}

func sampleMe(id: String = "u1", timeZone: String = "Asia/Seoul") -> Me {
    Me(
        id: id, accountType: .guest, nickname: "주코", timeZone: timeZone, providers: [], hasProfileImage: false, profileImageVersion: nil,
        createdAt: Date(timeIntervalSince1970: 1_792_218_600),
        space: MeSpace(id: "s1", type: .personal, myColor: "pick-blue", partner: nil, togetherColor: nil, startDate: LocalDate(year: 2024, month: 5, day: 1), linkedAt: nil, importPending: false, importCounts: nil)
    )
}

@Suite("토큰 저장 (NFR-SEC-01, 단위 2 결정 1·2)")
struct TokenStorageTests {
    @Test("NFR-SEC-01 토큰은 보안 저장소에 저장하고 다시 열어도 읽힌다")
    func saveAndReload() throws {
        let store = InMemorySecureStore()
        let defaults = freshDefaults()
        try KeychainTokenStorage(store: store, defaults: defaults).save(sampleTokens())
        #expect(store.read() != nil)
        #expect(KeychainTokenStorage(store: store, defaults: defaults).current() == sampleTokens())
    }

    @Test("FR-AUTH-01 AC3 처음 실행이면 남아 있던 Keychain 토큰을 지운다")
    func wipeOnFreshInstall() throws {
        let store = InMemorySecureStore()
        try KeychainTokenStorage(store: store, defaults: freshDefaults()).save(sampleTokens())
        // 앱을 지우면 UserDefaults는 없어지고 Keychain은 남는다
        let reinstalled = KeychainTokenStorage(store: store, defaults: freshDefaults())
        #expect(reinstalled.current() == nil)
        #expect(store.read() == nil)
    }

    @Test("FR-AUTH-05 AC1 토큰을 지우면 로그인 상태가 아니다")
    func clear() throws {
        let storage = KeychainTokenStorage(store: InMemorySecureStore(), defaults: freshDefaults())
        try storage.save(sampleTokens())
        storage.clear()
        #expect(storage.current() == nil)
    }

    @Test("FR-AUTH-10 최근 로그인 수단은 기기 설정에 남는다")
    func lastProvider() {
        let defaults = freshDefaults()
        DeviceSettings(defaults: defaults).lastSignInProvider = .kakao
        #expect(DeviceSettings(defaults: defaults).lastSignInProvider == .kakao)
        DeviceSettings(defaults: defaults).lastSignInProvider = nil
        #expect(DeviceSettings(defaults: defaults).lastSignInProvider == nil)
    }
}

@Suite("내 정보 저장소 (FR-SET-01, NFR-OFF-01)")
struct MeStoreTests {
    @Test("FR-SET-01 내 정보를 저장하고 그대로 읽는다")
    func roundTrip() async throws {
        let store = MeStore(database: try .inMemory())
        try await store.save(sampleMe())
        #expect(try await store.current() == sampleMe())
    }

    @Test("NFR-OFF-01 구독하면 현재 값과 바뀐 값을 받는다")
    func observe() async throws {
        let store = MeStore(database: try .inMemory())
        var iterator = store.observe().makeAsyncIterator()
        #expect(await iterator.next() == .some(nil))
        try await store.save(sampleMe())
        #expect(await iterator.next() == sampleMe())
        try await store.save(sampleMe(timeZone: "Asia/Tokyo"))
        #expect(await iterator.next()??.timeZone == "Asia/Tokyo")
    }

    @Test("FR-AUTH-05 AC1 기기 데이터를 모두 지운다")
    func clearAll() async throws {
        let database = try DuriseoDatabase.inMemory()
        let store = MeStore(database: database)
        try await store.save(sampleMe())
        try await database.clearAll()
        #expect(try await store.current() == nil)
    }
}
