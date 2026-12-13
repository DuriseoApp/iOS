import CoreCommon
import Domain
import Foundation
import os
import Testing
@testable import DataRemote

final class MemoryTokenStorage: TokenStorage {
    private let value: OSAllocatedUnfairLock<AuthTokens?>
    init(_ tokens: AuthTokens?) { value = OSAllocatedUnfairLock(initialState: tokens) }
    func current() -> AuthTokens? { value.withLock { $0 } }
    func save(_ tokens: AuthTokens) throws { value.withLock { $0 = tokens } }
    func clear() { value.withLock { $0 = nil } }
}

final class RecordingSessionEnding: SessionEnding {
    private let reasons = OSAllocatedUnfairLock(initialState: [SessionEndReason]())
    var all: [SessionEndReason] { reasons.withLock { $0 } }
    func endSession(_ reason: SessionEndReason) async { reasons.withLock { $0.append(reason) } }
}

final class Counter: Sendable {
    private let value = OSAllocatedUnfairLock(initialState: 0)
    var count: Int { value.withLock { $0 } }
    func increment() { value.withLock { $0 += 1 } }
}

func tokens(_ access: String, refresh: String = "r-1", isNewUser: Bool = false) -> AuthTokens {
    AuthTokens(accessToken: access, accessTokenExpiresAt: Date(timeIntervalSince1970: 1_792_218_600), refreshToken: refresh, refreshTokenExpiresAt: Date(timeIntervalSince1970: 1_794_810_600), isNewUser: isNewUser)
}

/// 오류 본문 (API.md 1.1: 봉투 없이 `{code, message, details, traceId}`)
private func errorBody(_ code: String) -> Data { Data(#"{"code":"\#(code)","message":"m","traceId":"t"}"#.utf8) }

private struct Harness {
    let client: APIClient
    let storage: MemoryTokenStorage
    let ending: RecordingSessionEnding
    let refreshCalls: Counter

    init(host: String, stored: AuthTokens? = tokens("a-old"), refresh: @escaping @Sendable (String) async throws(DataError) -> AuthTokens = { _ in tokens("a-new", refresh: "r-2") }) {
        let storage = MemoryTokenStorage(stored)
        let ending = RecordingSessionEnding()
        let refreshCalls = Counter()
        let refresher = TokenRefresher(tokenStorage: storage, sessionEnding: ending) { (token: String) async throws(DataError) -> AuthTokens in
            refreshCalls.increment()
            return try await refresh(token)
        }
        client = APIClient(
            config: APIClientConfig(host: host, appVersion: "1.0.0", appBuild: "1", osMajorVersion: 17, logsFullTraffic: false),
            session: StubURLProtocol.makeSession(),
            auth: AuthContext(tokenStorage: storage, refresher: refresher, sessionEnding: ending),
            log: { _ in }
        )
        self.storage = storage
        self.ending = ending
        self.refreshCalls = refreshCalls
    }
}

/// access 토큰에 따라 응답한다: `a-old`는 401(`code`), 그 밖은 204
private func expiringHost(_ code: String = "TOKEN_EXPIRED") -> String {
    StubURLProtocol.register { request in
        request.value(forHTTPHeaderField: "Authorization") == "Bearer a-old" ? .response(status: 401, body: errorBody(code)) : .response(status: 204, body: Data())
    }
}

@Suite("인증 요청과 401 처리 (API.md 1장, 단위 2 결정 4)")
struct AuthClientTests {
    @Test("API 1장 인증 경로에는 access 토큰을 붙인다")
    func bearer() async throws {
        let host = StubURLProtocol.register(.response(status: 204, body: Data()))
        try await Harness(host: host).client.send(APIRequest(method: .post, path: "/auth/logout"))
        #expect(StubURLProtocol.requests(host: host).first?.value(forHTTPHeaderField: "Authorization") == "Bearer a-old")
    }

    @Test("API 1장 게스트·소셜·갱신 경로에는 토큰을 붙이지 않는다")
    func noBearer() async throws {
        let host = StubURLProtocol.register(.response(status: 204, body: Data()))
        try await Harness(host: host).client.send(APIRequest(method: .post, path: "/auth/guest", requiresAuth: false))
        #expect(StubURLProtocol.requests(host: host).first?.value(forHTTPHeaderField: "Authorization") == nil)
    }

    @Test("API 1장 TOKEN_EXPIRED면 한 번 갱신하고 새 토큰으로 다시 보낸다")
    func refreshAndRetry() async throws {
        let host = expiringHost()
        let harness = Harness(host: host)
        try await harness.client.send(APIRequest(method: .get, path: "/me"))
        let sent = StubURLProtocol.requests(host: host).map { $0.value(forHTTPHeaderField: "Authorization") }
        #expect(sent == ["Bearer a-old", "Bearer a-new"])
        #expect(harness.refreshCalls.count == 1)
        #expect(harness.storage.current()?.refreshToken == "r-2")
        #expect(harness.ending.all.isEmpty)
    }

    @Test("단위 2 결정 4 동시에 만료된 요청들은 갱신을 한 번만 한다")
    func singleRefresh() async throws {
        let host = expiringHost()
        let harness = Harness(host: host) { _ async throws(DataError) -> AuthTokens in
            try? await Task.sleep(for: .milliseconds(100))
            return tokens("a-new", refresh: "r-2")
        }
        try await withThrowingTaskGroup(of: Void.self) { group in
            for _ in 0..<5 {
                group.addTask { try await harness.client.send(APIRequest(method: .get, path: "/me")) }
            }
            try await group.waitForAll()
        }
        #expect(harness.refreshCalls.count == 1)
        #expect(StubURLProtocol.requests(host: host).filter { $0.value(forHTTPHeaderField: "Authorization") == "Bearer a-new" }.count == 5)
    }

    @Test("FR-AUTH-02 AC3 요청이 401 SESSION_REPLACED면 갱신 없이 세션을 끝낸다")
    func sessionReplaced() async {
        let harness = Harness(host: expiringHost("SESSION_REPLACED"))
        await #expect(throws: DataError.api(ApiError(code: "SESSION_REPLACED", traceId: "t"))) {
            try await harness.client.send(APIRequest(method: .get, path: "/me"))
        }
        #expect(harness.refreshCalls.count == 0)
        #expect(harness.ending.all == [.replaced])
    }

    @Test("API 1장 401 SESSION_INVALID면 안내 없는 세션 종료")
    func sessionInvalid() async {
        let harness = Harness(host: expiringHost("SESSION_INVALID"))
        await #expect(throws: DataError.self) {
            try await harness.client.send(APIRequest(method: .get, path: "/me"))
        }
        #expect(harness.ending.all == [.invalid])
    }

    @Test("API 4.2 갱신이 SESSION_REPLACED로 실패하면 세션을 끝내고 다시 보내지 않는다")
    func refreshReplaced() async {
        let host = expiringHost()
        let harness = Harness(host: host) { _ async throws(DataError) -> AuthTokens in
            throw DataError.api(ApiError(code: "SESSION_REPLACED"))
        }
        await #expect(throws: DataError.api(ApiError(code: "SESSION_REPLACED"))) {
            try await harness.client.send(APIRequest(method: .get, path: "/me"))
        }
        #expect(harness.ending.all == [.replaced])
        #expect(StubURLProtocol.requests(host: host).count == 1)
    }

    @Test("API 4.2 갱신 중 네트워크 오류면 offline이고 토큰은 그대로 둔다")
    func refreshOffline() async {
        let harness = Harness(host: expiringHost()) { _ async throws(DataError) -> AuthTokens in
            throw DataError.offline
        }
        await #expect(throws: DataError.offline) {
            try await harness.client.send(APIRequest(method: .get, path: "/me"))
        }
        #expect(harness.storage.current()?.accessToken == "a-old")
        #expect(harness.ending.all.isEmpty)
    }

    @Test("API 1장 토큰이 없는 401은 갱신하지 않고 그대로 돌려준다")
    func noTokenNoRefresh() async {
        let host = StubURLProtocol.register(.response(status: 401, body: errorBody("TOKEN_EXPIRED")))
        let harness = Harness(host: host, stored: nil)
        await #expect(throws: DataError.self) {
            try await harness.client.send(APIRequest(method: .get, path: "/me"))
        }
        #expect(harness.refreshCalls.count == 0)
    }

    @Test("FR-AUTH-02 소셜 로그인은 provider와 token을 보낸다")
    func socialBody() async throws {
        let host = StubURLProtocol.register(.response(status: 200, body: Data(#"{"accessToken":"a","accessTokenExpiresAt":"2026-10-17T06:30:00Z","refreshToken":"r","refreshTokenExpiresAt":"2026-11-16T06:30:00Z","isNewUser":true}"#.utf8)))
        let result = try await AuthAPI(client: Harness(host: host, stored: nil).client).social(provider: .kakao, token: "kakao-token")
        #expect(result.isNewUser)
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.url?.path == "/api/v1/auth/social")
        let body = try JSONSerialization.jsonObject(with: try #require(request.httpBody)) as? [String: String]
        #expect(body == ["provider": "KAKAO", "token": "kakao-token"])
    }

    @Test("NFR-TIME-01 시간대 PATCH me는 timeZone만 보낸다")
    func timeZoneBody() async throws {
        let host = StubURLProtocol.register(.response(status: 200, body: meJSON(timeZone: "Asia/Tokyo")))
        let me = try await AuthAPI(client: Harness(host: host).client).updateTimeZone("Asia/Tokyo")
        #expect(me.timeZone == "Asia/Tokyo")
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.httpMethod == "PATCH")
        let body = try JSONSerialization.jsonObject(with: try #require(request.httpBody)) as? [String: String]
        #expect(body == ["timeZone": "Asia/Tokyo"])
    }

    @Test("API 3.1 Me를 읽는다")
    func decodeMe() async throws {
        let host = StubURLProtocol.register(.response(status: 200, body: meJSON()))
        let me = try await AuthAPI(client: Harness(host: host).client).me()
        #expect(me.accountType == .member)
        #expect(me.providers == [.google])
        #expect(me.space.type == .couple)
        #expect(me.space.partner?.nickname == "민지")
        #expect(me.space.startDate?.isoString == "2024-05-01")
        #expect(me.createdAt == Date(timeIntervalSince1970: 1_792_218_600))
    }

    @Test("API 3.1 Me의 모르는 enum 값은 공통 오류로 본다")
    func unknownEnum() async {
        let host = StubURLProtocol.register(.response(status: 200, body: meJSON(accountType: "ALIEN")))
        await #expect(throws: DataError.api(.internalError())) {
            _ = try await AuthAPI(client: Harness(host: host).client).me()
        }
    }

    @Test("NFR-SEC-01 AuthTokens 설명에 토큰 값이 없다")
    func maskedDescription() {
        let value = tokens("secret-access", refresh: "secret-refresh")
        #expect(!String(describing: value).contains("secret"))
        #expect(!String(reflecting: value).contains("secret"))
    }
}

func meJSON(accountType: String = "MEMBER", timeZone: String = "Asia/Seoul") -> Data {
    Data("""
    {"id":"u1","accountType":"\(accountType)","nickname":"주코","timeZone":"\(timeZone)","providers":["GOOGLE"],"hasProfileImage":false,"profileImageVersion":null,"createdAt":"2026-10-17T06:30:00Z",
     "space":{"id":"s1","type":"COUPLE","myColor":"pick-blue","partner":{"id":"u2","nickname":"민지","color":"pick-pink","hasProfileImage":false,"profileImageVersion":null},"togetherColor":"pick-green","startDate":"2024-05-01","linkedAt":"2026-10-17T06:30:00Z","importPending":false,"importCounts":null}}
    """.utf8)
}
