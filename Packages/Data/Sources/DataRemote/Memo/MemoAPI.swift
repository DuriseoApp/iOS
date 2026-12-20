import Domain
import Foundation

/// `GET /memos` 응답: 페이지 + 지금 보기 개수 + 고정되지 않은 내 즐겨찾기 개수 (API.md 3.4)
public struct MemoPageResponse: Decodable, Sendable {
    public let items: [Memo]
    public let nextCursor: String?
    public let totalCount: Int
    public let favoriteCount: Int

    public init(items: [Memo], nextCursor: String?, totalCount: Int, favoriteCount: Int) {
        self.items = items
        self.nextCursor = nextCursor
        self.totalCount = totalCount
        self.favoriteCount = favoriteCount
    }
}

/// 메모 서버 호출 (API.md 3.4 메모)
public protocol MemoRemote: Sendable {
    /// `GET /memos?view=&cursor=&size=`
    func list(view: MemoView, cursor: String?, size: Int) async throws(DataError) -> MemoPageResponse
    /// `GET /memos/pinned` (최근 고정순)
    func pinned() async throws(DataError) -> [Memo]
    /// `PUT`(true)·`DELETE`(false) `/memos/{id}/pin` → 204
    func setPinned(id: String, _ pinned: Bool) async throws(DataError)
    /// `PUT`(true)·`DELETE`(false) `/memos/{id}/favorite` → 204
    func setFavorite(id: String, _ favorite: Bool) async throws(DataError)
}

public struct MemoAPI: MemoRemote {
    private let client: APIClient

    public init(client: APIClient) {
        self.client = client
    }

    public func list(view: MemoView, cursor: String?, size: Int) async throws(DataError) -> MemoPageResponse {
        var query = [URLQueryItem(name: "view", value: view.rawValue)]
        if let cursor { query.append(URLQueryItem(name: "cursor", value: cursor)) }
        query.append(URLQueryItem(name: "size", value: String(size)))
        return try await client.send(APIRequest(method: .get, path: "/memos", query: query))
    }

    public func pinned() async throws(DataError) -> [Memo] {
        let response: ListResponse<Memo> = try await client.send(APIRequest(method: .get, path: "/memos/pinned"))
        return response.items
    }

    public func setPinned(id: String, _ pinned: Bool) async throws(DataError) {
        try await client.send(APIRequest(method: pinned ? .put : .delete, path: "/memos/\(id)/pin"))
    }

    public func setFavorite(id: String, _ favorite: Bool) async throws(DataError) {
        try await client.send(APIRequest(method: favorite ? .put : .delete, path: "/memos/\(id)/favorite"))
    }
}
