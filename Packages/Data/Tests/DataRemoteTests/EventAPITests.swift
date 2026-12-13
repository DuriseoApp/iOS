import Domain
import Foundation
import Testing
@testable import DataRemote

private func client(_ host: String) -> EventAPI {
    EventAPI(client: APIClient(
        config: APIClientConfig(host: host, appVersion: "1.0.0", appBuild: "1", osMajorVersion: 17, logsFullTraffic: false),
        session: StubURLProtocol.makeSession(),
        log: { _ in }
    ))
}

@Suite("일정 API (API.md 3.3)")
struct EventAPITests {
    @Test("API GET events는 from to를 날짜로 보내고 items를 읽는다")
    func list() async throws {
        let body = #"{"items":[{"id":"e1","title":"여행","note":null,"isAllDay":true,"start":"2026-10-30","end":"2026-11-02","isTogether":true,"authorId":"u1","updatedBy":null,"reminder":null,"createdAt":"2026-10-01T00:00:00Z","updatedAt":"2026-10-01T00:00:00Z"},{"id":"e2","title":"저녁","note":"예약","isAllDay":false,"start":"2026-10-17T10:30:00Z","end":"2026-10-17T12:00:00.000Z","isTogether":false,"authorId":"u2","updatedBy":null,"reminder":{"option":"HOUR_1","fireAt":"2026-10-17T09:30:00Z"},"createdAt":"2026-10-01T00:00:00Z","updatedAt":"2026-10-01T00:00:00Z"}]}"#
        let host = StubURLProtocol.register(.response(status: 200, body: Data(body.utf8)))
        let events = try await client(host).events(from: LocalDate(year: 2026, month: 9, day: 30)!, to: LocalDate(year: 2026, month: 11, day: 1)!)
        #expect(events.map(\.id) == ["e1", "e2"])
        #expect(events[0].timing == .allDay(start: LocalDate(year: 2026, month: 10, day: 30)!, end: LocalDate(year: 2026, month: 11, day: 2)!))
        #expect(events[1].timing == .timed(start: Date(timeIntervalSince1970: 1_792_233_000), end: Date(timeIntervalSince1970: 1_792_238_400)))
        #expect(events[1].reminder?.option == .hour1)
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.httpMethod == "GET")
        #expect(request.url?.path == "/api/v1/events")
        let query = URLComponents(url: try #require(request.url), resolvingAgainstBaseURL: false)?.queryItems ?? []
        #expect(query.first { $0.name == "from" }?.value == "2026-09-30")
        #expect(query.first { $0.name == "to" }?.value == "2026-11-01")
    }

    @Test("API GET events의 모르는 알림 option은 알림 없음처럼 읽는다")
    func unknownReminder() async throws {
        let body = #"{"items":[{"id":"e1","title":"t","note":null,"isAllDay":false,"start":"2026-10-17T10:30:00Z","end":"2026-10-17T12:00:00Z","isTogether":false,"authorId":"u1","updatedBy":null,"reminder":{"option":"WEEK_1","fireAt":"2026-10-10T10:30:00Z"},"createdAt":"2026-10-01T00:00:00Z","updatedAt":"2026-10-01T00:00:00Z"}]}"#
        let host = StubURLProtocol.register(.response(status: 200, body: Data(body.utf8)))
        let events = try await client(host).events(from: LocalDate(year: 2026, month: 10, day: 1)!, to: LocalDate(year: 2026, month: 10, day: 31)!)
        #expect(events.first?.reminder?.option == nil)
    }
}
