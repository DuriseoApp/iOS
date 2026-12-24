import Domain
import Foundation

/// 알림 서버 호출 (API.md 3.5)
public protocol NotificationRemote: Sendable {
    /// `GET /notifications?cursor=&size=` (최근 30일, 최신순)
    func list(cursor: String?, size: Int) async throws(DataError) -> PageResponse<AppNotification>
    /// `GET /notifications/unread-count`
    func unreadCount() async throws(DataError) -> Int
    /// `PUT /notifications/{id}/read` → 204
    func markRead(id: String) async throws(DataError)
}

public struct NotificationAPI: NotificationRemote {
    private let client: APIClient

    public init(client: APIClient) {
        self.client = client
    }

    public func list(cursor: String?, size: Int) async throws(DataError) -> PageResponse<AppNotification> {
        var query: [URLQueryItem] = []
        if let cursor { query.append(URLQueryItem(name: "cursor", value: cursor)) }
        query.append(URLQueryItem(name: "size", value: String(size)))
        return try await client.send(APIRequest(method: .get, path: "/notifications", query: query))
    }

    public func unreadCount() async throws(DataError) -> Int {
        let response: CountResponse = try await client.send(APIRequest(method: .get, path: "/notifications/unread-count"))
        return response.count
    }

    public func markRead(id: String) async throws(DataError) {
        try await client.send(APIRequest(method: .put, path: "/notifications/\(id)/read"))
    }

    private struct CountResponse: Decodable {
        let count: Int
    }
}
