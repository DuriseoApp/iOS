import CoreCommon
import DataLocal
import DataRemote
import Domain
import Foundation

/// `EventRepository` 구현 (FR-CAL-01 AC7, FR-CAL-02·03·05, NFR-SYNC-02). 읽기는 기기 저장소, 다시 불러오기는 그 달 범위를 통째로 바꾸고,
/// 쓰기는 온라인에서만 하고 성공 응답을 기기 저장소에 넣는다 (docs/ARCHITECTURE.md 2장)
public final class EventRepositoryImpl: EventRepository {
    private let remote: any EventRemote
    private let store: EventStore
    private let generation: CacheGeneration
    private let networkMonitor: any NetworkMonitor

    public init(remote: any EventRemote, store: EventStore, generation: CacheGeneration, networkMonitor: any NetworkMonitor) {
        self.remote = remote
        self.store = store
        self.generation = generation
        self.networkMonitor = networkMonitor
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

    public func observeEvent(id: String) -> AsyncStream<Event?> {
        store.observe(id: id)
    }

    public func refreshEvent(id: String) async throws(DataError) {
        let requested = generation.current
        do throws(DataError) {
            let event = try await remote.event(id: id)
            await save(event, requested: requested)
        } catch {
            await handle(error, id: id, requested: requested, refetchOnNotAuthor: false)
            throw error
        }
    }

    public func create(_ event: NewEvent) async throws(DataError) -> Event {
        let requested = generation.current
        let remote = self.remote
        let created = try await runOnlineWrite(networkMonitor) { () async throws(DataError) -> Event in
            try await remote.create(event)
        }
        await save(created, requested: requested)
        return created
    }

    public func update(id: String, _ patch: EventPatch) async throws(DataError) -> Event {
        let requested = generation.current
        let remote = self.remote
        do throws(DataError) {
            let updated = try await runOnlineWrite(networkMonitor) { () async throws(DataError) -> Event in
                try await remote.update(id: id, patch)
            }
            await save(updated, requested: requested)
            return updated
        } catch {
            await handle(error, id: id, requested: requested, refetchOnNotAuthor: true)
            throw error
        }
    }

    public func delete(id: String) async throws(DataError) {
        let requested = generation.current
        let remote = self.remote
        do throws(DataError) {
            try await runOnlineWrite(networkMonitor) { () async throws(DataError) in
                try await remote.delete(id: id)
            }
            await remove(id, requested: requested)
        } catch {
            await handle(error, id: id, requested: requested, refetchOnNotAuthor: true)
            throw error
        }
    }

    public func setReminder(id: String, _ option: ReminderOption?) async throws(DataError) {
        let requested = generation.current
        let remote = self.remote
        do throws(DataError) {
            if let option {
                let updated = try await runOnlineWrite(networkMonitor) { () async throws(DataError) -> Event in
                    try await remote.putReminder(id: id, option: option)
                }
                await save(updated, requested: requested)
            } else {
                try await runOnlineWrite(networkMonitor) { () async throws(DataError) in
                    try await remote.deleteReminder(id: id)
                }
                // 204라 본문이 없다: 저장된 일정의 내 알림만 지운다
                if let stored = try? await store.current(id: id), stored.reminder != nil {
                    await save(stored.removingReminder(), requested: requested)
                }
            }
        } catch {
            await handle(error, id: id, requested: requested, refetchOnNotAuthor: false)
            throw error
        }
    }

    /// 404면 기기의 그 일정을 지우고, 403 `NOT_AUTHOR`면 다시 읽는다 (D-111, D-121). 다시 읽기의 실패는 조용히
    private func handle(_ error: DataError, id: String, requested: Int, refetchOnNotAuthor: Bool) async {
        guard case .api(let api) = error else { return }
        if api.knownCode == .notFound {
            await remove(id, requested: requested)
        } else if refetchOnNotAuthor, api.knownCode == .notAuthor {
            if let event = try? await remote.event(id: id) {
                await save(event, requested: requested)
            }
        }
    }

    private func save(_ event: Event, requested: Int) async {
        guard generation.current == requested else { return }
        do {
            try await store.upsert(event)
        } catch {
            DuriseoLog.database.error("일정 저장 실패: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func remove(_ id: String, requested: Int) async {
        guard generation.current == requested else { return }
        do {
            try await store.delete(id: id)
        } catch {
            DuriseoLog.database.error("일정 삭제 실패: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// 서버는 서버에 저장된 시간대로 날짜를 나누므로 앞뒤 하루 여유를 두고 요청한다 (Q-19 기본값 ②, API.md 3.3 "조회 규칙")
    static func requestRange(of month: CalendarMonth) -> ClosedRange<LocalDate> {
        month.firstDay.adding(days: -1)...month.lastDay.adding(days: 1)
    }
}

private extension Event {
    func removingReminder() -> Event {
        Event(id: id, title: title, note: note, timing: timing, isTogether: isTogether, authorId: authorId, updatedBy: updatedBy, reminder: nil, createdAt: createdAt, updatedAt: updatedAt)
    }
}
