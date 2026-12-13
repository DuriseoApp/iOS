import Domain
import Foundation

/// 일정 서버 호출 (API.md 3.3). 리포지토리는 이 프로토콜만 안다
public protocol EventRemote: Sendable {
    /// `GET /events?from=&to=` (`to` 포함, 최대 3개월)
    func events(from: LocalDate, to: LocalDate) async throws(DataError) -> [Event]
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
}
