import Domain
import Foundation
import Testing
@testable import DataRemote

private func client(_ host: String) -> MemoAPI {
    MemoAPI(client: APIClient(
        config: APIClientConfig(host: host, appVersion: "1.0.0", appBuild: "1", osMajorVersion: 17, logsFullTraffic: false),
        session: StubURLProtocol.makeSession(),
        log: { _ in }
    ))
}

private func query(_ request: URLRequest) -> [String: String] {
    let items = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
    return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
}

private let memoJSON = #"{"id":"m1","title":null,"body":"우유, 계란","authorId":"u1","isPinned":false,"pinnedAt":null,"isFavorite":true,"createdAt":"2026-10-12T00:12:00Z","updatedAt":"2026-10-12T00:12:00Z"}"#

@Suite("메모 API (API.md 3.4)")
struct MemoAPITests {
    @Test("API GET memos는 view cursor size로 페이지와 두 개수를 받는다")
    func list() async throws {
        let body = #"{"items":["# + memoJSON + #"],"nextCursor":"c2","totalCount":7,"favoriteCount":2}"#
        let host = StubURLProtocol.register(.response(status: 200, body: Data(body.utf8)))
        let page = try await client(host).list(view: .oldest, cursor: "c1", size: 20)
        #expect(page.items.map(\.id) == ["m1"])
        #expect(page.items[0].title == nil && page.items[0].isFavorite)
        #expect(page.nextCursor == "c2" && page.totalCount == 7 && page.favoriteCount == 2)
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.url?.path == "/api/v1/memos")
        #expect(query(request) == ["view": "oldest", "cursor": "c1", "size": "20"])
    }

    @Test("API GET memos pinned는 고정 메모 전체를 받는다")
    func pinned() async throws {
        let host = StubURLProtocol.register(.response(status: 200, body: Data((#"{"items":["# + memoJSON + "]}").utf8)))
        let items = try await client(host).pinned()
        #expect(items.map(\.id) == ["m1"])
        #expect(try #require(StubURLProtocol.requests(host: host).first).url?.path == "/api/v1/memos/pinned")
    }

    @Test("API PUT DELETE memos id pin")
    func pin() async throws {
        let host = StubURLProtocol.register(.response(status: 204, body: Data()))
        try await client(host).setPinned(id: "m1", true)
        try await client(host).setPinned(id: "m1", false)
        let requests = StubURLProtocol.requests(host: host)
        #expect(requests.map(\.httpMethod) == ["PUT", "DELETE"])
        #expect(requests.map { $0.url?.path } == ["/api/v1/memos/m1/pin", "/api/v1/memos/m1/pin"])
    }

    @Test("API PUT DELETE memos id favorite")
    func favorite() async throws {
        let host = StubURLProtocol.register(.response(status: 204, body: Data()))
        try await client(host).setFavorite(id: "m1", true)
        try await client(host).setFavorite(id: "m1", false)
        let requests = StubURLProtocol.requests(host: host)
        #expect(requests.map(\.httpMethod) == ["PUT", "DELETE"])
        #expect(requests.map { $0.url?.path } == ["/api/v1/memos/m1/favorite", "/api/v1/memos/m1/favorite"])
    }

    private func body(_ request: URLRequest) throws -> [String: Any] {
        let data = try #require(request.httpBody ?? request.httpBodyStream.map { stream in
            stream.open()
            defer { stream.close() }
            var data = Data()
            var buffer = [UInt8](repeating: 0, count: 4096)
            while stream.hasBytesAvailable {
                let count = stream.read(&buffer, maxLength: buffer.count)
                if count <= 0 { break }
                data.append(buffer, count: count)
            }
            return data
        })
        return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    @Test("API GET memos id")
    func detail() async throws {
        let host = StubURLProtocol.register(.response(status: 200, body: Data(memoJSON.utf8)))
        let memo = try await client(host).detail(id: "m1")
        #expect(memo.id == "m1" && memo.isFavorite)
        #expect(try #require(StubURLProtocol.requests(host: host).first).url?.path == "/api/v1/memos/m1")
    }

    @Test("FR-MEMO-02 FR-NOTI-04 API POST memos는 있는 필드만 보낸다")
    func create() async throws {
        let host = StubURLProtocol.register(.response(status: 201, body: Data(memoJSON.utf8)))
        _ = try await client(host).create(NewMemo(title: "장보기", body: nil, notifyPartner: true))
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.path == "/api/v1/memos")
        let json = try body(request)
        #expect(json.keys.sorted() == ["notifyPartner", "title"])
        #expect(json["notifyPartner"] as? Bool == true)
    }

    @Test("FR-MEMO-03 API PATCH memos는 바꾼 필드만, 비운 필드는 null로 보낸다")
    func update() async throws {
        let host = StubURLProtocol.register(.response(status: 200, body: Data(memoJSON.utf8)))
        _ = try await client(host).update(id: "m1", MemoPatch(body: .some(nil)))
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.httpMethod == "PATCH")
        #expect(request.url?.path == "/api/v1/memos/m1")
        let json = try body(request)
        #expect(json.keys.sorted() == ["body"])
        #expect(json["body"] is NSNull)
    }

    @Test("API DELETE memos id는 204")
    func delete() async throws {
        let host = StubURLProtocol.register(.response(status: 204, body: Data()))
        try await client(host).delete(id: "m1")
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.httpMethod == "DELETE")
        #expect(request.url?.path == "/api/v1/memos/m1")
    }
}
