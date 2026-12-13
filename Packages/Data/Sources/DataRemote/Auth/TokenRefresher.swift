import Domain
import Foundation

/// 인증이 필요한 클라이언트가 쓰는 것 (API.md 1장)
public struct AuthContext: Sendable {
    public let tokenStorage: any TokenStorage
    public let refresher: TokenRefresher
    public let sessionEnding: any SessionEnding

    public init(tokenStorage: any TokenStorage, refresher: TokenRefresher, sessionEnding: any SessionEnding) {
        self.tokenStorage = tokenStorage
        self.refresher = refresher
        self.sessionEnding = sessionEnding
    }
}

/// access 토큰 갱신을 한 번만 한다 (단위 2 결정 4, ARCHITECTURE 4장). Android의 OkHttp `Authenticator` 자리다.
/// 동시에 만료된 요청들은 진행 중인 같은 갱신을 기다린다. 다른 요청이 이미 갱신했으면 저장된 새 토큰을 바로 돌려준다.
public actor TokenRefresher {
    public typealias RefreshCall = @Sendable (_ refreshToken: String) async throws(DataError) -> AuthTokens

    private let tokenStorage: any TokenStorage
    private let sessionEnding: any SessionEnding
    private let refreshCall: RefreshCall
    private var inFlight: Task<Result<String, DataError>, Never>?

    /// `refresh`는 토큰 없이 부르는 `POST /auth/refresh`다 (인증 클라이언트를 쓰면 안 된다: 401이 다시 갱신을 부름)
    public init(tokenStorage: any TokenStorage, sessionEnding: any SessionEnding, refresh: @escaping RefreshCall) {
        self.tokenStorage = tokenStorage
        self.sessionEnding = sessionEnding
        self.refreshCall = refresh
    }

    /// `used` access 토큰이 만료됐다(401 `TOKEN_EXPIRED`). 다시 보낼 access 토큰을 돌려준다.
    /// 갱신이 `SESSION_REPLACED`·`SESSION_INVALID`로 실패하면 세션을 끝내고 그 오류를, 네트워크 오류면 `.offline`(토큰 유지)을 던진다.
    public func freshAccessToken(replacing used: String) async throws(DataError) -> String {
        if let current = tokenStorage.current()?.accessToken, current != used {
            return current
        }
        if let inFlight {
            return try await inFlight.value.get()
        }
        guard let refreshToken = tokenStorage.current()?.refreshToken else {
            throw DataError.api(ApiError(code: ErrorCode.tokenExpired.rawValue))
        }
        let tokenStorage = self.tokenStorage
        let sessionEnding = self.sessionEnding
        let refreshCall = self.refreshCall
        let task = Task<Result<String, DataError>, Never> {
            do throws(DataError) {
                let tokens = try await refreshCall(refreshToken)
                do {
                    try tokenStorage.save(tokens)
                } catch {
                    return .failure(DataError.api(.internalError()))
                }
                return .success(tokens.accessToken)
            } catch {
                if case .api(let api) = error {
                    switch api.knownCode {
                    case .sessionReplaced: await sessionEnding.endSession(.replaced)
                    case .sessionInvalid: await sessionEnding.endSession(.invalid)
                    default: break
                    }
                }
                return .failure(error)
            }
        }
        inFlight = task
        let result = await task.value
        inFlight = nil
        return try result.get()
    }
}
