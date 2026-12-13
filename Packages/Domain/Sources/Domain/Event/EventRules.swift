import Foundation

/// 일정·캘린더 규칙 (FR-CAL-01 AC2·AC8, FR-CAL-02 AC5, FR-CAL-04 AC1). 화면과 리포지토리가 같은 규칙을 쓰게 순수 함수로 둔다
public enum EventRules {
    /// 대상: `isTogether`면 함께, 아니면 작성자가 대상 (D-34). 보는 사람 기준
    public static func target(of event: Event, myId: String) -> EventTarget {
        if event.isTogether { return .together }
        return event.authorId == myId ? .me : .partner
    }

    /// 일정이 걸친 첫 날 (시간 일정은 `timeZone`의 날짜)
    public static func firstDay(of event: Event, in timeZone: TimeZone) -> LocalDate {
        switch event.timing {
        case .allDay(let start, _): start
        case .timed(let start, _): LocalDate.on(start, in: timeZone)
        }
    }

    /// 일정이 걸친 마지막 날. 시간 일정이 0시 정각에 끝나도 그 날로 센다 (서버 조회 규칙 `end_at >= 그 날 시작`과 같다)
    public static func lastDay(of event: Event, in timeZone: TimeZone) -> LocalDate {
        switch event.timing {
        case .allDay(_, let end): end
        case .timed(_, let end): LocalDate.on(end, in: timeZone)
        }
    }

    /// 시간 일정의 시작 시각(시·분, `timeZone`). 여러 날 일정도 걸친 모든 날에 이 값을 보여 준다 (D-113). 종일이면 nil
    public static func startTime(of event: Event, in timeZone: TimeZone) -> (hour: Int, minute: Int)? {
        guard case .timed(let start, _) = event.timing else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.hour, .minute], from: start)
        return (parts.hour ?? 0, parts.minute ?? 0)
    }

    /// 날짜 목록 순서 (D-119): 종일(시작 날짜 → id) → 시간 일정(보이는 "HH:mm" → 시작 시각 → id)
    public static func sortedForDay(_ events: [Event], in timeZone: TimeZone) -> [Event] {
        events.sorted { lhs, rhs in
            switch (lhs.timing, rhs.timing) {
            case (.allDay(let a, _), .allDay(let b, _)):
                return a == b ? lhs.id < rhs.id : a < b
            case (.allDay, .timed):
                return true
            case (.timed, .allDay):
                return false
            case (.timed(let a, _), .timed(let b, _)):
                let ta = startTime(of: lhs, in: timeZone).map { $0.hour * 60 + $0.minute } ?? 0
                let tb = startTime(of: rhs, in: timeZone).map { $0.hour * 60 + $0.minute } ?? 0
                if ta != tb { return ta < tb }
                if a != b { return a < b }
                return lhs.id < rhs.id
            }
        }
    }

    /// `days` 안의 날짜마다 그 날 일정 (여러 날 일정은 걸친 모든 날, FR-CAL-02 AC5). 정렬은 `sortedForDay`. 일정 없는 날은 키가 없다
    public static func eventsByDay(_ events: [Event], in days: ClosedRange<LocalDate>, timeZone: TimeZone) -> [LocalDate: [Event]] {
        var result: [LocalDate: [Event]] = [:]
        for event in events {
            let first = max(firstDay(of: event, in: timeZone), days.lowerBound)
            let last = min(lastDay(of: event, in: timeZone), days.upperBound)
            guard first <= last else { continue }
            for offset in 0...last.days(since: first) {
                result[first.adding(days: offset), default: []].append(event)
            }
        }
        return result.mapValues { sortedForDay($0, in: timeZone) }
    }

    /// 날짜 칸의 사람 색 점 (D-118): 정렬된 순서(종일 → 시간)로 서로 다른 사람 색만, 앞에서 `limit`개.
    /// `colorKey`는 대상의 색을 비교할 값(팔레트 키 등)이다. 같은 색은 한 번만
    public static func dotTargets<Key: Hashable>(_ sortedEvents: [Event], myId: String, limit: Int, colorKey: (EventTarget) -> Key) -> [EventTarget] {
        var seen = Set<Key>()
        var result: [EventTarget] = []
        for event in sortedEvents where result.count < limit {
            let target = target(of: event, myId: myId)
            if seen.insert(colorKey(target)).inserted {
                result.append(target)
            }
        }
        return result
    }
}
