import Domain
import Foundation
import Testing
@testable import DataRemote

private func client(_ host: String) -> CoupleAPI {
    CoupleAPI(client: APIClient(
        config: APIClientConfig(host: host, appVersion: "1.0.0", appBuild: "1", osMajorVersion: 17, logsFullTraffic: false),
        session: StubURLProtocol.makeSession(),
        log: { _ in }
    ))
}

private func body(_ request: URLRequest) throws -> [String: Any] {
    try JSONSerialization.jsonObject(with: try #require(request.httpBody)) as? [String: Any] ?? [:]
}

@Suite("공간·커플 API (API.md 3.2)")
struct CoupleAPITests {
    @Test("API GET invite-codes current는 InviteCode를 읽는다")
    func current() async throws {
        let host = StubURLProtocol.register(.response(status: 200, body: Data(#"{"code":"K7Q29X","expiresAt":"2026-10-17T06:40:00Z","reissueAvailableAt":"2026-10-17T06:31:00Z"}"#.utf8)))
        let code = try await client(host).currentInviteCode()
        #expect(code?.code == "K7Q29X")
        #expect(code?.expiresAt == Date(timeIntervalSince1970: 1_792_219_200))
        #expect(StubURLProtocol.requests(host: host).first?.url?.path == "/api/v1/invite-codes/current")
    }

    @Test("API GET invite-codes current의 404는 코드 없음으로 읽는다")
    func currentNotFound() async throws {
        let host = StubURLProtocol.register(.response(status: 404, body: Data(#"{"code":"NOT_FOUND","message":"m"}"#.utf8)))
        #expect(try await client(host).currentInviteCode() == nil)
    }

    @Test("API POST invite-codes의 429는 retryAfterSeconds를 읽는다")
    func tooSoon() async {
        let host = StubURLProtocol.register(.response(status: 429, body: Data(#"{"code":"INVITE_REISSUE_TOO_SOON","message":"m","details":{"retryAfterSeconds":42}}"#.utf8)))
        await #expect(throws: DataError.api(ApiError(code: "INVITE_REISSUE_TOO_SOON", details: .retryAfter(seconds: 42)))) {
            _ = try await client(host).createInviteCode()
        }
    }

    @Test("API POST couple join은 code를 보내고 CoupleJoinResult 세 필드를 읽는다")
    func join() async throws {
        let host = StubURLProtocol.register(.response(status: 200, body: Data(#"{"spaceId":"c1","restored":true,"importPending":false}"#.utf8)))
        let result = try await client(host).join(code: "K7Q29X")
        #expect(result == CoupleJoinResult(spaceId: "c1", restored: true, importPending: false))
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.httpMethod == "POST")
        #expect(try body(request)["code"] as? String == "K7Q29X")
    }

    @Test("API POST couple import는 import 값을 보내고 204를 성공으로 본다")
    func decideImport() async throws {
        let host = StubURLProtocol.register(.response(status: 204, body: Data()))
        try await client(host).decideImport(false)
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.url?.path == "/api/v1/couple/import")
        #expect(try body(request)["import"] as? Bool == false)
    }

    @Test("API PATCH space는 startDate만 보내고 Space를 읽는다")
    func startDate() async throws {
        let host = StubURLProtocol.register(.response(status: 200, body: Data(#"{"id":"c1","type":"COUPLE","togetherColor":"pick-purple","startDate":"2024-05-01","linkedAt":"2026-10-17T06:30:00Z","members":[{"userId":"u1","nickname":"주코","color":"pick-orange","hasProfileImage":false,"profileImageVersion":null}]}"#.utf8)))
        let space = try await client(host).updateStartDate(LocalDate(year: 2024, month: 5, day: 1)!)
        #expect(space.startDate?.isoString == "2024-05-01")
        #expect(space.members.count == 1)
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.httpMethod == "PATCH")
        let sent = try body(request)
        #expect(sent.keys.sorted() == ["startDate"])
        #expect(sent["startDate"] as? String == "2024-05-01")
    }

    @Test("API PATCH space colors는 바뀐 필드만 보낸다")
    func colors() async throws {
        let host = StubURLProtocol.register(.response(status: 200, body: Data(#"{"id":"c1","type":"COUPLE","togetherColor":"pick-green","startDate":null,"linkedAt":null,"members":[]}"#.utf8)))
        _ = try await client(host).updateColors(members: [], together: "pick-green")
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.url?.path == "/api/v1/space/colors")
        let sent = try body(request)
        #expect(sent.keys.sorted() == ["together"])
    }

    @Test("API DELETE couple은 204를 성공으로 본다")
    func unlink() async throws {
        let host = StubURLProtocol.register(.response(status: 204, body: Data()))
        try await client(host).unlink()
        #expect(StubURLProtocol.requests(host: host).first?.httpMethod == "DELETE")
    }
}
