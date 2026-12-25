import DataRemote
import Domain
import Foundation
import os

/// `AppOpsRepository` (FR-APP-01 AC6, D-176~D-178, D-190 ①, API.md 4.9 2단계).
/// - `check`: Remote Config 가져오기와 서버 두 조회를 **동시에** 시작한다. 서버도 Remote Config도 3초까지만 기다린다.
///   서버가 늦거나 실패하면 `server = nil`, Remote Config가 늦거나 실패하면 마지막으로 활성화한 값을 쓴다.
///   Remote Config 가져오기는 3초 뒤에도 계속하고, 늦게 끝나면 `changes`로 알린다.
/// - Firebase가 없는 빌드는 `NoRemoteConfigGateway`가 빈 값을 줘서 서버 값만으로 동작한다
public final class AppOpsRepositoryImpl: AppOpsRepository, @unchecked Sendable {
    private let remote: any AppOpsRemote
    private let gateway: any RemoteConfigGateway
    private let wait: Duration
    /// `check`에서 3초 안에 못 받은 Remote Config 값이 나중에 도착했다는 신호를 받을 곳
    private let lateListeners = OSAllocatedUnfairLock(initialState: [UUID: AsyncStream<Void>.Continuation]())

    public init(remote: any AppOpsRemote, gateway: any RemoteConfigGateway = NoRemoteConfigGateway(), wait: Duration = AppPopupCoordinator.serverWait) {
        self.remote = remote
        self.gateway = gateway
        self.wait = wait
    }

    public func check() async -> AppOpsSnapshot {
        let remote = self.remote
        let gateway = self.gateway
        // Remote Config는 3초가 지나도 멈추지 않게 따로 돌린다 (Firebase 기본 시간 초과 60초를 기다리지 않는다)
        let fetch = Task { await gateway.fetchAndActivate() }
        async let server = withTimeout(wait) { () async -> AppOpsData? in
            async let notices = Self.attempt { () async throws(DataError) in try await remote.notices() }
            async let rules = Self.attempt { () async throws(DataError) in try await remote.rules() }
            guard let notices = await notices, let rules = await rules else { return nil }
            return AppOpsData(notices: notices, rules: rules)
        }
        let fetched = await withTimeout(wait) { await fetch.value }
        if fetched == nil {
            Task { [weak self] in
                if await fetch.value { self?.notifyLate() }
            }
        }
        let serverData = await server ?? nil
        return AppOpsSnapshot(remote: readRemoteConfig(), server: serverData)
    }

    public func changes() -> AsyncStream<AppOpsSnapshot> {
        let (stream, continuation) = AsyncStream<AppOpsSnapshot>.makeStream()
        let id = UUID()
        let (late, lateContinuation) = AsyncStream<Void>.makeStream()
        lateListeners.withLock { $0[id] = lateContinuation }
        let updates = gateway.updates()
        let tasks = [
            Task { [weak self] in
                for await _ in updates {
                    guard let self else { break }
                    continuation.yield(AppOpsSnapshot(remote: readRemoteConfig(), server: nil))
                }
            },
            Task { [weak self] in
                for await _ in late {
                    guard let self else { break }
                    continuation.yield(AppOpsSnapshot(remote: readRemoteConfig(), server: nil))
                }
            },
        ]
        continuation.onTermination = { [weak self] _ in
            tasks.forEach { $0.cancel() }
            self?.lateListeners.withLock { $0.removeValue(forKey: id) }?.finish()
        }
        return stream
    }

    private func notifyLate() {
        lateListeners.withLock { Array($0.values) }.forEach { $0.yield(()) }
    }

    private func readRemoteConfig() -> AppOpsData {
        let values = gateway.currentValues()
        return AppOpsData(notices: AppOpsJSONParser.notices(values.notices), rules: AppOpsJSONParser.rules(values.rules))
    }

    private static func attempt<T: Sendable>(_ work: @Sendable () async throws(DataError) -> T) async -> T? {
        do throws(DataError) {
            return try await work()
        } catch {
            return nil
        }
    }
}
