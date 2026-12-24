import CoreCommon
import DataLocal
import DataRemote
import Domain
import Foundation
import os

/// `MeRepository` 구현 (FR-SET-01, NFR-TIME-01, API.md 4.4의 8단계·4.5의 6단계).
/// 내 정보를 바꾸는 저장은 모두 자물쇠 아래에서 하고, 요청 전에 적어 둔 캐시 세대가 바뀌었으면(그 사이 지워짐) 저장하지 않는다.
/// 사용자 동작이 아닌 읽기 실패는 로그만 남긴다 (단위 2 결정 9)
public final class MeRepositoryImpl: MeRepository {
    private let remote: any AuthRemote
    private let store: MeStore
    private let session: SessionManager
    private let acknowledged: AcknowledgedSpaceStore
    private let generation: CacheGeneration
    private let lock = AsyncLock()
    private let changes = EventBroadcaster<SpaceChange>()

    public init(remote: any AuthRemote, store: MeStore, session: SessionManager, acknowledged: AcknowledgedSpaceStore, generation: CacheGeneration) {
        self.remote = remote
        self.store = store
        self.session = session
        self.acknowledged = acknowledged
        self.generation = generation
    }

    public func observeMe() -> AsyncStream<Me?> {
        store.observe()
    }

    public func currentMe() async -> Me? {
        try? await store.current()
    }

    public func spaceChanges() -> AsyncStream<SpaceChange> {
        changes.stream()
    }

    @discardableResult
    public func refreshMe() async -> Bool {
        let requested = generation.current
        do {
            let me = try await remote.me()
            await lock.run { await self.saveLocked(me, requestedGeneration: requested) }
            return true
        } catch {
            DuriseoLog.network.info("내 정보를 다시 읽지 못했어요: \(String(describing: error), privacy: .public)")
            return false
        }
    }

    public func syncTimeZone(_ identifier: String) async {
        guard let current = try? await store.current(), current.timeZone != identifier else { return }
        let requested = generation.current
        do {
            let updated = try await remote.updateTimeZone(identifier)
            await lock.run { await self.saveLocked(updated, requestedGeneration: requested) }
        } catch {
            DuriseoLog.network.info("시간대를 맞추지 못했어요: \(String(describing: error), privacy: .public)")
        }
    }

    public func linkedSheetNeeded() -> AsyncStream<Bool> {
        let meStream = store.observe()
        let ackStream = acknowledged.observe()
        return AsyncStream { continuation in
            let latest = OSAllocatedUnfairLock<(me: Me??, ack: String??, sent: Bool?)>(initialState: (nil, nil, nil))
            @Sendable func emit(_ change: @Sendable (inout (me: Me??, ack: String??, sent: Bool?)) -> Void) {
                let value = latest.withLock { state -> Bool? in
                    change(&state)
                    guard let me = state.me, let ack = state.ack else { return nil }
                    let needed = Self.isLinkedSheetNeeded(me: me, acknowledged: ack)
                    guard state.sent != needed else { return nil }
                    state.sent = needed
                    return needed
                }
                if let value { continuation.yield(value) }
            }
            let meTask = Task { for await me in meStream { emit { $0.me = .some(me) } } }
            let ackTask = Task { for await ack in ackStream { emit { $0.ack = .some(ack) } } }
            continuation.onTermination = { _ in
                meTask.cancel()
                ackTask.cancel()
            }
        }
    }

    /// 시트 조건 (API.md 4.4의 8·10단계). 확인한 공간 ID가 없는 기기(처음 로그인)는 변화로 보지 않고 `importPending`만 본다
    static func isLinkedSheetNeeded(me: Me?, acknowledged: String?) -> Bool {
        guard let space = me?.space, space.type == .couple else { return false }
        return space.importPending || (acknowledged != nil && acknowledged != space.id)
    }

    public func acknowledgeSpace() async {
        await lock.run {
            if let spaceId = try? await self.store.current()?.space.id {
                self.acknowledged.set(spaceId)
            }
        }
    }

    public func resetAfterUnlink() async {
        // 자물쇠를 기다리기 전에 올려, 이 호출 전에 보낸 GET /me 응답은 늦게 자물쇠를 얻어도 버려진다
        generation.invalidate()
        await lock.run {
            let previous = try? await self.store.current()
            let previousCoupleId = previous?.space.type == .couple ? previous?.space.id : nil
            await self.session.clearUserData()
            var movedToCouple = false
            // 실패(오프라인)해도 지운 채로 끝낸다. 다음 실행 때 새 개인 공간을 받는다
            if let fresh = try? await self.remote.me() {
                await self.saveLocked(fresh, requestedGeneration: self.generation.current)
                if fresh.space.type == .couple {
                    movedToCouple = true
                    // 이미 다른 사람과 연결됨 (D-125): 이전 공간 ID를 남겨 새 연결의 시트가 뜨게 한다 (Android 결정 22)
                    if let previousCoupleId, previousCoupleId != fresh.space.id {
                        self.acknowledged.set(previousCoupleId)
                    }
                }
            }
            if !movedToCouple {
                self.changes.send(.unlinked)
            }
        }
    }

    /// 쓰기 응답이나 쓰기 뒤에 다시 읽은 `Me`를 저장한다 (이름·사진, 단위 8-1). 규칙은 `refreshMe`와 같다
    func saveWritten(_ me: Me, requestedGeneration: Int) async {
        await lock.run { await self.saveLocked(me, requestedGeneration: requestedGeneration) }
    }

    /// 쓰기 응답 `Space`를 내 정보에 합친다 (`PATCH /space`, Android 결정 23)
    func apply(_ space: Space, requestedGeneration: Int) async {
        await lock.run {
            guard requestedGeneration == self.generation.current, let current = try? await self.store.current() else { return }
            try? await self.store.save(current.merging(space))
        }
    }

    /// 가져오기를 정했다 (`POST /couple/import` 204 또는 `NO_IMPORT_PENDING`): 시트가 다시 뜨지 않게 기기 값부터 바꾼다
    func markImportDecided() async {
        await lock.run {
            guard let current = try? await self.store.current() else { return }
            try? await self.store.save(current.withImportDecided())
        }
    }

    /// 받은 내 정보를 저장한다. **해제 감지가 저장보다 먼저**다 (API.md 4.5의 6단계):
    /// - 저장된 공간이 커플이었는데 받은 공간 ID가 다르면 해제다 (새 공간이 개인이든 다른 커플이든).
    /// - 받은 공간이 개인 공간이고 확인한 공간 ID가 있는데 다르면 해제다 (①).
    /// 해제면 로그인 정보를 뺀 기기 데이터를 지운다. 새 공간이 개인이면 `.unlinked`를 내고,
    /// 다른 커플이면 확인한 공간 ID를 이전 공간으로 남겨 시트가 뜨게 한다 (Android 결정 22). 자물쇠 안에서만 부른다
    private func saveLocked(_ fresh: Me, requestedGeneration: Int) async {
        guard requestedGeneration == generation.current else { return }
        let previous = try? await store.current()
        let previousCoupleId = previous?.space.type == .couple ? previous?.space.id : nil
        let acknowledgedId = acknowledged.value
        let isPersonal = fresh.space.type == .personal
        let leftCouple = previousCoupleId != nil && previousCoupleId != fresh.space.id
        let unlinked = leftCouple || (isPersonal && acknowledgedId != nil && acknowledgedId != fresh.space.id)

        if unlinked {
            await session.clearUserData()
        }
        do {
            try await store.save(fresh)
        } catch {
            DuriseoLog.database.error("내 정보를 저장하지 못했어요: \(error.localizedDescription, privacy: .public)")
        }
        if isPersonal {
            // 저장 시점 1: 개인 공간을 받을 때마다 (처음 로그인, 초기화 포함)
            acknowledged.set(fresh.space.id)
        } else if leftCouple, let previousCoupleId {
            acknowledged.set(previousCoupleId)
        }
        if unlinked && isPersonal {
            changes.send(.unlinked)
        }
    }
}
