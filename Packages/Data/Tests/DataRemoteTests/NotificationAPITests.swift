import Domain
import Foundation
import Testing
@testable import DataRemote

private func client(_ host: String) -> NotificationAPI {
    NotificationAPI(client: APIClient(
        config: APIClientConfig(host: host, appVersion: "1.0.0", appBuild: "1", osMajorVersion: 17, logsFullTraffic: false),
        session: StubURLProtocol.makeSession(),
        log: { _ in }
    ))
}

@Suite("알림 API (API.md 3.5)")
struct NotificationAPITests {
    @Test("FR-NOTI-05 AC2 API GET notifications는 cursor size로 페이지를 받는다")
    func list() async throws {
        let body = #"{"items":[{"id":"n1","type":"PARTNER_CREATED","title":"[상대 이름]님이 메모를 남겼어요","body":"여행 숙소","targetType":"MEMO","targetId":"m1","read":false,"createdAt":"2026-10-12T00:12:00Z"}],"nextCursor":"c2"}"#
        let host = StubURLProtocol.register(.response(status: 200, body: Data(body.utf8)))
        let page = try await client(host).list(cursor: "c1", size: 20)
        #expect(page.items.map(\.id) == ["n1"])
        #expect(page.items[0].targetType == "MEMO" && !page.items[0].read)
        #expect(page.nextCursor == "c2")
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.url?.path == "/api/v1/notifications")
        let query = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
        #expect(query.map(\.name) == ["cursor", "size"])
    }

    @Test("FR-CAL-01 AC4 API GET notifications unread-count")
    func unreadCount() async throws {
        let host = StubURLProtocol.register(.response(status: 200, body: Data(#"{"count":3}"#.utf8)))
        #expect(try await client(host).unreadCount() == 3)
        #expect(try #require(StubURLProtocol.requests(host: host).first).url?.path == "/api/v1/notifications/unread-count")
    }

    @Test("FR-NOTI-05 AC3 API PUT notifications id read")
    func read() async throws {
        let host = StubURLProtocol.register(.response(status: 204, body: Data()))
        try await client(host).markRead(id: "n1")
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.httpMethod == "PUT")
        #expect(request.url?.path == "/api/v1/notifications/n1/read")
    }
}
