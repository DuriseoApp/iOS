// 응답 형식 1.1 (API.md): 성공은 봉투 없이 리소스 그대로(200/201), 204는 본문 없음.
// 최상위는 항상 객체이고, 값이 없는 필드는 null로 온다. 서버 `ApiResponses.kt`, Android와 같은 모양이다.

/// 페이지가 없는 목록 (`GET /events`, `/anniversaries`, `/memos/pinned` 등)
public struct ListResponse<Item: Decodable & Sendable>: Decodable, Sendable {
    public let items: [Item]
}

/// 페이지가 있는 목록 (`cursor`, `size`를 받는 경로). 마지막 페이지면 `nextCursor`는 nil
public struct PageResponse<Item: Decodable & Sendable>: Decodable, Sendable {
    public let items: [Item]
    public let nextCursor: String?

    public init(items: [Item], nextCursor: String?) {
        self.items = items
        self.nextCursor = nextCursor
    }
}

/// 개수가 필요한 페이지 목록 (`GET /anniversaries/past`, `GET /memos`)
public struct CountedPageResponse<Item: Decodable & Sendable>: Decodable, Sendable {
    public let items: [Item]
    public let nextCursor: String?
    public let totalCount: Int
}
