import DataLocal
import DataRemote
import Domain
import Foundation

/// `CoupleRepository` 구현 (FR-COUPLE-01~04, API.md 4.4). 쓰기는 `runOnlineWrite` (NFR-OFF-02)
public final class CoupleRepositoryImpl: CoupleRepository {
    private let remote: any CoupleRemote
    private let me: MeRepositoryImpl
    private let generation: CacheGeneration
    private let networkMonitor: any NetworkMonitor

    public init(remote: any CoupleRemote, me: MeRepositoryImpl, generation: CacheGeneration, networkMonitor: any NetworkMonitor) {
        self.remote = remote
        self.me = me
        self.generation = generation
        self.networkMonitor = networkMonitor
    }

    public func currentInviteCode() async throws(DataError) -> InviteCode? {
        try await remote.currentInviteCode()
    }

    public func createInviteCode() async throws(DataError) -> InviteCode {
        try await runOnlineWrite(networkMonitor) { () async throws(DataError) -> InviteCode in
            try await remote.createInviteCode()
        }
    }

    public func join(code: String) async throws(DataError) -> CoupleJoinResult {
        try await runOnlineWrite(networkMonitor) { () async throws(DataError) -> CoupleJoinResult in
            let result = try await remote.join(code: code)
            await me.refreshMe()
            return result
        }
    }

    public func decideImport(_ importRecords: Bool) async throws(DataError) {
        try await runOnlineWrite(networkMonitor) { () async throws(DataError) in
            try await remote.decideImport(importRecords)
            await me.markImportDecided()
        }
    }

    public func updateStartDate(_ date: LocalDate) async throws(DataError) {
        try await runOnlineWrite(networkMonitor) { () async throws(DataError) in
            let requested = generation.current
            let space: Space
            do throws(DataError) {
                space = try await remote.updateStartDate(date)
            } catch {
                // 상대가 먼저 해제했다 (D-103): 앱을 초기화하고 오류는 그대로 돌려준다 (화면은 NOT_COUPLE이면 아무것도 보여 주지 않음)
                if case .api(let api) = error, api.knownCode == .notCouple {
                    await me.resetAfterUnlink()
                }
                throw error
            }
            await me.apply(space, requestedGeneration: requested)
        }
    }
}
