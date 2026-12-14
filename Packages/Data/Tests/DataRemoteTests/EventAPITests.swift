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

@Suite("일정 쓰기 API (API.md 3.3 쓰기 규칙)")
struct EventWriteAPITests {
    private let eventJSON = #"{"id":"e1","title":"저녁","note":null,"isAllDay":false,"start":"2026-10-17T10:30:00Z","end":"2026-10-17T12:00:00Z","isTogether":true,"authorId":"u1","updatedBy":null,"reminder":null,"createdAt":"2026-10-01T00:00:00Z","updatedAt":"2026-10-01T00:00:00Z"}"#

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

    @Test("API POST events는 시간 일정을 UTC 초 단위로 보낸다")
    func createTimed() async throws {
        let host = StubURLProtocol.register(.response(status: 201, body: Data(eventJSON.utf8)))
        let event = NewEvent(title: "저녁", note: nil, timing: .timed(start: Date(timeIntervalSince1970: 1_792_233_000), end: Date(timeIntervalSince1970: 1_792_238_400)), isTogether: true, notifyPartner: false)
        _ = try await client(host).create(event)
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.path == "/api/v1/events")
        let json = try body(request)
        #expect(json["start"] as? String == "2026-10-17T10:30:00Z")
        #expect(json["end"] as? String == "2026-10-17T12:00:00Z")
        #expect(json["isAllDay"] as? Bool == false)
        #expect(json["isTogether"] as? Bool == true)
        #expect(json["notifyPartner"] as? Bool == false)
        #expect(json["note"] == nil)
    }

    @Test("API POST events 개인 공간은 isTogether와 notifyPartner를 보내지 않고 종일은 날짜로 보낸다")
    func createSolo() async throws {
        let host = StubURLProtocol.register(.response(status: 201, body: Data(eventJSON.utf8)))
        let event = NewEvent(title: "t", note: "메모", timing: .allDay(start: LocalDate(year: 2026, month: 10, day: 17)!, end: LocalDate(year: 2026, month: 10, day: 18)!), isTogether: nil, notifyPartner: nil)
        _ = try await client(host).create(event)
        let json = try body(try #require(StubURLProtocol.requests(host: host).first))
        #expect(json["start"] as? String == "2026-10-17")
        #expect(json["end"] as? String == "2026-10-18")
        #expect(json["note"] as? String == "메모")
        #expect(json.keys.contains("isTogether") == false)
        #expect(json.keys.contains("notifyPartner") == false)
    }

    @Test("API PATCH events는 바뀐 필드만 보내고 메모 지우기는 null이다")
    func patch() async throws {
        let host = StubURLProtocol.register(.response(status: 200, body: Data(eventJSON.utf8)))
        _ = try await client(host).update(id: "e1", EventPatch(title: "새 제목", note: .clear))
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.httpMethod == "PATCH")
        #expect(request.url?.path == "/api/v1/events/e1")
        let json = try body(request)
        #expect(Set(json.keys) == ["title", "note"])
        #expect(json["note"] is NSNull)
    }

    @Test("API DELETE events와 알림 PUT DELETE 경로")
    func deleteAndReminder() async throws {
        let host = StubURLProtocol.register(.response(status: 204, body: Data()))
        try await client(host).delete(id: "e1")
        try await client(host).deleteReminder(id: "e1")
        let requests = StubURLProtocol.requests(host: host)
        #expect(requests.map(\.httpMethod) == ["DELETE", "DELETE"])
        #expect(requests.map { $0.url?.path } == ["/api/v1/events/e1", "/api/v1/events/e1/reminder"])
        let put = StubURLProtocol.register(.response(status: 200, body: Data(eventJSON.utf8)))
        _ = try await client(put).putReminder(id: "e1", option: .min10)
        let request = try #require(StubURLProtocol.requests(host: put).first)
        #expect(request.httpMethod == "PUT")
        #expect(try body(request)["option"] as? String == "MIN_10")
    }
}
