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
        try await patchSpace { () async throws(DataError) -> Space in
            try await remote.updateStartDate(date)
        }
    }

    public func updateColors(_ change: ColorChange) async throws(DataError) {
        guard !change.isEmpty else { return }
        let current = await me.currentMe()
        var members: [MemberColor] = []
        if let color = change.me, let id = current?.id {
            members.append(MemberColor(userId: id, color: color))
        }
        if let color = change.partner, let id = current?.space.partner?.id {
            members.append(MemberColor(userId: id, color: color))
        }
        try await patchSpace { () async throws(DataError) -> Space in
            try await remote.updateColors(members: members, together: change.together)
        }
    }

    public func unlink() async throws(DataError) {
        try await runOnlineWrite(networkMonitor) { () async throws(DataError) in
            do throws(DataError) {
                try await remote.unlink()
            } catch {
                // 이미 해제됨: 성공으로 본다 (API 4.5의 1단계)
                guard case .api(let api) = error, api.knownCode == .notCouple else { throw error }
            }
            await me.resetAfterUnlink()
        }
    }

    /// 공간 쓰기 공통: 응답 `Space`를 합친다. `NOT_COUPLE`이면 상대가 먼저 해제한 것이라 초기화하고 오류를 그대로 돌려준다 (D-103)
    private func patchSpace(_ call: () async throws(DataError) -> Space) async throws(DataError) {
        try await runOnlineWrite(networkMonitor) { () async throws(DataError) in
            let requested = generation.current
            let space: Space
            do throws(DataError) {
                space = try await call()
            } catch {
                if case .api(let api) = error, api.knownCode == .notCouple {
                    await me.resetAfterUnlink()
                }
                throw error
            }
            await me.apply(space, requestedGeneration: requested)
        }
    }
}
