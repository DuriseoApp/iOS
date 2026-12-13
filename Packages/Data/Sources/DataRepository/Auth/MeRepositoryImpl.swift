import CoreCommon
import DataLocal
import DataRemote
import Domain
import Foundation

/// `MeRepository` 구현 (FR-SET-01, NFR-TIME-01). 사용자 동작이 아니라 실패는 로그만 남긴다 (단위 2 결정 9)
public final class MeRepositoryImpl: MeRepository {
    private let remote: any AuthRemote
    private let store: MeStore

    public init(remote: any AuthRemote, store: MeStore) {
        self.remote = remote
        self.store = store
    }

    public func observeMe() -> AsyncStream<Me?> {
        store.observe()
    }

    @discardableResult
    public func refreshMe() async -> Bool {
        do {
            let me = try await remote.me()
            try await store.save(me)
            return true
        } catch {
            DuriseoLog.network.info("내 정보를 다시 읽지 못했어요: \(String(describing: error), privacy: .public)")
            return false
        }
    }

    public func syncTimeZone(_ identifier: String) async {
        guard let current = try? await store.current(), current.timeZone != identifier else { return }
        do {
            let updated = try await remote.updateTimeZone(identifier)
            try await store.save(updated)
        } catch {
            DuriseoLog.network.info("시간대를 맞추지 못했어요: \(String(describing: error), privacy: .public)")
        }
    }
}
