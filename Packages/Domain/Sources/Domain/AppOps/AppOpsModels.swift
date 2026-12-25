import Foundation

/// 팝업·규칙의 `platform` (API.md 3.7). 이 앱은 `.ios`다
public enum AppPlatform: String, Sendable, Equatable {
    case android = "ANDROID"
    case ios = "IOS"
}

/// 앱에 넣어 둔 기본 이미지 4종의 키 (D-181, `preset:<키>`)
public enum PopupPreset: String, Sendable, Equatable, CaseIterable {
    case maintenance
    case error
    case update
    case notice
}

/// 팝업 이미지 (D-181). 모르는 값이거나 없으면 `.none`
public enum PopupImage: Equatable, Sendable {
    /// `preset:<키>`: 앱에 넣어 둔 기본 이미지를 작게(가운데 원형) 쓴다
    case preset(PopupPreset)
    /// `https://` 주소: 받아서 팝업 안쪽 폭에 원래 비율로 쓴다
    case web(String)
    case none

    /// `image` 문자열을 읽는다. `preset:` 4종·`https://` 주소가 아니면 `.none` (SCREENS "값 거르기")
    public static func parse(_ raw: String?) -> PopupImage {
        guard let raw else { return .none }
        if raw.hasPrefix("preset:") {
            return PopupPreset(rawValue: String(raw.dropFirst("preset:".count))).map(PopupImage.preset) ?? .none
        }
        return AppOpsText.isHTTPS(raw) ? .web(raw) : .none
    }
}

public enum AppOpsText {
    /// `https://`로 시작하는 주소인지 (링크·이미지 공통, D-183)
    public static func isHTTPS(_ value: String) -> Bool {
        value.hasPrefix("https://") && value.count > "https://".count
    }
}

/// 링크 버튼. 글자와 `https://` 주소가 둘 다 있을 때만 만든다 (FR-APP-01 AC3)
public struct PopupLink: Equatable, Sendable {
    public let text: String
    public let url: String

    public init(text: String, url: String) {
        self.text = text
        self.url = url
    }
}

/// 공지 팝업 (API.md 3.7 `AppNotice`). 값 거르기를 끝낸 모양이다
public struct AppNotice: Equatable, Sendable {
    public let id: String
    /// false = 앱을 막는 공지, true = 알리는 공지
    public let closable: Bool
    public let title: String?
    public let body: String?
    public let image: PopupImage
    public let imageAlt: String?
    public let link: PopupLink?
    /// nil이면 모든 플랫폼
    public let platform: AppPlatform?
    public let startsAt: Date?
    public let endsAt: Date?

    public init(id: String, closable: Bool, title: String?, body: String?, image: PopupImage, imageAlt: String?, link: PopupLink?, platform: AppPlatform?, startsAt: Date?, endsAt: Date?) {
        self.id = id
        self.closable = closable
        self.title = title
        self.body = body
        self.image = image
        self.imageAlt = imageAlt
        self.link = link
        self.platform = platform
        self.startsAt = startsAt
        self.endsAt = endsAt
    }

    /// 지금 이 앱에 유효한가: 기간과 플랫폼 (FR-APP-01 AC1, API.md 3.7 "지금 유효함")
    public func isActive(now: Date, platform: AppPlatform) -> Bool {
        let started = startsAt.map { $0 <= now } ?? true
        let notEnded = endsAt.map { now < $0 } ?? true
        let platformOK = self.platform.map { $0 == platform } ?? true
        return started && notEnded && platformOK
    }
}

public enum UpdateMode: String, Sendable, Equatable {
    case force = "FORCE"
    case recommend = "RECOMMEND"
}

/// 업데이트 규칙의 빌드 번호 조건 (API.md 3.7)
public enum BuildCondition: Equatable, Sendable {
    case eq(Int)
    case lte(Int)
    case gte(Int)
    /// 양 끝 포함
    case range(min: Int, max: Int)
    case among(Set<Int>)

    public func matches(_ build: Int) -> Bool {
        switch self {
        case .eq(let value): build == value
        case .lte(let value): build <= value
        case .gte(let value): build >= value
        case .range(let min, let max): min <= build && build <= max
        case .among(let values): values.contains(build)
        }
    }
}

/// OS 버전 조건 (iOS는 메이저 버전, D-194). 양 끝 포함, nil이면 그쪽은 제한 없음
public struct OsCondition: Equatable, Sendable {
    public let min: Int?
    public let max: Int?

    public init(min: Int?, max: Int?) {
        self.min = min
        self.max = max
    }

    public func matches(_ version: Int) -> Bool {
        (min.map { version >= $0 } ?? true) && (max.map { version <= $0 } ?? true)
    }
}

/// 업데이트 규칙 (API.md 3.7 `AppUpdateRule`). 값 거르기를 끝낸 모양이다
public struct AppUpdateRule: Equatable, Sendable {
    public let id: String
    public let mode: UpdateMode
    public let platform: AppPlatform
    public let build: BuildCondition
    public let os: OsCondition?
    public let title: String?
    public let body: String?
    /// 규칙에 `image`가 없으면 읽는 쪽이 `preset:update`로 채운다 (FR-APP-02 AC7)
    public let image: PopupImage
    public let imageAlt: String?

    public init(id: String, mode: UpdateMode, platform: AppPlatform, build: BuildCondition, os: OsCondition?, title: String?, body: String?, image: PopupImage, imageAlt: String?) {
        self.id = id
        self.mode = mode
        self.platform = platform
        self.build = build
        self.os = os
        self.title = title
        self.body = body
        self.image = image
        self.imageAlt = imageAlt
    }

    /// 이 앱에 맞는가: 플랫폼·빌드·OS 버전을 모두 만족 (API.md 3.7 "업데이트 규칙 맞춤 판단", 서버 R-20과 같은 식)
    public func matches(_ env: AppEnvironment) -> Bool {
        platform == env.platform && build.matches(env.build) && (os?.matches(env.osVersion) ?? true)
    }
}

/// 한 곳(Remote Config 또는 서버)에서 읽은 공지와 규칙. 목록 순서를 그대로 둔다 (D-178)
public struct AppOpsData: Equatable, Sendable {
    public let notices: [AppNotice]
    public let rules: [AppUpdateRule]

    public init(notices: [AppNotice], rules: [AppUpdateRule]) {
        self.notices = notices
        self.rules = rules
    }

    public static let empty = AppOpsData(notices: [], rules: [])
}

/// 이 앱의 플랫폼·빌드 번호(`CFBundleVersion`)·OS 메이저 버전 (D-194)
public struct AppEnvironment: Equatable, Sendable {
    public let platform: AppPlatform
    public let build: Int
    public let osVersion: Int

    public init(platform: AppPlatform = .ios, build: Int, osVersion: Int) {
        self.platform = platform
        self.build = build
        self.osVersion = osVersion
    }
}

/// 서버가 426 `APP_VERSION_UNSUPPORTED`로 알려 준 강제 업데이트 (API.md 1.1 details, 4.9 7단계).
/// `title`·`body`가 nil이면 앱 기본 문구, `image`가 `.none`이면 `preset:update` (D-180, FR-APP-02 AC7)
public struct ForceUpdateSignal: Equatable, Sendable {
    /// details가 비었으면 nil
    public let ruleId: String?
    public let title: String?
    public let body: String?
    public let image: PopupImage
    public let imageAlt: String?

    public init(ruleId: String?, title: String?, body: String?, image: PopupImage, imageAlt: String?) {
        self.ruleId = ruleId
        self.title = title
        self.body = body
        self.image = image
        self.imageAlt = imageAlt
    }
}
