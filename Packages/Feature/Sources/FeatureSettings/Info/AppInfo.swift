import Foundation
import UIKit

/// 앱 정보 카드와 문의 메일에 쓰는 값 (FR-SET-02 AC1·AC6, D-150)
public struct AppInfo: Equatable, Sendable {
    /// `CFBundleShortVersionString`
    public let version: String
    /// `CFBundleVersion`
    public let build: String
    /// iOS 전체 버전 (예: 17.4.1, Q-26 ④)
    public let osVersion: String
    /// 기기 모델 식별자 (예: iPhone15,2)
    public let deviceModel: String

    public init(version: String, build: String, osVersion: String, deviceModel: String) {
        self.version = version
        self.build = build
        self.osVersion = osVersion
        self.deviceModel = deviceModel
    }

    /// 앱 정보 카드의 "버전 1.0.0 (100)"
    public var versionLine: String {
        String(localized: "appInfo.version \(version) \(build)", bundle: .module)
    }

    @MainActor
    public static var current: AppInfo {
        let info = Bundle.main.infoDictionary ?? [:]
        return AppInfo(
            version: info["CFBundleShortVersionString"] as? String ?? "",
            build: info["CFBundleVersion"] as? String ?? "",
            osVersion: UIDevice.current.systemVersion,
            deviceModel: Self.modelIdentifier()
        )
    }

    /// 시뮬레이터면 흉내 내는 기기의 식별자
    private static func modelIdentifier() -> String {
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] {
            return simulated
        }
        var system = utsname()
        uname(&system)
        return withUnsafeBytes(of: &system.machine) { buffer in
            String(decoding: buffer.prefix { $0 != 0 }, as: UTF8.self)
        }
    }
}

/// 문의하기 (FR-SET-02 AC1·AC6, D-150, D-155)
public enum ContactMail {
    /// 받는 주소 (D-155). 메일 앱이 없을 때 다이얼로그에 보이고 [복사]도 이 값을 쓴다
    public static let address = "jucoding99@gmail.com"

    /// 본문 세 줄: "앱 버전: …", "iOS 버전: …", "기기 모델: …"
    public static func body(_ info: AppInfo) -> String {
        [
            String(localized: "contact.body.appVersion \(info.version)", bundle: .module),
            String(localized: "contact.body.osVersion \(info.osVersion)", bundle: .module),
            String(localized: "contact.body.deviceModel \(info.deviceModel)", bundle: .module),
        ].joined(separator: "\n")
    }

    /// `mailto:` 주소. 제목은 "[둘이서 문의]"
    public static func url(_ info: AppInfo) -> URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = address
        components.queryItems = [
            URLQueryItem(name: "subject", value: String(localized: "contact.subject", bundle: .module)),
            URLQueryItem(name: "body", value: body(info)),
        ]
        return components.url
    }
}

/// 정보의 웹 페이지 (D-154)
public enum InfoLinks {
    /// "이용약관 · 개인정보처리방침" 한 행은 개인정보처리방침 페이지를 연다 (SCREENS SCR-SET-01, Android `SETTINGS_ROW_URL`과 같음)
    public static let termsRow = URL(string: "https://juco-io.notion.site/41e5430a43d18054aba8fcbd4cf6c515")!
}
