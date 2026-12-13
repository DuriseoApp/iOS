import Domain
import Foundation

public enum HTTPMethod: String, Sendable {
    case get = "GET"
    case post = "POST"
    case put = "PUT"
    case patch = "PATCH"
    case delete = "DELETE"
}

/// API 요청 하나. `path`는 `/api/v1` 뒤의 경로(`/me`, `/events` 등, API.md 3장)다.
public struct APIRequest: Sendable {
    public var method: HTTPMethod
    public var path: String
    public var query: [URLQueryItem]
    public var headers: [String: String]
    public var body: Data?
    /// access 토큰(`Authorization: Bearer`)을 붙이는지. 토큰이 필요 없는 경로는 `/auth/guest`, `/auth/social`, `/auth/refresh`뿐이다 (API.md 1장)
    public var requiresAuth: Bool

    public init(method: HTTPMethod, path: String, query: [URLQueryItem] = [], headers: [String: String] = [:], body: Data? = nil, requiresAuth: Bool = true) {
        self.method = method
        self.path = path
        self.query = query
        self.headers = headers
        self.body = body
        self.requiresAuth = requiresAuth
    }

    /// JSON 본문이 있는 요청. 인코딩에 실패하면(코드 실수) `INTERNAL_ERROR`
    public static func json(_ method: HTTPMethod, _ path: String, body: some Encodable, requiresAuth: Bool = true) throws(DataError) -> APIRequest {
        let data: Data
        do {
            data = try APIJSON.makeEncoder().encode(body)
        } catch {
            throw DataError.api(.internalError())
        }
        return APIRequest(method: method, path: path, headers: ["Content-Type": "application/json"], body: data, requiresAuth: requiresAuth)
    }
}
