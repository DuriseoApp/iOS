import Foundation

/// 일정 알림 선택지 (API.md 3.3 "일정 알림 `option`"). "없음"은 값이 아니라 알림이 없는 것(`reminder == nil`)이다 (FR-CAL-05 AC1·AC3)
public enum ReminderOption: String, Codable, Sendable, CaseIterable {
    case atTime = "AT_TIME"
    case min10 = "MIN_10"
    case hour1 = "HOUR_1"
    case day1 = "DAY_1"
    case allDay9AM = "ALLDAY_9AM"
    case allDayPrev9AM = "ALLDAY_PREV_9AM"

    /// 화면에 보이는 순서 (시간 일정 4개, 종일 일정 2개)
    public static func options(isAllDay: Bool) -> [ReminderOption] {
        isAllDay ? [.allDay9AM, .allDayPrev9AM] : [.atTime, .min10, .hour1, .day1]
    }
}

/// 요청자 자신의 일정 알림 (API.md `EventReminder`). `fireAt`은 이미 지난 시각일 수 있다 (D-90)
public struct EventReminder: Codable, Equatable, Sendable {
    /// 모르는 값이면 nil (알림 없음처럼 그린다)
    public let option: ReminderOption?
    public let fireAt: Date

    public init(option: ReminderOption?, fireAt: Date) {
        self.option = option
        self.fireAt = fireAt
    }

    private enum CodingKeys: String, CodingKey { case option, fireAt }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        option = ReminderOption(rawValue: try container.decode(String.self, forKey: .option))
        fireAt = try container.decode(Date.self, forKey: .fireAt)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(option?.rawValue, forKey: .option)
        try container.encode(fireAt, forKey: .fireAt)
    }
}

/// 일정 일시. 종일이면 날짜만, 아니면 UTC 시각 (NFR-TIME-01). 종료는 시작과 같아도 된다 (FR-CAL-02 AC3)
public enum EventTiming: Equatable, Sendable {
    case allDay(start: LocalDate, end: LocalDate)
    case timed(start: Date, end: Date)

    public var isAllDay: Bool {
        if case .allDay = self { return true }
        return false
    }
}

/// 일정 (API.md 3.3 `Event`). 닉네임은 응답에 없어서 `authorId`로 `Me`에서 찾는다 (FR-CAL-03 AC3)
public struct Event: Equatable, Sendable, Identifiable {
    public let id: String
    public let title: String
    public let note: String?
    public let timing: EventTiming
    public let isTogether: Bool
    public let authorId: String
    public let updatedBy: String?
    public let reminder: EventReminder?
    public let createdAt: Date
    public let updatedAt: Date

    public init(id: String, title: String, note: String?, timing: EventTiming, isTogether: Bool, authorId: String, updatedBy: String?, reminder: EventReminder?, createdAt: Date, updatedAt: Date) {
        self.id = id
        self.title = title
        self.note = note
        self.timing = timing
        self.isTogether = isTogether
        self.authorId = authorId
        self.updatedBy = updatedBy
        self.reminder = reminder
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var isAllDay: Bool { timing.isAllDay }
}

/// API 모양 그대로 읽고 쓴다: `isAllDay`면 `start`·`end`가 `YYYY-MM-DD`, 아니면 일시(디코더의 날짜 규칙). 기기 저장소도 같은 모양을 쓴다
extension Event: Codable {
    private enum CodingKeys: String, CodingKey {
        case id, title, note, isAllDay, start, end, isTogether, authorId, updatedBy, reminder, createdAt, updatedAt
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        note = try container.decodeIfPresent(String.self, forKey: .note)
        if try container.decode(Bool.self, forKey: .isAllDay) {
            timing = .allDay(start: try container.decode(LocalDate.self, forKey: .start), end: try container.decode(LocalDate.self, forKey: .end))
        } else {
            timing = .timed(start: try container.decode(Date.self, forKey: .start), end: try container.decode(Date.self, forKey: .end))
        }
        isTogether = try container.decode(Bool.self, forKey: .isTogether)
        authorId = try container.decode(String.self, forKey: .authorId)
        updatedBy = try container.decodeIfPresent(String.self, forKey: .updatedBy)
        reminder = try container.decodeIfPresent(EventReminder.self, forKey: .reminder)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(note, forKey: .note)
        switch timing {
        case .allDay(let start, let end):
            try container.encode(true, forKey: .isAllDay)
            try container.encode(start, forKey: .start)
            try container.encode(end, forKey: .end)
        case .timed(let start, let end):
            try container.encode(false, forKey: .isAllDay)
            try container.encode(start, forKey: .start)
            try container.encode(end, forKey: .end)
        }
        try container.encode(isTogether, forKey: .isTogether)
        try container.encode(authorId, forKey: .authorId)
        try container.encode(updatedBy, forKey: .updatedBy)
        try container.encode(reminder, forKey: .reminder)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(updatedAt, forKey: .updatedAt)
    }
}

/// 일정 대상을 보는 사람 기준으로 (라벨 나·상대·함께, FR-CAL-04 AC6)
public enum EventTarget: Equatable, Hashable, Sendable {
    case me
    case partner
    case together
}

/// 일정 (FR-CAL). 화면은 `observeMonth`만 구독하고 서버 값은 `refreshMonth`가 기기 저장소에 넣는다 (docs/ARCHITECTURE.md 2장)
public protocol EventRepository: Sendable {
    /// 기기에 저장된 일정 중 그 달에 걸칠 수 있는 것 (앞뒤 하루 여유. 날짜별 나눔은 `EventRules`가 기기 시간대로 한다)
    func observeMonth(_ month: CalendarMonth) -> AsyncStream<[Event]>
    /// 그 달의 `GET /events`(앞뒤 하루 여유, Q-19)를 받아 그 달에 걸친 저장된 일정을 바꾼다 (NFR-SYNC-02)
    func refreshMonth(_ month: CalendarMonth) async throws(DataError)
}
