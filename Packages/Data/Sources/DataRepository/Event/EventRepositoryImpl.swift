import CoreCommon
import DataLocal
import DataRemote
import Domain
import Foundation

/// `EventRepository` 구현 (FR-CAL-01 AC7, NFR-SYNC-02). 읽기는 기기 저장소, 다시 불러오기는 그 달 범위를 통째로 바꾼다
public final class EventRepositoryImpl: EventRepository {
    private let remote: any EventRemote
    private let store: EventStore
    private let generation: CacheGeneration

    public init(remote: any EventRemote, store: EventStore, generation: CacheGeneration) {
        self.remote = remote
        self.store = store
        self.generation = generation
    }

    public func observeMonth(_ month: CalendarMonth) -> AsyncStream<[Event]> {
        let range = Self.requestRange(of: month)
        return store.observe(from: range.lowerBound, to: range.upperBound)
    }

    public func refreshMonth(_ month: CalendarMonth) async throws(DataError) {
        let requested = generation.current
        let range = Self.requestRange(of: month)
        let events = try await remote.events(from: range.lowerBound, to: range.upperBound)
        // 그 사이 로그아웃·해제로 기기 데이터를 지웠으면 옛 응답을 넣지 않는다
        guard generation.current == requested else { return }
        do {
            try await store.replace(range: month.firstDay...month.lastDay, with: events)
        } catch {
            DuriseoLog.database.error("일정 저장 실패: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// 서버는 서버에 저장된 시간대로 날짜를 나누므로 앞뒤 하루 여유를 두고 요청한다 (Q-19 기본값 ②, API.md 3.3 "조회 규칙")
    static func requestRange(of month: CalendarMonth) -> ClosedRange<LocalDate> {
        month.firstDay.adding(days: -1)...month.lastDay.adding(days: 1)
    }
}
