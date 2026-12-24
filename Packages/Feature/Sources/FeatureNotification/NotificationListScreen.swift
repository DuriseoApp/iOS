import CoreDesignSystem
import Domain
import SwiftUI

/// SCR-NOTI-01 알림 목록 (`Notifications.dc.html`). 탭이 없는 화면이라 스낵바는 위에서 40 (D-126)
struct NotificationListScreen: View {
    let state: NotificationListState
    let send: (NotificationListIntent) -> Void
    var refresh: () async -> Void = {}

    private typealias Board = DuriseoBoard.Notifications

    var body: some View {
        VStack(spacing: 0) {
            DuriseoAppBar(title: String(localized: "notification.title", bundle: .module), style: .backCenteredTitle) {
                send(.tapBack)
            }
            ScrollView {
                if state.isEmpty {
                    empty
                } else {
                    list
                }
            }
            .refreshable { await refresh() }
        }
        .background(DuriseoColor.surface0.ignoresSafeArea())
        .duriseoOverlays(dialog: nil, isLoading: false, snackbar: state.snackbar?.text, onDialogCancel: {}, onDialogConfirm: {})
        .snackbarAutoDismiss(state.snackbar) { send(.snackbarDismissed) }
    }

    private var list: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            Text("notification.guide", bundle: .module)
                .duriseoTextStyle(.footnote)
                .foregroundStyle(DuriseoColor.ink600)
                .padding(Board.guidePadding)
            ForEach(Array(state.page.items.enumerated()), id: \.element.id) { index, notification in
                NotificationRow(notification: notification, timeText: state.timeText(of: notification)) {
                    send(.tap(notification))
                }
                .onAppear {
                    if index == state.page.items.count - 1 { send(.reachedEnd) }
                }
            }
        }
        .padding(.bottom, Board.listBottom)
    }

    /// 빈 화면: 알림 종 원과 "최근 30일 동안 받은 알림이 없어요" (보드 `NotificationsEmpty`)
    private var empty: some View {
        VStack(spacing: Board.emptyGap) {
            DuriseoIcon.bell.image
                .resizable()
                .frame(width: Board.emptyIcon, height: Board.emptyIcon)
                .foregroundStyle(DuriseoColor.ink400)
                .frame(width: Board.emptyCircle, height: Board.emptyCircle)
                .background(Circle().fill(DuriseoColor.surface100))
                .accessibilityHidden(true)
            Text("notification.empty", bundle: .module)
                .duriseoTextStyle(.notificationEmpty)
                .foregroundStyle(DuriseoColor.ink600)
                .multilineTextAlignment(.center)
        }
        .padding(Board.emptyPadding)
        .frame(maxWidth: .infinity)
        .containerRelativeFrame(.vertical)
    }
}

/// 알림 행 (design-system "알림 행"): 아이콘 원 44, "종류 · 시각", 제목(한 줄), 본문(두 줄), 안 읽음 점.
/// 안 읽음은 `brand-50` 배경·제목 700·아이콘 원 `brand-100`+`brand-700`, 읽음은 `surface-0`·500·`surface-100`+`ink-600`
struct NotificationRow: View {
    let notification: AppNotification
    let timeText: String
    let onTap: () -> Void

    private typealias Board = DuriseoBoard.Notifications

    var body: some View {
        let unread = !notification.read
        let row = NotificationRules.rowType(of: notification)
        let kind = row.map(Self.kindName) ?? ""
        Button(action: onTap) {
            HStack(alignment: .top, spacing: Board.rowGap) {
                (row.map(Self.icon) ?? .bell).image
                    .resizable()
                    .frame(width: Board.icon, height: Board.icon)
                    .foregroundStyle(unread ? DuriseoColor.brand700 : DuriseoColor.ink600)
                    .frame(width: Board.iconCircle, height: Board.iconCircle)
                    .background(Circle().fill(unread ? DuriseoColor.brand100 : DuriseoColor.surface100))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Board.textGap) {
                    Text(String(localized: "notification.meta \(kind) \(timeText)", bundle: .module))
                        .duriseoTextStyle(.notificationMeta)
                        .foregroundStyle(DuriseoColor.ink600)
                    Text(notification.title)
                        .duriseoTextStyle(DuriseoTextStyle.actionText.with(weight: unread ? 700 : 500))
                        .foregroundStyle(DuriseoColor.ink900)
                        .lineLimit(1)
                    if let body = notification.body, !body.isEmpty {
                        Text(body)
                            .duriseoTextStyle(.notificationBody)
                            .foregroundStyle(DuriseoColor.ink600)
                            .lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Circle()
                    .fill(unread ? DuriseoColor.brand500 : Color.clear)
                    .frame(width: Board.dot, height: Board.dot)
                    .padding(.top, Board.dotTop)
                    .accessibilityHidden(true)
            }
            .padding(Board.rowPadding)
            .background(unread ? DuriseoColor.brand50 : DuriseoColor.surface0)
            .overlay(alignment: .bottom) { Rectangle().fill(DuriseoColor.line100).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(Self.accessibilityLabel(kind: kind, time: timeText, unread: unread)))
        .accessibilityValue(Text([notification.title, notification.body].compactMap { $0 }.joined(separator: ", ")))
    }

    /// 보드 aria-label: "안 읽음, 종류, 시각" / "종류, 시각"
    static func accessibilityLabel(kind: String, time: String, unread: Bool) -> String {
        let base = "\(kind), \(time)"
        return unread ? String(localized: "notification.unread \(base)", bundle: .module) : base
    }

    /// 종류 이름 (D-157)
    static func kindName(_ row: NotificationRowType) -> String {
        switch row {
        case .eventReminder: String(localized: "notification.type.eventReminder", bundle: .module)
        case .partnerEvent: String(localized: "notification.type.partnerEvent", bundle: .module)
        case .partnerMemo: String(localized: "notification.type.partnerMemo", bundle: .module)
        case .memoPinned: String(localized: "notification.type.memoPinned", bundle: .module)
        case .anniversary: String(localized: "notification.type.anniversary", bundle: .module)
        case .coupleLinked: String(localized: "notification.type.coupleLinked", bundle: .module)
        case .coupleUnlinked: String(localized: "notification.type.coupleUnlinked", bundle: .module)
        }
    }

    /// 종류 아이콘 (보드 TYPE 표: 종·달력·메모·핀·링크·사람)
    static func icon(_ row: NotificationRowType) -> DuriseoIcon {
        switch row {
        case .eventReminder: .bell
        case .partnerEvent, .anniversary: .calendar
        case .partnerMemo: .memo
        case .memoPinned: .pin
        case .coupleLinked: .link
        case .coupleUnlinked: .person
        }
    }
}

// MARK: - Preview

enum NotificationSample {
    static let seoul = TimeZone(identifier: "Asia/Seoul")!
    /// 서울 2026-10-12 15:00
    static let now = Date(timeIntervalSince1970: 1_791_784_800)

    static func item(_ id: String, _ type: String, _ target: String?, _ title: String, _ body: String?, hoursAgo: Double, read: Bool = true) -> AppNotification {
        AppNotification(id: id, type: type, title: title, body: body, targetType: target, targetId: target == "EVENT" || target == "MEMO" ? "t\(id)" : nil, read: read, createdAt: now.addingTimeInterval(-hoursAgo * 3600))
    }

    /// 문구는 PRD 8장 "알림 문구" 표 예시 (보드 `Notifications.dc.html`)
    static let mixed: [AppNotification] = [
        item("1", "PARTNER_CREATED", "EVENT", "[상대 이름]님이 일정을 추가했어요", "10월 17일 (토) · 1박 2일 여행", hoursAgo: 0.1, read: false),
        item("2", "EVENT_REMINDER", "EVENT", "치과 예약", "1시간 뒤 · 오후 2:00", hoursAgo: 2, read: false),
        item("3", "MEMO_PINNED", "MEMO", "[상대 이름]님이 메모를 고정했어요", "여행 숙소 후보 정리했어", hoursAgo: 5.75, read: false),
        item("4", "PARTNER_CREATED", "MEMO", "[상대 이름]님이 메모를 남겼어요", "여행 숙소 후보 정리했어", hoursAgo: 5.8),
        item("5", "ANNIVERSARY", "ANNIVERSARY", "오늘은 200일이에요", "함께한 지 D+200", hoursAgo: 6 * 24),
        item("6", "EVENT_REMINDER", "EVENT", "주말 브런치", "1시간 뒤 · 오전 11:00", hoursAgo: 9 * 24),
        item("7", "COUPLE_LINKED", "SETTINGS", "[상대 이름]님과 연결됐어요", "이제 캘린더와 메모를 함께 써요", hoursAgo: 22 * 24),
    ]

    static let withdrawn: [AppNotification] = [
        item("21", "COUPLE_UNLINKED", "SETTINGS", "[상대 이름]님이 탈퇴해 연결이 해제됐어요", "함께 쓴 기록은 더 이상 볼 수 없어요", hoursAgo: 0.1, read: false),
        item("22", "COUPLE_LINKED", "SETTINGS", "[상대 이름]님과 연결됐어요", "이제 캘린더와 메모를 함께 써요", hoursAgo: 22 * 24),
    ]

    static func state(_ items: [AppNotification]) -> NotificationListState {
        var state = NotificationListState(now: now, timeZone: seoul)
        state.page = NotificationPage(items: items, hasMore: false)
        state.loaded = true
        return state
    }
}

#Preview("알림 목록") { NotificationListScreen(state: NotificationSample.state(NotificationSample.mixed)) { _ in }.onAppear { DuriseoFonts.register() } }
#Preview("알림 모두 읽음") {
    NotificationListScreen(state: NotificationSample.state(NotificationSample.mixed.map { var n = $0; n.read = true; return n })) { _ in }.onAppear { DuriseoFonts.register() }
}
#Preview("알림 없음") { NotificationListScreen(state: NotificationSample.state([])) { _ in }.onAppear { DuriseoFonts.register() } }
#Preview("알림 상대 탈퇴") { NotificationListScreen(state: NotificationSample.state(NotificationSample.withdrawn)) { _ in }.onAppear { DuriseoFonts.register() } }
