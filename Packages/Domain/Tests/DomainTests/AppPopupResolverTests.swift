import Foundation
import Testing
@testable import Domain

let opsNow = Date(timeIntervalSince1970: 1_800_000_000)
let opsEnv = AppEnvironment(build: 10, osVersion: 17)

func notice(_ id: String, closable: Bool = true, platform: AppPlatform? = nil, starts: Date? = nil, ends: Date? = nil) -> AppNotice {
    AppNotice(id: id, closable: closable, title: "제목 \(id)", body: nil, image: .none, imageAlt: nil, link: nil, platform: platform, startsAt: starts, endsAt: ends)
}

func rule(_ id: String, mode: UpdateMode = .recommend, platform: AppPlatform = .ios, build: BuildCondition = .lte(10), os: OsCondition? = nil) -> AppUpdateRule {
    AppUpdateRule(id: id, mode: mode, platform: platform, build: build, os: os, title: "업데이트 \(id)", body: nil, image: .preset(.update), imageAlt: nil)
}

@Suite("공지·업데이트 팝업 판단 (FR-APP-01·02, D-176~D-180)")
struct AppPopupResolverTests {
    @Test("FR-APP-01 AC1 공지는 기간과 플랫폼으로 거른다")
    func noticeActive() {
        #expect(notice("a").isActive(now: opsNow, platform: .ios))
        #expect(!notice("a", platform: .android).isActive(now: opsNow, platform: .ios))
        #expect(!notice("a", starts: opsNow.addingTimeInterval(1)).isActive(now: opsNow, platform: .ios))
        #expect(notice("a", starts: opsNow).isActive(now: opsNow, platform: .ios))
        #expect(!notice("a", ends: opsNow).isActive(now: opsNow, platform: .ios))
    }

    @Test("FR-APP-02 AC1 빌드 조건 다섯 가지와 OS 조건, 플랫폼")
    func ruleMatches() {
        #expect(BuildCondition.eq(10).matches(10))
        #expect(BuildCondition.lte(10).matches(9) && !BuildCondition.lte(10).matches(11))
        #expect(BuildCondition.gte(10).matches(10) && !BuildCondition.gte(10).matches(9))
        #expect(BuildCondition.range(min: 5, max: 10).matches(5) && BuildCondition.range(min: 5, max: 10).matches(10) && !BuildCondition.range(min: 5, max: 10).matches(11))
        #expect(BuildCondition.among([3, 10]).matches(10) && !BuildCondition.among([3]).matches(10))
        #expect(rule("a", os: OsCondition(min: 17, max: 17)).matches(opsEnv))
        #expect(!rule("a", os: OsCondition(min: 18, max: nil)).matches(opsEnv))
        #expect(!rule("a", platform: .android).matches(opsEnv))
    }

    @Test("D-178 순서: 강제 → 앱을 막는 공지 → 권장 → 알리는 공지, 같은 종류는 목록 순서")
    func order() {
        let server = AppOpsData(notices: [notice("info1"), notice("block", closable: false), notice("info2")], rules: [rule("rec"), rule("force", mode: .force)])
        let popups = AppPopupResolver.resolveAll(remote: .empty, server: server, env: opsEnv, now: opsNow)
        #expect(popups.map(\.id) == ["force", "block", "rec", "info1", "info2"])
    }

    @Test("FR-APP-01 AC5 두 곳에 같은 id면 하나로 보고 Remote Config 값을 쓴다")
    func merge() {
        let remote = AppOpsData(notices: [AppNotice(id: "a", closable: true, title: "RC", body: nil, image: .none, imageAlt: nil, link: nil, platform: nil, startsAt: nil, endsAt: nil)], rules: [])
        let server = AppOpsData(notices: [notice("a"), notice("b")], rules: [])
        let popups = AppPopupResolver.resolveAll(remote: remote, server: server, env: opsEnv, now: opsNow)
        #expect(popups.map(\.id) == ["a", "b"])
        #expect(popups.first?.title == "RC")
    }

    @Test("D-179 오늘 하루 안 보기는 알리는 공지·권장만 숨긴다. 강제·앱을 막는 공지는 숨기지 않는다")
    func hidden() {
        let server = AppOpsData(notices: [notice("info"), notice("block", closable: false)], rules: [rule("rec"), rule("force", mode: .force)])
        let hidden = HiddenTodayIds(notices: ["info", "block"], rules: ["rec", "force"])
        let popups = AppPopupResolver.resolveAll(remote: .empty, server: server, env: opsEnv, now: opsNow, hidden: hidden)
        #expect(popups.map(\.id) == ["force", "block"])
    }

    @Test("FR-APP-02 AC6 426 강제가 맨 앞이고 목록의 같은 규칙과 하나로 본다")
    func forced() {
        let server = AppOpsData(notices: [], rules: [rule("force", mode: .force)])
        let signal = ForceUpdateSignal.fromDetails(ruleId: "force", title: "426", body: nil, image: nil, imageAlt: nil)
        let popups = AppPopupResolver.resolveAll(remote: .empty, server: server, env: opsEnv, now: opsNow, forced: signal)
        #expect(popups.map(\.title) == ["426"])
        #expect(popups.first?.image == .preset(.update))
    }

    @Test("D-180 D-183 426 details가 비거나 틀리면 기본 문구(제목·본문 없음)와 update 이미지")
    func signalDefaults() {
        let empty = ForceUpdateSignal.fromDetails(ruleId: nil, title: nil, body: nil, image: nil, imageAlt: nil)
        #expect(empty.title == nil && empty.body == nil && empty.image == .preset(.update))
        let bodyOnly = ForceUpdateSignal.fromDetails(ruleId: "r", title: nil, body: "본문", image: "https://x.com/a.png", imageAlt: "대체")
        #expect(bodyOnly.body == nil && bodyOnly.image == .preset(.update))
        let imageOnly = ForceUpdateSignal.fromDetails(ruleId: "r", title: nil, body: nil, image: "https://x.com/a.png", imageAlt: "대체")
        #expect(imageOnly.image == .web("https://x.com/a.png") && imageOnly.imageAlt == "대체")
    }

    @Test("D-181 이미지 값 읽기: preset 4종, https, 그 밖은 없음")
    func imageParse() {
        #expect(PopupImage.parse("preset:maintenance") == .preset(.maintenance))
        #expect(PopupImage.parse("preset:unknown") == .none)
        #expect(PopupImage.parse("https://a.com/x.png") == .web("https://a.com/x.png"))
        #expect(PopupImage.parse("http://a.com/x.png") == .none)
        #expect(PopupImage.parse(nil) == .none)
    }
}
