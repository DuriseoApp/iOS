import Domain
import Foundation
import Testing
@testable import DataRemote

private func client(_ host: String) -> ProfileAPI {
    ProfileAPI(client: APIClient(
        config: APIClientConfig(host: host, appVersion: "1.0.0", appBuild: "1", osMajorVersion: 17, logsFullTraffic: false),
        session: StubURLProtocol.makeSession(),
        log: { _ in }
    ), boundary: { "B" })
}

private func body(of request: URLRequest) -> Data {
    request.httpBody ?? Data()
}

@Suite("프로필 API (API.md 3.1, 8.1)")
struct ProfileAPITests {
    @Test("FR-AUTH-07 AC2 API PATCH me에 nickname만 보낸다")
    func nickname() async throws {
        let host = StubURLProtocol.register(.response(status: 200, body: meJSON()))
        let me = try await client(host).updateNickname("주코")
        #expect(me.nickname == "주코")
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.httpMethod == "PATCH")
        #expect(request.url?.path == "/api/v1/me")
        let json = try JSONSerialization.jsonObject(with: body(of: request)) as? [String: String]
        #expect(json == ["nickname": "주코"])
    }

    @Test("FR-AUTH-07 AC3 API PUT me profile-image는 multipart 필드 file 하나")
    func upload() async throws {
        let host = StubURLProtocol.register(.response(status: 204, body: Data()))
        try await client(host).uploadPhoto(Data([0xFF, 0xD8, 0xFF]), mimeType: "image/jpeg")
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.httpMethod == "PUT")
        #expect(request.url?.path == "/api/v1/me/profile-image")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "multipart/form-data; boundary=B")
        var expected = Data("--B\r\nContent-Disposition: form-data; name=\"file\"; filename=\"profile.jpg\"\r\nContent-Type: image/jpeg\r\n\r\n".utf8)
        expected.append(Data([0xFF, 0xD8, 0xFF]))
        expected.append(Data("\r\n--B--\r\n".utf8))
        #expect(body(of: request) == expected)
    }

    @Test("FR-AUTH-07 AC7 API 413 IMAGE_TOO_LARGE를 그대로 던진다")
    func tooLarge() async {
        let host = StubURLProtocol.register(.response(status: 413, body: Data(#"{"code":"IMAGE_TOO_LARGE","message":"x"}"#.utf8)))
        do throws(DataError) {
            try await client(host).uploadPhoto(Data([0x89]), mimeType: "image/png")
            Issue.record("오류가 나야 해요")
        } catch {
            guard case .api(let api) = error else { Issue.record("api 오류가 아님"); return }
            #expect(api.knownCode == .imageTooLarge)
        }
    }

    @Test("FR-AUTH-07 AC5 API DELETE me profile-image")
    func delete() async throws {
        let host = StubURLProtocol.register(.response(status: 204, body: Data()))
        try await client(host).deletePhoto()
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.httpMethod == "DELETE")
        #expect(request.url?.path == "/api/v1/me/profile-image")
    }

    @Test("FR-AUTH-07 API GET users id profile-image는 v로 버전을 붙이고 바이트를 그대로 받는다")
    func photo() async throws {
        let bytes = Data([0xFF, 0xD8, 0xFF, 0x01])
        let host = StubURLProtocol.register(.response(status: 200, body: bytes))
        let data = try await client(host).photo(ProfilePhotoKey(userId: "p1", version: "v9"))
        #expect(data == bytes)
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.url?.path == "/api/v1/users/p1/profile-image")
        #expect(request.url?.query == "v=v9")
    }
}
