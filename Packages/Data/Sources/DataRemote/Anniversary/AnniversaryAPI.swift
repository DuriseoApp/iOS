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

    /// 커서는 해석하지 않고 앞 응답의 `nextCursor`를 그대로 보낸다. 없으면 첫 페이지 (API.md 1.1)
    private static func page(_ cursor: String?, _ size: Int) -> [URLQueryItem] {
        var items = [URLQueryItem(name: "size", value: String(size))]
        if let cursor { items.insert(URLQueryItem(name: "cursor", value: cursor), at: 0) }
        return items
    }
}
