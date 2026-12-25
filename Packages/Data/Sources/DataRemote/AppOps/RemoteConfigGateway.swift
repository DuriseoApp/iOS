@preconcurrency import FirebaseCore
@preconcurrency import FirebaseRemoteConfig
import Domain
import Foundation
import OSLog
import CoreCommon

/// Remote Config 값 두 개 (`{"items":[…]}` JSON). 값이 없으면 nil (한 번도 받지 못했거나 키가 없음)
public struct RemoteConfigValues: Equatable, Sendable {
    public let notices: Data?
    public let rules: Data?

    public init(notices: Data?, rules: Data?) {
        self.notices = notices
        self.rules = rules
    }
}

/// Firebase Remote Config를 감싼다 (D-176, D-177, API.md 4.9). 테스트는 이 프로토콜을 가짜로 바꾼다
public protocol RemoteConfigGateway: Sendable {
    /// 새 값을 가져와 활성화한다 (가져오기 간격 5분: 그 안이면 서버에 가지 않고 활성화된 값을 쓴다). 성공하면 true, 실패·Firebase 없음이면 false
    func fetchAndActivate() async -> Bool
    /// 지금 활성화된 값(마지막으로 받아 둔 값). 앱 시작 직후에도 기기에 남은 값을 읽는다
    func currentValues() -> RemoteConfigValues
    /// 실시간 리스너가 새 값을 활성화해 실제로 바뀔 때마다 한 번씩. 구독하는 동안만 듣는다
    func updates() -> AsyncStream<Void>
}

/// `GoogleService-Info.plist`가 없는 빌드(CI 등): Remote Config 없이 서버 값만으로 동작한다 (docs/SETUP.md)
public struct NoRemoteConfigGateway: RemoteConfigGateway {
    public init() {}
    public func fetchAndActivate() async -> Bool { false }
    public func currentValues() -> RemoteConfigValues { RemoteConfigValues(notices: nil, rules: nil) }
    public func updates() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
}

public final class FirebaseRemoteConfigGateway: RemoteConfigGateway, @unchecked Sendable {
    static let noticesKey = "app_notices"
    static let rulesKey = "app_update_rules"
    /// 가져오기 간격 5분 (D-178, 기본 12시간 캐시는 쓰지 않는다)
    static let minimumFetchInterval: TimeInterval = 300

    private let config: RemoteConfig

    private init(config: RemoteConfig) {
        self.config = config
        let settings = RemoteConfigSettings()
        settings.minimumFetchInterval = Self.minimumFetchInterval
        config.configSettings = settings
    }

    /// 앱의 `GoogleService-Info.plist`가 있으면 Firebase를 켜고 Remote Config를, 없으면 `NoRemoteConfigGateway`를 돌려준다. 앱 시작 때 메인 스레드에서 한 번 부른다
    @MainActor
    public static func makeIfAvailable(bundle: Bundle = .main) -> any RemoteConfigGateway {
        guard bundle.path(forResource: "GoogleService-Info", ofType: "plist") != nil else {
            DuriseoLog.app.notice("Firebase 설정(GoogleService-Info.plist)이 없어 Remote Config 없이 서버 값만 써요")
            return NoRemoteConfigGateway()
        }
        if FirebaseApp.app() == nil {
            FirebaseApp.configure()
        }
        return FirebaseRemoteConfigGateway(config: RemoteConfig.remoteConfig())
    }

    public func fetchAndActivate() async -> Bool {
        await withCheckedContinuation { continuation in
            config.fetchAndActivate { status, _ in
                continuation.resume(returning: status != .error)
            }
        }
    }

    public func currentValues() -> RemoteConfigValues {
        func value(_ key: String) -> Data? {
            let data = config.configValue(forKey: key).dataValue
            return data.isEmpty ? nil : data
        }
        return RemoteConfigValues(notices: value(Self.noticesKey), rules: value(Self.rulesKey))
    }

    public func updates() -> AsyncStream<Void> {
        let (stream, continuation) = AsyncStream<Void>.makeStream()
        let config = self.config
        let registration = config.addOnConfigUpdateListener { _, error in
            if let error {
                // 실시간 리스너 오류는 다음 확인 때 가져오기로 메운다. 값은 로그에 남기지 않는다
                DuriseoLog.network.info("Remote Config 실시간 업데이트 오류: \((error as NSError).code, privacy: .public)")
                return
            }
            // 활성화한 값이 실제로 바뀐 때만 알린다
            config.activate { changed, _ in
                if changed { continuation.yield(()) }
            }
        }
        continuation.onTermination = { _ in registration.remove() }
        return stream
    }
}
