import Domain
import Foundation
import Testing
@testable import DataRemote

private func client(_ host: String) -> AnniversaryAPI {
    AnniversaryAPI(client: APIClient(
        config: APIClientConfig(host: host, appVersion: "1.0.0", appBuild: "1", osMajorVersion: 17, logsFullTraffic: false),
        session: StubURLProtocol.makeSession(),
        log: { _ in }
    ))
}

private func query(_ request: URLRequest) -> [String: String] {
    let items = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
    return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
}

@Suite("기념일 API (API.md 3.3)")
struct AnniversaryAPITests {
    @Test("API GET anniversaries는 from to로 캘린더용 기념일을 받는다")
    func month() async throws {
        let body = #"{"items":[{"anniversaryId":null,"kind":"AUTO","name":"200일","date":"2026-10-23","daysLeft":11,"repeatsYearly":false,"authorId":null},{"anniversaryId":"a1","kind":"CUSTOM","name":"생일","date":"2026-10-23","daysLeft":11,"repeatsYearly":true,"authorId":"u1"}]}"#
        let host = StubURLProtocol.register(.response(status: 200, body: Data(body.utf8)))
        let items = try await client(host).month(from: LocalDate(year: 2026, month: 9, day: 30)!, to: LocalDate(year: 2026, month: 11, day: 1)!)
        #expect(items.map(\.name) == ["200일", "생일"])
        #expect(items[1].kind == .custom && items[1].repeatsYearly)
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.url?.path == "/api/v1/anniversaries")
        #expect(query(request) == ["from": "2026-09-30", "to": "2026-11-01"])
    }

    @Test("API GET anniversaries upcoming은 커서를 그대로 보내고 nextCursor를 읽는다")
    func upcoming() async throws {
        let body = #"{"items":[{"anniversaryId":null,"kind":"AUTO","name":"1주년","date":"2027-04-07","daysLeft":177,"repeatsYearly":false,"authorId":null}],"nextCursor":"abc"}"#
        let host = StubURLProtocol.register(.response(status: 200, body: Data(body.utf8)))
        let page = try await client(host).upcoming(cursor: "xyz", size: 50)
        #expect(page.nextCursor == "abc")
        #expect(page.items.first?.name == "1주년")
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.url?.path == "/api/v1/anniversaries/upcoming")
        #expect(query(request) == ["cursor": "xyz", "size": "50"])
    }

    @Test("API GET anniversaries past는 totalCount를 읽고 첫 페이지는 커서가 없다")
    func past() async throws {
        let body = #"{"items":[{"anniversaryId":"p1","name":"제주 여행 출발","date":"2026-08-01","authorId":"u2"}],"nextCursor":null,"totalCount":2}"#
        let host = StubURLProtocol.register(.response(status: 200, body: Data(body.utf8)))
        let page = try await client(host).past(cursor: nil, size: 50)
        #expect(page.totalCount == 2)
        #expect(page.nextCursor == nil)
        #expect(page.items.first?.anniversaryId == "p1")
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(query(request) == ["size": "50"])
    }

    private static let anniversaryJSON = #"{"id":"a1","name":"처음 여행 간 날","date":"2026-12-05","repeatsYearly":true,"authorId":"u1","createdAt":"2026-10-01T00:00:00Z","updatedAt":"2026-10-01T00:00:00Z"}"#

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

    @Test("FR-ANNIV-03 AC1 API POST anniversaries는 이름 날짜 매년 반복을 보낸다")
    func create() async throws {
        let host = StubURLProtocol.register(.response(status: 201, body: Data(Self.anniversaryJSON.utf8)))
        try await client(host).create(NewAnniversary(name: "처음 여행 간 날", date: LocalDate(year: 2026, month: 12, day: 5)!, repeatsYearly: true))
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.path == "/api/v1/anniversaries")
        let json = try body(request)
        #expect(json["name"] as? String == "처음 여행 간 날")
        #expect(json["date"] as? String == "2026-12-05")
        #expect(json["repeatsYearly"] as? Bool == true)
    }

    @Test("D-156 API PATCH anniversaries는 바꾼 필드만 보낸다")
    func update() async throws {
        let host = StubURLProtocol.register(.response(status: 200, body: Data(Self.anniversaryJSON.utf8)))
        try await client(host).update(id: "a1", AnniversaryPatch(repeatsYearly: false))
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.httpMethod == "PATCH")
        #expect(request.url?.path == "/api/v1/anniversaries/a1")
        let json = try body(request)
        #expect(json.keys.sorted() == ["repeatsYearly"])
        #expect(json["repeatsYearly"] as? Bool == false)
    }

    @Test("API DELETE anniversaries id는 204")
    func delete() async throws {
        let host = StubURLProtocol.register(.response(status: 204, body: Data()))
        try await client(host).delete(id: "a1")
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.httpMethod == "DELETE")
        #expect(request.url?.path == "/api/v1/anniversaries/a1")
    }
}
