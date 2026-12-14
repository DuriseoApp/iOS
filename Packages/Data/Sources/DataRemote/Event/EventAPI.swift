import Domain
import Foundation

/// 일정 서버 호출 (API.md 3.3). 리포지토리는 이 프로토콜만 안다
public protocol EventRemote: Sendable {
    /// `GET /events?from=&to=` (`to` 포함, 최대 3개월)
    func events(from: LocalDate, to: LocalDate) async throws(DataError) -> [Event]
    /// `GET /events/{id}`
    func event(id: String) async throws(DataError) -> Event
    /// `POST /events` → 201 `Event`
    func create(_ event: NewEvent) async throws(DataError) -> Event
    /// `PATCH /events/{id}` (바뀐 필드만)
    func update(id: String, _ patch: EventPatch) async throws(DataError) -> Event
    /// `DELETE /events/{id}` → 204
    func delete(id: String) async throws(DataError)
    /// `PUT /events/{id}/reminder` → 200 `Event`
    func putReminder(id: String, option: ReminderOption) async throws(DataError) -> Event
    /// `DELETE /events/{id}/reminder` → 204 (없어도 204)
    func deleteReminder(id: String) async throws(DataError)
}

public struct EventAPI: EventRemote {
    private let client: APIClient

    public init(client: APIClient) {
        self.client = client
    }

    public func events(from: LocalDate, to: LocalDate) async throws(DataError) -> [Event] {
        let request = APIRequest(method: .get, path: "/events", query: [
            URLQueryItem(name: "from", value: from.isoString),
            URLQueryItem(name: "to", value: to.isoString),
        ])
        let response: ListResponse<Event> = try await client.send(request)
        return response.items
    }

    public func event(id: String) async throws(DataError) -> Event {
        try await client.send(APIRequest(method: .get, path: "/events/\(id)"))
    }

    public func create(_ event: NewEvent) async throws(DataError) -> Event {
        try await client.send(try APIRequest.json(.post, "/events", body: CreateBody(event)))
    }

    public func update(id: String, _ patch: EventPatch) async throws(DataError) -> Event {
        try await client.send(try APIRequest.json(.patch, "/events/\(id)", body: PatchBody(patch)))
    }

    public func delete(id: String) async throws(DataError) {
        try await client.send(APIRequest(method: .delete, path: "/events/\(id)"))
    }

    public func putReminder(id: String, option: ReminderOption) async throws(DataError) -> Event {
        try await client.send(try APIRequest.json(.put, "/events/\(id)/reminder", body: ReminderBody(option: option.rawValue)))
    }

    public func deleteReminder(id: String) async throws(DataError) {
        try await client.send(APIRequest(method: .delete, path: "/events/\(id)/reminder"))
    }

    private enum Keys: String, CodingKey {
        case title, note, isAllDay, start, end, isTogether, notifyPartner
    }

    /// `isAllDay`와 짝이 맞는 `start`·`end` (종일은 날짜, 아니면 UTC 일시)
    private static func encode(_ timing: EventTiming, into container: inout KeyedEncodingContainer<Keys>) throws {
        switch timing {
        case .allDay(let start, let end):
            try container.encode(true, forKey: .isAllDay)
            try container.encode(start, forKey: .start)
            try container.encode(end, forKey: .end)
        case .timed(let start, let end):
            try container.encode(false, forKey: .isAllDay)
            try container.encode(start, forKey: .start)
            try container.encode(end, forKey: .end)
        }
    }

    /// 개인 공간이면 `isTogether`·`notifyPartner`를 보내지 않는다 (생략하면 false·true, API 3.3 "쓰기 규칙")
    private struct CreateBody: Encodable {
        let event: NewEvent

        init(_ event: NewEvent) {
            self.event = event
        }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: Keys.self)
            try container.encode(event.title, forKey: .title)
            try container.encodeIfPresent(event.note, forKey: .note)
            try EventAPI.encode(event.timing, into: &container)
            try container.encodeIfPresent(event.isTogether, forKey: .isTogether)
            try container.encodeIfPresent(event.notifyPartner, forKey: .notifyPartner)
        }
    }

    /// 없는 필드는 바꾸지 않는다. `note: null`은 메모 지우기 (API 3.3 "쓰기 규칙")
    private struct PatchBody: Encodable {
        let patch: EventPatch

        init(_ patch: EventPatch) {
            self.patch = patch
        }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: Keys.self)
            try container.encodeIfPresent(patch.title, forKey: .title)
            switch patch.note {
            case .keep: break
            case .clear: try container.encodeNil(forKey: .note)
            case .set(let note): try container.encode(note, forKey: .note)
            }
            if let timing = patch.timing {
                try EventAPI.encode(timing, into: &container)
            }
            try container.encodeIfPresent(patch.isTogether, forKey: .isTogether)
        }
    }

    private struct ReminderBody: Encodable {
        let option: String
    }
}
