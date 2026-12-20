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
    /// `GET /memos/{id}`
    func detail(id: String) async throws(DataError) -> Memo
    /// `POST /memos` → 201 `Memo`
    func create(_ memo: NewMemo) async throws(DataError) -> Memo
    /// `PATCH /memos/{id}` (바꾼 필드만, `null`은 지움) → 200 `Memo`
    func update(id: String, _ patch: MemoPatch) async throws(DataError) -> Memo
    /// `DELETE /memos/{id}` → 204
    func delete(id: String) async throws(DataError)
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

    public func detail(id: String) async throws(DataError) -> Memo {
        try await client.send(APIRequest(method: .get, path: "/memos/\(id)"))
    }

    public func create(_ memo: NewMemo) async throws(DataError) -> Memo {
        let body = CreateBody(title: memo.title, body: memo.body, notifyPartner: memo.notifyPartner)
        return try await client.send(try APIRequest.json(.post, "/memos", body: body))
    }

    public func update(id: String, _ patch: MemoPatch) async throws(DataError) -> Memo {
        try await client.send(try APIRequest.json(.patch, "/memos/\(id)", body: PatchBody(patch: patch)))
    }

    public func delete(id: String) async throws(DataError) {
        try await client.send(APIRequest(method: .delete, path: "/memos/\(id)"))
    }

    /// 없는 필드는 보내지 않는다
    private struct CreateBody: Encodable {
        let title: String?
        let body: String?
        let notifyPartner: Bool?

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encodeIfPresent(title, forKey: .title)
            try container.encodeIfPresent(body, forKey: .body)
            try container.encodeIfPresent(notifyPartner, forKey: .notifyPartner)
        }

        private enum CodingKeys: String, CodingKey { case title, body, notifyPartner }
    }

    /// 바꾼 필드만 보내고, 비운 필드는 `null`로 보낸다 (API.md "메모 쓰기 규칙" `PATCH`)
    private struct PatchBody: Encodable {
        let patch: MemoPatch

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            if case .some(let title) = patch.title {
                if let title { try container.encode(title, forKey: .title) } else { try container.encodeNil(forKey: .title) }
            }
            if case .some(let body) = patch.body {
                if let body { try container.encode(body, forKey: .body) } else { try container.encodeNil(forKey: .body) }
            }
        }

        private enum CodingKeys: String, CodingKey { case title, body }
    }
}
