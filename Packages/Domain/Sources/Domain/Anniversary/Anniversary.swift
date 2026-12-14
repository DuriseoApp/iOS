import Foundation

/// 기념일 발생일 한 건 (API.md 3.3 `AnniversaryOccurrence`). 캘린더용과 `upcoming`이 같은 모양이다
public struct AnniversaryOccurrence: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case auto = "AUTO"
        case custom = "CUSTOM"
    }

    /// 직접 기념일의 `id`. 자동은 nil
    public let anniversaryId: String?
    public let kind: Kind
    /// 자동은 "100일"·"1주년"(D-105), 직접은 이름
    public let name: String
    /// 이 발생의 날짜 (2월 29일 규칙은 서버가 적용했다)
    public let date: LocalDate
    /// 서버 시간대의 오늘부터 남은 날 (오늘 0). 캘린더용은 지난 날이 음수
    public let daysLeft: Int
    public let repeatsYearly: Bool
    /// 직접 기념일의 작성자. 자동은 nil
    public let authorId: String?

    public init(anniversaryId: String?, kind: Kind, name: String, date: LocalDate, daysLeft: Int, repeatsYearly: Bool, authorId: String?) {
        self.anniversaryId = anniversaryId
        self.kind = kind
        self.name = name
        self.date = date
        self.daysLeft = daysLeft
        self.repeatsYearly = repeatsYearly
        self.authorId = authorId
    }

    public var isAuto: Bool { kind == .auto }
}

/// 지난 1회성 직접 기념일 (API.md 3.3 `GET /anniversaries/past`의 항목)
public struct PastAnniversary: Codable, Equatable, Sendable {
    public let anniversaryId: String
    public let name: String
    public let date: LocalDate
    public let authorId: String

    public init(anniversaryId: String, name: String, date: LocalDate, authorId: String) {
        self.anniversaryId = anniversaryId
        self.name = name
        self.date = date
        self.authorId = authorId
    }
}

/// 기기에 저장된 "다가오는 기념일" 목록 (SCR-ANNIV-01)
public struct UpcomingAnniversaries: Equatable, Sendable {
    public let items: [AnniversaryOccurrence]
    /// 다음 페이지가 있는지 (이번 실행에서 받은 커서가 있음)
    public let hasMore: Bool

    public init(items: [AnniversaryOccurrence], hasMore: Bool) {
        self.items = items
        self.hasMore = hasMore
    }
}

/// 기기에 저장된 "지난 기념일" (SCR-ANNIV-01, D-71). `totalCount`가 0이면 행을 숨긴다
public struct PastAnniversaries: Equatable, Sendable {
    public let items: [PastAnniversary]
    public let totalCount: Int
    public let hasMore: Bool

    public init(items: [PastAnniversary], totalCount: Int, hasMore: Bool) {
        self.items = items
        self.totalCount = totalCount
        self.hasMore = hasMore
    }
}

/// 새 직접 기념일 (`POST /anniversaries`, FR-ANNIV-03 AC1). 이름은 앞뒤 공백을 지운 값이다
public struct NewAnniversary: Equatable, Sendable {
    public let name: String
    public let date: LocalDate
    public let repeatsYearly: Bool

    public init(name: String, date: LocalDate, repeatsYearly: Bool) {
        self.name = name
        self.date = date
        self.repeatsYearly = repeatsYearly
    }
}

/// 직접 기념일에서 바꾼 필드만 (`PATCH /anniversaries/{id}`, D-156). nil은 보내지 않는다
public struct AnniversaryPatch: Equatable, Sendable {
    public var name: String?
    public var date: LocalDate?
    public var repeatsYearly: Bool?

    public init(name: String? = nil, date: LocalDate? = nil, repeatsYearly: Bool? = nil) {
        self.name = name
        self.date = date
        self.repeatsYearly = repeatsYearly
    }

    public var isEmpty: Bool { name == nil && date == nil && repeatsYearly == nil }
}

/// 기념일 (FR-ANNIV). 화면은 기기 저장소 값(`observe…`)만 구독하고 서버 값은 `refresh…`·`loadMore…`가 넣는다.
/// 같은 날 순서(자동 일수 → 자동 주년 → 직접, Q-15)는 서버 응답 순서 그대로 둔다.
/// 쓰기는 온라인에서만 한다(아니면 `DataError.offline`). 성공하면 다가오는·지난 목록과 마지막으로 불러온 달을 다시 받는다.
/// 404 `NOT_FOUND`면 기기의 그 기념일을 지우고, 403 `NOT_AUTHOR`면 다시 불러온 뒤 오류를 던진다 (D-121)
public protocol AnniversaryRepository: Sendable {
    /// 기기에 저장된 그 달 근처의 기념일 (앞뒤 하루 여유, 날짜순·서버 순서)
    func observeMonth(_ month: CalendarMonth) -> AsyncStream<[AnniversaryOccurrence]>
    /// `GET /anniversaries`(그 달 앞뒤 하루 여유, Q-19)로 그 달 범위를 바꾼다
    func refreshMonth(_ month: CalendarMonth) async throws(DataError)
    func observeUpcoming() -> AsyncStream<UpcomingAnniversaries>
    /// 첫 페이지로 목록을 바꾼다
    func refreshUpcoming() async throws(DataError)
    /// 다음 페이지를 이어 붙인다. 없으면 아무것도 하지 않는다
    func loadMoreUpcoming() async throws(DataError)
    func observePast() -> AsyncStream<PastAnniversaries>
    func refreshPast() async throws(DataError)
    func loadMorePast() async throws(DataError)
    /// `POST /anniversaries`
    func create(_ anniversary: NewAnniversary) async throws(DataError)
    /// `PATCH /anniversaries/{id}` (바꾼 필드만)
    func update(id: String, _ patch: AnniversaryPatch) async throws(DataError)
    /// `DELETE /anniversaries/{id}`
    func delete(id: String) async throws(DataError)
}

/// 기념일 화면 규칙 (FR-ANNIV-02 AC6, FR-ANNIV-04 AC1, D-117)
public enum AnniversaryRules {
    /// 기념일 카드의 그날 D+N: 기념일 날짜 − 처음 만난 날 + 1 (처음 만난 날 = D+1, 100일 = D+100). 시간대와 무관하다 (D-117)
    public static func dayNumber(of date: LocalDate, startDate: LocalDate) -> Int {
        date.days(since: startDate) + 1
    }

    /// D-N 배지를 강조하는 범위 (30일 이내, SCREENS SCR-ANNIV-01)
    public static let nearDays = 30

    public static func isNear(_ daysLeft: Int) -> Bool {
        daysLeft <= nearDays
    }

    /// 직접 기념일을 고칠 수 있는지: 작성자만 (FR-ANNIV-03 AC2). 자동은 늘 아니다 (FR-ANNIV-02 AC3)
    public static func canEdit(_ occurrence: AnniversaryOccurrence, myId: String) -> Bool {
        occurrence.kind == .custom && occurrence.anniversaryId != nil && occurrence.authorId == myId
    }
}

/// 직접 기념일 작성·수정 규칙 (FR-ANNIV-03, SCR-ANNIV-02)
public extension AnniversaryRules {
    /// 이름 최대 길이 (코드 포인트, D-122, API.md 3.3 "쓰기 규칙")
    static let nameMax = 30

    /// 앞뒤 공백을 지운 이름 (D-104)
    static func normalizeName(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 공백만 있으면 이름이 없는 것이다 (D-104, D-122)
    static func isNameValid(_ name: String) -> Bool {
        !normalizeName(name).isEmpty
    }

    /// 앞에서부터 30 코드 포인트까지 자른다. 더 입력되지 않게 할 때 쓴다 (D-122)
    static func limitName(_ name: String) -> String {
        EventRules.limit(name, max: nameMax)
    }

    /// 글자 수 표시 "N / 30"의 N (코드 포인트)
    static func nameLength(_ name: String) -> Int {
        name.unicodeScalars.count
    }
}
