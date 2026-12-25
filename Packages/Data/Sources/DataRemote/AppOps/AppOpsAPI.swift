import Domain
import Foundation

/// 로그인 없이 부르는 공개 조회 (API.md 3.7 `GET /app-notices`, `GET /app-update-rules`). 공통 요청 헤더만 붙인다
public protocol AppOpsRemote: Sendable {
    func notices() async throws(DataError) -> [AppNotice]
    func rules() async throws(DataError) -> [AppUpdateRule]
}

public struct AppOpsAPI: AppOpsRemote {
    private let client: APIClient

    public init(client: APIClient) {
        self.client = client
    }

    public func notices() async throws(DataError) -> [AppNotice] {
        AppOpsJSONParser.notices(try await client.data(APIRequest(method: .get, path: "/app-notices", requiresAuth: false)))
    }

    public func rules() async throws(DataError) -> [AppUpdateRule] {
        AppOpsJSONParser.rules(try await client.data(APIRequest(method: .get, path: "/app-update-rules", requiresAuth: false)))
    }
}
