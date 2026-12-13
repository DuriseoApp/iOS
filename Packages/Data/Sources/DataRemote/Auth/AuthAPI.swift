import Domain
import Foundation

/// 인증·내 정보 서버 호출 (API.md 3.1, 4.1~4.3·4.6·4.7). 리포지토리는 이 프로토콜만 안다 (테스트에서 가짜로 바꾸려고).
public protocol AuthRemote: Sendable {
    func guest() async throws(DataError) -> AuthTokens
    func social(provider: SocialProvider, token: String) async throws(DataError) -> AuthTokens
    func link(provider: SocialProvider, token: String) async throws(DataError)
    func switchAccount(provider: SocialProvider, token: String) async throws(DataError) -> AuthTokens
    func logout() async throws(DataError)
    func me() async throws(DataError) -> Me
    /// `PATCH /me`에 `timeZone`만 보낸다 (`nickname`은 넣지 않음)
    func updateTimeZone(_ identifier: String) async throws(DataError) -> Me
    func deleteMe() async throws(DataError)
}

/// `AuthRemote`의 실제 구현. `client`는 인증 클라이언트, `refresh`만 토큰 없이 보낸다.
public struct AuthAPI: AuthRemote {
    private let client: APIClient

    public init(client: APIClient) {
        self.client = client
    }

    private struct SocialBody: Encodable {
        let provider: SocialProvider
        let token: String
    }

    private struct RefreshBody: Encodable {
        let refreshToken: String
    }

    private struct TimeZoneBody: Encodable {
        let timeZone: String
    }

    public func guest() async throws(DataError) -> AuthTokens {
        try await client.send(APIRequest(method: .post, path: "/auth/guest", requiresAuth: false))
    }

    public func social(provider: SocialProvider, token: String) async throws(DataError) -> AuthTokens {
        try await client.send(try APIRequest.json(.post, "/auth/social", body: SocialBody(provider: provider, token: token), requiresAuth: false))
    }

    public func link(provider: SocialProvider, token: String) async throws(DataError) {
        try await client.send(try APIRequest.json(.post, "/auth/link", body: SocialBody(provider: provider, token: token)))
    }

    public func switchAccount(provider: SocialProvider, token: String) async throws(DataError) -> AuthTokens {
        try await client.send(try APIRequest.json(.post, "/auth/switch", body: SocialBody(provider: provider, token: token)))
    }

    /// 토큰 없이 보내는 갱신. `TokenRefresher`가 인증 없는 클라이언트로 부른다
    public func refresh(refreshToken: String) async throws(DataError) -> AuthTokens {
        try await client.send(try APIRequest.json(.post, "/auth/refresh", body: RefreshBody(refreshToken: refreshToken), requiresAuth: false))
    }

    public func logout() async throws(DataError) {
        try await client.send(APIRequest(method: .post, path: "/auth/logout"))
    }

    public func me() async throws(DataError) -> Me {
        try await client.send(APIRequest(method: .get, path: "/me"))
    }

    public func updateTimeZone(_ identifier: String) async throws(DataError) -> Me {
        try await client.send(try APIRequest.json(.patch, "/me", body: TimeZoneBody(timeZone: identifier)))
    }

    public func deleteMe() async throws(DataError) {
        try await client.send(APIRequest(method: .delete, path: "/me"))
    }
}
