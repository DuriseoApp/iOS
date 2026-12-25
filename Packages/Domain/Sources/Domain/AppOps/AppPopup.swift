import Foundation

/// `id` 이름 공간. 공지와 규칙은 같은 `id`여도 서로 다른 것이다 (D-178)
public enum PopupIdSpace: String, Sendable {
    case notice
    case updateRule
}

/// 팝업 종류. `order`가 표시 순서다: 강제 업데이트 → 앱을 막는 공지 → 권장 업데이트 → 알리는 공지 (D-178)
public enum PopupKind: Int, Sendable, Equatable, CaseIterable {
    case forceUpdate = 0
    case blockNotice = 1
    case recommendUpdate = 2
    case infoNotice = 3

    public var order: Int { rawValue }

    /// "오늘 하루 안 보기"를 기억하는 `id` 공간
    public var idSpace: PopupIdSpace {
        switch self {
        case .forceUpdate, .recommendUpdate: .updateRule
        case .blockNotice, .infoNotice: .notice
        }
    }

    /// 닫을 수 있고 [오늘 하루 안 보기]가 있는 종류. 강제 업데이트와 앱을 막는 공지는 없다 (D-179, FR-APP-02 AC4)
    public var canHideToday: Bool {
        self == .recommendUpdate || self == .infoNotice
    }
}

/// 화면이 그릴 팝업 하나 (SCR-APP-01·02)
public struct AppPopup: Equatable, Sendable {
    public let kind: PopupKind
    /// 규칙·공지 `id`. 426에서 details가 비었으면 nil
    public let id: String?
    public let title: String?
    public let body: String?
    public let image: PopupImage
    public let imageAlt: String?
    /// 공지의 링크 버튼. 업데이트에는 없다
    public let link: PopupLink?

    public init(kind: PopupKind, id: String?, title: String?, body: String?, image: PopupImage, imageAlt: String?, link: PopupLink?) {
        self.kind = kind
        self.id = id
        self.title = title
        self.body = body
        self.image = image
        self.imageAlt = imageAlt
        self.link = link
    }

    /// 같은 팝업인지(내용이 아니라 종류와 `id`)
    public var identity: PopupIdentity { PopupIdentity(kind: kind, id: id) }

    public func withoutImage() -> AppPopup {
        AppPopup(kind: kind, id: id, title: title, body: body, image: .none, imageAlt: imageAlt, link: link)
    }
}

public struct PopupIdentity: Hashable, Sendable {
    public let kind: PopupKind
    public let id: String?
}

public extension AppNotice {
    func toPopup() -> AppPopup {
        AppPopup(kind: closable ? .infoNotice : .blockNotice, id: id, title: title, body: body, image: image, imageAlt: imageAlt, link: link)
    }
}

public extension AppUpdateRule {
    func toPopup() -> AppPopup {
        AppPopup(kind: mode == .force ? .forceUpdate : .recommendUpdate, id: id, title: title, body: body, image: image, imageAlt: imageAlt, link: nil)
    }
}

public extension ForceUpdateSignal {
    /// 문구가 없으면 화면이 기본 문구를 쓴다 (D-180)
    func toPopup() -> AppPopup {
        AppPopup(kind: .forceUpdate, id: ruleId, title: title, body: body, image: image, imageAlt: imageAlt, link: nil)
    }

    /// 426 `details`의 문자열 그대로에서 만든다. `image`가 없으면 `preset:update` (FR-APP-02 AC7). 빈 문자열은 없는 것으로 본다
    static func fromDetails(ruleId: String?, title: String?, body: String?, image: String?, imageAlt: String?) -> ForceUpdateSignal {
        func clean(_ value: String?) -> String? { value?.isEmpty == false ? value : nil }
        let rawImage = clean(image)
        let title = clean(title)
        let body = clean(body)
        let alt = clean(imageAlt)
        let parsed: PopupImage = rawImage == nil ? .preset(.update) : PopupImage.parse(rawImage)
        // 제목 없이 본문만 있거나, 제목 없는 팝업인데 웹 이미지·대체 글이 없으면 기본 문구로 (D-183)
        if title == nil, body != nil || !(parsed.isWeb && alt != nil) {
            return ForceUpdateSignal(ruleId: clean(ruleId), title: nil, body: nil, image: .preset(.update), imageAlt: nil)
        }
        return ForceUpdateSignal(ruleId: clean(ruleId), title: title, body: body, image: parsed, imageAlt: alt)
    }
}

public extension PopupImage {
    var isWeb: Bool {
        if case .web = self { return true }
        return false
    }
}

/// 오늘 숨긴 `id` (기기 시간대의 오늘 날짜로 기억한 것, D-179)
public struct HiddenTodayIds: Equatable, Sendable {
    public var notices: Set<String>
    public var rules: Set<String>

    public init(notices: Set<String> = [], rules: Set<String> = []) {
        self.notices = notices
        self.rules = rules
    }

    public func contains(_ space: PopupIdSpace, _ id: String?) -> Bool {
        guard let id else { return false }
        switch space {
        case .notice: return notices.contains(id)
        case .updateRule: return rules.contains(id)
        }
    }

    public static let none = HiddenTodayIds()
}

/// 어느 팝업을 띄울지 정하는 순수 함수 모음 (FR-APP-01 AC5, FR-APP-02 AC5, D-178, D-179, API.md 4.9 3~5단계)
public enum AppPopupResolver {
    /// 두 곳의 목록을 합친다. 같은 `id`는 하나로 보고 Remote Config 값을 쓴다. 순서는 Remote Config 목록, 그다음 서버에만 있는 것의 서버 목록 순서.
    /// 한 목록 안에서 `id`가 겹치면 앞의 것만 쓴다
    public static func merge<T>(_ remote: [T], _ server: [T], id: (T) -> String) -> [T] {
        var seen = Set<String>()
        return (remote + server).filter { seen.insert(id($0)).inserted }
    }

    /// 지금 띄울 수 있는 팝업을 표시 순서대로. 첫 번째가 보일 것이다.
    /// - 공지는 기간·플랫폼으로, 규칙은 `env`에 맞는 것만. 합친 뒤에 거른다(같은 `id`는 Remote Config 값이 이긴다)
    /// - `hidden`에 있는 `id`는 건너뛴다. 강제 업데이트와 앱을 막는 공지는 숨기지 않는다 (D-179, FR-APP-02 AC4)
    /// - 같은 종류끼리는 426 → Remote Config 목록 → 서버 목록 순서(안정 정렬)
    /// - `forced`는 서버가 426으로 알려 준 강제 업데이트다. 같은 규칙이 목록에도 있으면 하나로 본다
    public static func resolveAll(remote: AppOpsData, server: AppOpsData?, env: AppEnvironment, now: Date, hidden: HiddenTodayIds = .none, forced: ForceUpdateSignal? = nil) -> [AppPopup] {
        let serverData = server ?? .empty
        let notices = merge(remote.notices, serverData.notices) { $0.id }.filter { $0.isActive(now: now, platform: env.platform) }
        let rules = merge(remote.rules, serverData.rules) { $0.id }.filter { $0.matches(env) }

        var candidates: [AppPopup] = []
        if let forced { candidates.append(forced.toPopup()) }
        candidates += rules.map { $0.toPopup() }
        candidates += notices.map { $0.toPopup() }

        let visible = candidates.enumerated().filter { index, popup in
            let duplicateOfForced = forced != nil && index > 0 && popup.kind == .forceUpdate && forced?.ruleId != nil && popup.id == forced?.ruleId
            return !duplicateOfForced && !(popup.kind.canHideToday && hidden.contains(popup.kind.idSpace, popup.id))
        }
        // 안정 정렬: 같은 종류는 위에서 쌓은 순서를 지킨다
        return visible.sorted { lhs, rhs in
            lhs.element.kind.order != rhs.element.kind.order ? lhs.element.kind.order < rhs.element.kind.order : lhs.offset < rhs.offset
        }.map(\.element)
    }
}
