import Foundation
import Testing
@testable import Domain

private func notification(_ type: String, target: String? = nil, id: String? = nil) -> AppNotification {
    AppNotification(id: "n", type: type, title: "제목", body: nil, targetType: target, targetId: id, read: false, createdAt: .distantPast)
}

@Suite("알림 규칙 (FR-NOTI-05, D-157)")
struct NotificationRulesTests {
    @Test("D-157 종류: PARTNER_CREATED는 대상으로 일정·메모를 가린다")
    func kind() {
        #expect(NotificationRules.rowType(of: notification("PARTNER_CREATED", target: "EVENT", id: "e")) == .partnerEvent)
        #expect(NotificationRules.rowType(of: notification("PARTNER_CREATED", target: "MEMO", id: "m")) == .partnerMemo)
        #expect(NotificationRules.rowType(of: notification("COUPLE_UNLINKED", target: "SETTINGS")) == .coupleUnlinked)
        #expect(NotificationRules.rowType(of: notification("NEW_KIND")) == nil)
    }

    @Test("SCR-NOTI-01 갈 곳: 일정·메모·기념일·설정")
    func destinations() {
        #expect(NotificationRules.destination(of: notification("EVENT_REMINDER", target: "EVENT", id: "e1")) == .event(id: "e1"))
        #expect(NotificationRules.destination(of: notification("MEMO_PINNED", target: "MEMO", id: "m1")) == .memo(id: "m1"))
        #expect(NotificationRules.destination(of: notification("ANNIVERSARY", target: "ANNIVERSARY")) == .anniversaries)
        #expect(NotificationRules.destination(of: notification("COUPLE_LINKED", target: "SETTINGS")) == .settings)
        #expect(NotificationRules.destination(of: notification("EVENT_REMINDER")) == nil)
    }

    @Test("D-141 30일 경계")
    func cutoff() {
        let now = Date(timeIntervalSince1970: 3_000_000)
        #expect(NotificationRules.cutoff(now: now) == Date(timeIntervalSince1970: 3_000_000 - 30 * 86_400))
    }

    @Test("API 알림 디코딩 (없는 필드는 nil)")
    func decode() throws {
        let json = #"{"id":"n1","type":"ANNIVERSARY","title":"오늘은 200일이에요","body":"함께한 지 D+200","targetType":"ANNIVERSARY","targetId":null,"read":false,"createdAt":"2026-10-12T00:00:00Z"}"#
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let n = try decoder.decode(AppNotification.self, from: Data(json.utf8))
        #expect(n.kind == .anniversary && n.targetId == nil && !n.read)
    }
}
