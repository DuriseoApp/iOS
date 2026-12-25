import DataRemote
import Domain
import Foundation

/// `AppOpsRepository` (API.md 4.9 2단계). 단위 9-1은 서버 값만 읽고 Remote Config 자리는 비어 있다 (9-2에서 채움).
/// 서버 두 목록을 동시에 부르고 합쳐 3초까지만 기다린다. 하나라도 실패하거나 늦으면 서버 값 없음(nil)이다
public final class AppOpsRepositoryImpl: AppOpsRepository {
    private let remote: any AppOpsRemote
    private let wait: Duration

    public init(remote: any AppOpsRemote, wait: Duration = AppPopupCoordinator.serverWait) {
        self.remote = remote
        self.wait = wait
    }

    public func check() async -> AppOpsSnapshot {
        let remote = self.remote
        let server = await withTimeout(wait) { () async -> AppOpsData? in
            async let notices = Self.attempt { () async throws(DataError) in try await remote.notices() }
            async let rules = Self.attempt { () async throws(DataError) in try await remote.rules() }
            guard let notices = await notices, let rules = await rules else { return nil }
            return AppOpsData(notices: notices, rules: rules)
        } ?? nil
        return AppOpsSnapshot(remote: .empty, server: server)
    }

    private static func attempt<T: Sendable>(_ work: @Sendable () async throws(DataError) -> T) async -> T? {
        do throws(DataError) {
            return try await work()
        } catch {
            return nil
        }
    }
}
