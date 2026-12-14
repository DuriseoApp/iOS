import Domain
import Foundation

/// 기념일 서버 호출 (API.md 3.3 기념일)
public protocol AnniversaryRemote: Sendable {
    /// `GET /anniversaries?from=&to=` (캘린더용, 최대 3개월)
    func month(from: LocalDate, to: LocalDate) async throws(DataError) -> [AnniversaryOccurrence]
    /// `GET /anniversaries/upcoming?cursor=&size=`
    func upcoming(cursor: String?, size: Int) async throws(DataError) -> PageResponse<AnniversaryOccurrence>
    /// `GET /anniversaries/past?cursor=&size=`
    func past(cursor: String?, size: Int) async throws(DataError) -> CountedPageResponse<PastAnniversary>
    /// `POST /anniversaries` → 201 `Anniversary` (본문은 쓰지 않는다. 목록을 다시 받는다)
    func create(_ anniversary: NewAnniversary) async throws(DataError)
    /// `PATCH /anniversaries/{id}` (바꾼 필드만) → 200 `Anniversary`
    func update(id: String, _ patch: AnniversaryPatch) async throws(DataError)
    /// `DELETE /anniversaries/{id}` → 204
    func delete(id: String) async throws(DataError)
}

public struct AnniversaryAPI: AnniversaryRemote {
    private let client: APIClient

    public init(client: APIClient) {
        self.client = client
    }

    public func month(from: LocalDate, to: LocalDate) async throws(DataError) -> [AnniversaryOccurrence] {
        let request = APIRequest(method: .get, path: "/anniversaries", query: [
            URLQueryItem(name: "from", value: from.isoString),
            URLQueryItem(name: "to", value: to.isoString),
        ])
        let response: ListResponse<AnniversaryOccurrence> = try await client.send(request)
        return response.items
    }

    public func upcoming(cursor: String?, size: Int) async throws(DataError) -> PageResponse<AnniversaryOccurrence> {
        try await client.send(APIRequest(method: .get, path: "/anniversaries/upcoming", query: Self.page(cursor, size)))
    }

    public func past(cursor: String?, size: Int) async throws(DataError) -> CountedPageResponse<PastAnniversary> {
        try await client.send(APIRequest(method: .get, path: "/anniversaries/past", query: Self.page(cursor, size)))
    }

    public func create(_ anniversary: NewAnniversary) async throws(DataError) {
        let body = Body(name: anniversary.name, date: anniversary.date, repeatsYearly: anniversary.repeatsYearly)
        try await client.send(try APIRequest.json(.post, "/anniversaries", body: body))
    }

    public func update(id: String, _ patch: AnniversaryPatch) async throws(DataError) {
        let body = Body(name: patch.name, date: patch.date, repeatsYearly: patch.repeatsYearly)
        try await client.send(try APIRequest.json(.patch, "/anniversaries/\(id)", body: body))
    }

    public func delete(id: String) async throws(DataError) {
        try await client.send(APIRequest(method: .delete, path: "/anniversaries/\(id)"))
    }

    /// 없는 필드는 보내지 않는다 (`PATCH`는 바꾼 필드만, D-156)
    private struct Body: Encodable {
        let name: String?
        let date: LocalDate?
        let repeatsYearly: Bool?

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encodeIfPresent(name, forKey: .name)
            try container.encodeIfPresent(date, forKey: .date)
            try container.encodeIfPresent(repeatsYearly, forKey: .repeatsYearly)
        }

        private enum CodingKeys: String, CodingKey {
            case name, date, repeatsYearly
        }
    }

    /// 커서는 해석하지 않고 앞 응답의 `nextCursor`를 그대로 보낸다. 없으면 첫 페이지 (API.md 1.1)
    private static func page(_ cursor: String?, _ size: Int) -> [URLQueryItem] {
        var items = [URLQueryItem(name: "size", value: String(size))]
        if let cursor { items.insert(URLQueryItem(name: "cursor", value: cursor), at: 0) }
        return items
    }
}
