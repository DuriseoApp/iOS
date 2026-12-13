import CoreCommon
import DataLocal
import Domain
import Foundation
import os

/// 세션 정리 한 곳 (단위 2 "저장"). 로그아웃·탈퇴·switch·세션 끊김이 같이 쓴다:
/// 토큰 → 기기 저장소 → 소셜 SDK 순으로 지운다. 최근 로그인 수단은 탈퇴에서만 지운다 (Q-25).
public actor SessionManager: SessionEnding {
    private let tokenStorage: any TokenStorage
    private let database: DuriseoDatabase
    private let social: any SocialSessionClearing
    private let acknowledged: AcknowledgedSpaceStore
    private let generation: CacheGeneration
    private let events = EventBroadcaster<SessionEndReason>()

    public init(tokenStorage: any TokenStorage, database: DuriseoDatabase, social: any SocialSessionClearing, acknowledged: AcknowledgedSpaceStore, generation: CacheGeneration) {
        self.tokenStorage = tokenStorage
        self.database = database
        self.social = social
        self.acknowledged = acknowledged
        self.generation = generation
    }

    /// 서버가 세션을 끝냈다 (401 `SESSION_*`). 여러 요청이 동시에 받아도 정리와 알림은 한 번만 한다
    public func endSession(_ reason: SessionEndReason) async {
        guard tokenStorage.current() != nil else { return }
        await clearLocalData()
        events.send(reason)
    }

    /// 앱이 직접 끝낼 때 (로그아웃·탈퇴 성공, switch 전). 알림은 보내지 않는다 (화면이 이미 앎)
    public func clearLocalData() async {
        tokenStorage.clear()
        await clearUserData()
        await social.clearSocialSessions()
    }

    /// 로그인 정보(토큰·소셜 SDK·최근 로그인 수단)를 뺀 기기 데이터: GRDB 전체와 확인한 공간 ID (연결 해제 초기화, D-103).
    /// 먼저 캐시 세대를 올려 지우기 전에 보낸 요청의 응답이 늦게 저장되지 않게 한다
    public nonisolated func clearUserData() async {
        generation.invalidate()
        do {
            try await database.clearAll()
        } catch {
            DuriseoLog.database.error("기기 데이터 정리 실패: \(error.localizedDescription, privacy: .public)")
        }
        acknowledged.set(nil)
    }

    public nonisolated func sessionEvents() -> AsyncStream<SessionEndReason> {
        events.stream()
    }
}

/// 구독자마다 따로 받는 이벤트 흐름
final class EventBroadcaster<Event: Sendable>: Sendable {
    private let continuations = OSAllocatedUnfairLock(initialState: [UUID: AsyncStream<Event>.Continuation]())

    func stream() -> AsyncStream<Event> {
        AsyncStream { continuation in
            let id = UUID()
            continuations.withLock { $0[id] = continuation }
            continuation.onTermination = { [weak self] _ in
                self?.continuations.withLock { _ = $0.removeValue(forKey: id) }
            }
        }
    }

    func send(_ event: Event) {
        for continuation in continuations.withLock({ Array($0.values) }) {
            continuation.yield(event)
        }
    }
}
