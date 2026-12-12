import CoreCommon
import Domain
import Foundation
import Testing
@testable import DataRemote

private struct Sample: Codable, Equatable, Sendable {
    let id: String
    let createdAt: Date
    let date: LocalDate
    let note: String?
}

private func makeClient(host: String, logsFullTraffic: Bool = false, log: LogCollector = LogCollector()) -> APIClient {
    APIClient(
        config: APIClientConfig(host: host, appVersion: "1.2.0", appBuild: "34", osMajorVersion: 17, logsFullTraffic: logsFullTraffic),
        session: StubURLProtocol.makeSession(),
        log: log.sink
    )
}

private func json(_ text: String) -> Data { Data(text.utf8) }

@Suite("응답 형식 1.1과 공통 규약 (API.md 1장·1.1)")
struct APIClientTests {
    @Test("API 1장 요청 주소는 호스트 뒤에 api v1 경로를 붙인다")
    func url() async throws {
        let host = StubURLProtocol.register(.response(status: 204, body: Data()))
        try await makeClient(host: host).send(APIRequest(method: .get, path: "/events", query: [URLQueryItem(name: "from", value: "2026-10-01")]))
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.url?.absoluteString == "https://\(host)/api/v1/events?from=2026-10-01")
        #expect(request.httpMethod == "GET")
    }

    @Test("D-194 모든 요청에 공통 헤더 4개를 붙인다")
    func commonHeaders() async throws {
        let host = StubURLProtocol.register(.response(status: 204, body: Data()))
        try await makeClient(host: host).send(APIRequest(method: .post, path: "/auth/guest"))
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.value(forHTTPHeaderField: "X-Platform") == "IOS")
        #expect(request.value(forHTTPHeaderField: "X-App-Version") == "1.2.0")
        #expect(request.value(forHTTPHeaderField: "X-App-Build") == "34")
        #expect(request.value(forHTTPHeaderField: "X-OS-Version") == "17")
    }

    @Test("D-194 OS 버전은 iOS 메이저 버전 정수만 보낸다")
    func osMajor() {
        let config = APIClientConfig(appConfig: .init(apiHost: "h", adsMode: .off, appVersion: "1", appBuild: "1"), logsFullTraffic: false)
        #expect(config.osMajorVersion == ProcessInfo.processInfo.operatingSystemVersion.majorVersion)
        #expect(config.osMajorVersion >= 17)
    }

    @Test("API 1.1 단건 성공 응답은 봉투 없이 읽고 일시·날짜를 바꾼다")
    func single() async throws {
        let host = StubURLProtocol.register(.response(status: 200, body: json(#"{"id":"a1","createdAt":"2026-10-17T06:30:00Z","date":"2026-10-17","note":null}"#)))
        let sample: Sample = try await makeClient(host: host).send(APIRequest(method: .get, path: "/x"))
        #expect(sample.id == "a1")
        #expect(sample.createdAt == Date(timeIntervalSince1970: 1_792_218_600))
        #expect(sample.date.isoString == "2026-10-17")
        #expect(sample.note == nil)
    }

    @Test("API 1장 요청의 일시는 초 단위 Z, 날짜는 YYYY-MM-DD로 쓴다")
    func encodeBody() async throws {
        let host = StubURLProtocol.register(.response(status: 204, body: Data()))
        let body = Sample(id: "b", createdAt: Date(timeIntervalSince1970: 1_792_218_600.75), date: try #require(LocalDate(isoString: "2026-01-02")), note: nil)
        try await makeClient(host: host).send(try APIRequest.json(.post, "/x", body: body))
        let request = try #require(StubURLProtocol.requests(host: host).first)
        let text = String(decoding: try #require(request.httpBody), as: UTF8.self)
        #expect(text.contains(#""createdAt":"2026-10-17T06:30:00Z""#))
        #expect(text.contains(#""date":"2026-01-02""#))
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
    }

    @Test("API 1.1 페이지 목록은 items와 nextCursor를 읽고 마지막 페이지는 nil이다")
    func pages() async throws {
        let host = StubURLProtocol.register(.response(status: 200, body: json(#"{"items":[{"v":1},{"v":2}],"nextCursor":null}"#)))
        struct Item: Decodable, Sendable { let v: Int }
        let page: PageResponse<Item> = try await makeClient(host: host).send(APIRequest(method: .get, path: "/memos"))
        #expect(page.items.map(\.v) == [1, 2])
        #expect(page.nextCursor == nil)
    }

    @Test("API 1.1 개수가 있는 목록은 totalCount를 읽는다")
    func countedPage() async throws {
        let host = StubURLProtocol.register(.response(status: 200, body: json(#"{"items":[],"nextCursor":"c2","totalCount":7}"#)))
        struct Item: Decodable, Sendable { let v: Int }
        let page: CountedPageResponse<Item> = try await makeClient(host: host).send(APIRequest(method: .get, path: "/anniversaries/past"))
        #expect(page.nextCursor == "c2")
        #expect(page.totalCount == 7)
    }

    @Test("API 1.1 204 응답은 본문 없이 성공이다")
    func noContent() async throws {
        let host = StubURLProtocol.register(.response(status: 204, body: Data()))
        try await makeClient(host: host).send(APIRequest(method: .delete, path: "/memos/1/pin"))
    }

    @Test("API 1.1 오류 본문은 code와 traceId를 읽고 message는 버린다")
    func errorBody() async throws {
        let host = StubURLProtocol.register(.response(status: 404, body: json(#"{"code":"NOT_FOUND","message":"없어요","details":null,"traceId":"t-1"}"#)))
        await #expect(throws: DataError.api(ApiError(code: "NOT_FOUND", details: nil, traceId: "t-1"))) {
            try await makeClient(host: host).send(APIRequest(method: .get, path: "/memos/1"))
        }
    }

    @Test("API 1.1 VALIDATION_FAILED의 details.fields를 필드와 이유로 읽는다")
    func validationDetails() async throws {
        let host = StubURLProtocol.register(.response(status: 400, body: json(#"{"code":"VALIDATION_FAILED","message":"m","details":{"fields":[{"field":"title","reason":"TOO_LONG"},{"field":"members[0].color","reason":"INVALID"}]},"traceId":null}"#)))
        let expected = ApiError(code: "VALIDATION_FAILED", details: .fields([FieldError(field: "title", rawReason: "TOO_LONG"), FieldError(field: "members[0].color", rawReason: "INVALID")]), traceId: nil)
        await #expect(throws: DataError.api(expected)) {
            try await makeClient(host: host).send(APIRequest(method: .post, path: "/events"))
        }
    }

    @Test("API 1.1 INVITE_REISSUE_TOO_SOON의 retryAfterSeconds를 읽는다")
    func retryAfter() async throws {
        let host = StubURLProtocol.register(.response(status: 429, body: json(#"{"code":"INVITE_REISSUE_TOO_SOON","message":"m","details":{"retryAfterSeconds":42},"traceId":"t"}"#)))
        await #expect(throws: DataError.api(ApiError(code: "INVITE_REISSUE_TOO_SOON", details: .retryAfter(seconds: 42), traceId: "t"))) {
            try await makeClient(host: host).send(APIRequest(method: .post, path: "/couple/invite"))
        }
    }

    @Test("API 1.1 details 모양이 약속과 다르면 nil로 둔다")
    func malformedDetails() async throws {
        let host = StubURLProtocol.register(.response(status: 429, body: json(#"{"code":"INVITE_RATE_LIMITED","message":"m","details":{"retryAfterSeconds":"soon"},"traceId":null}"#)))
        await #expect(throws: DataError.api(ApiError(code: "INVITE_RATE_LIMITED", details: nil, traceId: nil))) {
            try await makeClient(host: host).send(APIRequest(method: .post, path: "/couple/join"))
        }
    }

    @Test("API 1.1 JSON이 아닌 오류 본문은 INTERNAL_ERROR다")
    func htmlError() async throws {
        let host = StubURLProtocol.register(.response(status: 502, body: json("<html>Bad Gateway</html>")))
        await #expect(throws: DataError.api(.internalError())) {
            try await makeClient(host: host).send(APIRequest(method: .get, path: "/me"))
        }
    }

    @Test("API 1.1 모양이 맞지 않는 성공 본문은 INTERNAL_ERROR다")
    func malformedSuccess() async throws {
        let host = StubURLProtocol.register(.response(status: 200, body: json(#"{"id":1}"#)))
        await #expect(throws: DataError.api(.internalError())) {
            let _: Sample = try await makeClient(host: host).send(APIRequest(method: .get, path: "/x"))
        }
    }

    @Test("ARCH 3장 호스트가 비어 있으면 요청하지 않고 INTERNAL_ERROR다")
    func emptyHost() async throws {
        await #expect(throws: DataError.api(.internalError())) {
            try await makeClient(host: "  ").send(APIRequest(method: .get, path: "/me"))
        }
    }

    @Test("NFR-OFF-02 연결이 끊기면 offline이다")
    func notConnected() async throws {
        let host = StubURLProtocol.register(.failure(.notConnectedToInternet))
        await #expect(throws: DataError.offline) {
            try await makeClient(host: host).send(APIRequest(method: .get, path: "/me"))
        }
    }

    @Test("NFR-OFF-02 시간 초과는 offline이다")
    func timedOut() async throws {
        let host = StubURLProtocol.register(.failure(.timedOut))
        await #expect(throws: DataError.offline) {
            try await makeClient(host: host).send(APIRequest(method: .get, path: "/me"))
        }
    }

    @Test("NFR-SEC-01 Release 로그에는 Authorization 값과 본문이 없다")
    func releaseLog() async throws {
        let host = StubURLProtocol.register(.response(status: 200, body: json(#"{"accessToken":"secret-access"}"#)))
        let log = LogCollector()
        struct Token: Decodable, Sendable { let accessToken: String }
        let _: Token = try await makeClient(host: host, logsFullTraffic: false, log: log)
            .send(APIRequest(method: .post, path: "/auth/refresh", headers: ["Authorization": "Bearer secret-token"], body: json(#"{"refreshToken":"secret-refresh"}"#)))
        #expect(!log.all.isEmpty)
        for line in log.all {
            #expect(!line.contains("secret-token"))
            #expect(!line.contains("secret-access"))
            #expect(!line.contains("secret-refresh"))
        }
    }

    @Test("NFR-SEC-01 Debug 로그는 요청과 응답 전체를 남긴다")
    func debugLog() async throws {
        let host = StubURLProtocol.register(.response(status: 200, body: json(#"{"accessToken":"debug-access"}"#)))
        let log = LogCollector()
        struct Token: Decodable, Sendable { let accessToken: String }
        let _: Token = try await makeClient(host: host, logsFullTraffic: true, log: log)
            .send(APIRequest(method: .post, path: "/auth/refresh", headers: ["Authorization": "Bearer debug-token"]))
        #expect(log.all.contains { $0.contains("debug-token") })
        #expect(log.all.contains { $0.contains("debug-access") })
    }
}
