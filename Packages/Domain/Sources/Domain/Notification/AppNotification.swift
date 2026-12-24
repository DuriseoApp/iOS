import Foundation

/// 알림 목록의 알림 하나 (API.md 3.5 `GET /notifications`). `title`·`body`는 서버가 만든 문구 그대로 쓴다 (D-46)
public struct AppNotification: Codable, Equatable, Sendable, Identifiable {
    public let id: String
    /// `EVENT_REMINDER`, `PARTNER_CREATED`, `MEMO_PINNED`, `ANNIVERSARY`, `COUPLE_LINKED`, `COUPLE_UNLINKED`
    public let type: String
    public let title: String
    public let body: String?
    /// `EVENT`, `MEMO`, `ANNIVERSARY`, `SETTINGS` 또는 nil (이동 대상 없음)
    public let targetType: String?
    public let targetId: String?
    public var read: Bool
    public let createdAt: Date

    public init(id: String, type: String, title: String, body: String?, targetType: String?, targetId: String?, read: Bool, createdAt: Date) {
        self.id = id
        self.type = type
        self.title = title
        self.body = body
        self.targetType = targetType
        self.targetId = targetId
        self.read = read
        self.createdAt = createdAt
    }

    public var kind: NotificationKind? { NotificationKind(rawValue: type) }
}

/// 알림 종류 (API.md 3.5 `type`)
public enum NotificationKind: String, Sendable {
    case eventReminder = "EVENT_REMINDER"
    case partnerCreated = "PARTNER_CREATED"
    case memoPinned = "MEMO_PINNED"
    case anniversary = "ANNIVERSARY"
    case coupleLinked = "COUPLE_LINKED"
    case coupleUnlinked = "COUPLE_UNLINKED"
}

/// 목록 줄의 종류: 이름(D-157)과 아이콘이 정해진다. `PARTNER_CREATED`는 대상이 일정이면 상대 일정 추가, 메모면 상대 메모 추가
public enum NotificationRowType: Equatable, Sendable {
    case eventReminder
    case partnerEvent
    case partnerMemo
    case memoPinned
    case anniversary
    case coupleLinked
    case coupleUnlinked
}

/// 알림을 눌렀을 때 갈 곳 (SCREENS SCR-NOTI-01 "동작" 표, D-85, D-138)
public enum NotificationDestination: Equatable, Sendable {
    /// SCR-CAL-02
    case event(id: String)
    /// SCR-MEMO-03
    case memo(id: String)
    /// SCR-ANNIV-01 (자동·직접 기념일 모두)
    case anniversaries
    /// SCR-SET-01 전체 메뉴 (연결·해제·상대 탈퇴)
    case settings
}

/// 기기에 저장된 알림 목록
public struct NotificationPage: Equatable, Sendable {
    public let items: [AppNotification]
    public let hasMore: Bool

    public init(items: [AppNotification], hasMore: Bool) {
        self.items = items
        self.hasMore = hasMore
    }

    public static let empty = NotificationPage(items: [], hasMore: false)
}

/// 알림 목록 (FR-NOTI-05). 화면은 기기 저장소 값만 구독한다. 응답 순서를 그대로 저장한다.
/// 30일 지난 알림은 기기에서 지운다 (D-141). 안 읽음 개수는 서버가 알려준 값을 쓰고, 받지 못했으면(오프라인 등) 기기에 저장된 30일 안의 안 읽은 개수를 쓴다
public protocol NotificationRepository: Sendable {
    func observe() -> AsyncStream<NotificationPage>
    /// 첫 페이지부터 다시 받아 바꿔 넣는다
    func refresh() async throws(DataError)
    /// 저장된 다음 커서로 이어 받는다. 더 없으면 아무것도 하지 않는다
    func loadMore() async throws(DataError)
    func observeUnreadCount() -> AsyncStream<Int>
    /// `GET /notifications/unread-count`. 실패·오프라인이면 기기 개수로 돌아간다
    func refreshUnreadCount() async
    /// 기기 목록을 먼저 읽음으로 바꾸고 `PUT /notifications/{id}/read`를 보낸다. 실패·오프라인은 조용히 (D-127)
    func markRead(id: String) async
}

/// 알림 규칙
public enum NotificationRules {
    /// 보관 기간 (D-39, D-141)
    public static let retentionDays = 30

    /// 이 시각보다 먼저 만든 알림은 목록과 안 읽음 개수에서 뺀다 (`created_at > now − 30일`)
    public static func cutoff(now: Date) -> Date {
        now.addingTimeInterval(-Double(retentionDays) * 86_400)
    }

    public static func rowType(of notification: AppNotification) -> NotificationRowType? {
        switch notification.kind {
        case .eventReminder: .eventReminder
        case .partnerCreated: notification.targetType == "MEMO" ? .partnerMemo : .partnerEvent
        case .memoPinned: .memoPinned
        case .anniversary: .anniversary
        case .coupleLinked: .coupleLinked
        case .coupleUnlinked: .coupleUnlinked
        case nil: nil
        }
    }

    /// 갈 곳. 대상이 없으면 nil (읽음만 한다)
    public static func destination(of notification: AppNotification) -> NotificationDestination? {
        switch notification.targetType {
        case "EVENT": notification.targetId.map { NotificationDestination.event(id: $0) }
        case "MEMO": notification.targetId.map { NotificationDestination.memo(id: $0) }
        case "ANNIVERSARY": .anniversaries
        case "SETTINGS": .settings
        default: nil
        }
    }
}
