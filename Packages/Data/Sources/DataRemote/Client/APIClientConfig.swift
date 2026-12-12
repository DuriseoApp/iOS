import CoreCommon
import Foundation

/// 클라이언트 설정 (API.md 1장, D-194)
public struct APIClientConfig: Sendable {
    /// 서버 호스트(`https://` 없이). 비어 있으면 요청하지 않고 `INTERNAL_ERROR`
    public let host: String
    /// 공통 헤더 `X-App-Version`
    public let appVersion: String
    /// 공통 헤더 `X-App-Build`
    public let appBuild: String
    /// 공통 헤더 `X-OS-Version`: iOS 메이저 버전 정수 (17.4.1이면 17, D-194)
    public let osMajorVersion: Int
    /// Debug 빌드만 true: 요청·응답 전체(헤더·본문, 토큰 포함)를 로그에 남긴다. Release는 방법·경로·상태만 (NFR-SEC-01)
    public let logsFullTraffic: Bool

    public init(host: String, appVersion: String, appBuild: String, osMajorVersion: Int, logsFullTraffic: Bool) {
        self.host = host
        self.appVersion = appVersion
        self.appBuild = appBuild
        self.osMajorVersion = osMajorVersion
        self.logsFullTraffic = logsFullTraffic
    }

    public init(appConfig: AppConfig, logsFullTraffic: Bool, osMajorVersion: Int = ProcessInfo.processInfo.operatingSystemVersion.majorVersion) {
        self.init(host: appConfig.apiHost, appVersion: appConfig.appVersion, appBuild: appConfig.appBuild, osMajorVersion: osMajorVersion, logsFullTraffic: logsFullTraffic)
    }
}

/// 공통 요청 헤더 이름 (API.md 1장)
public enum CommonHeader {
    public static let platform = "X-Platform"
    public static let appVersion = "X-App-Version"
    public static let appBuild = "X-App-Build"
    public static let osVersion = "X-OS-Version"
    /// iOS 앱의 `X-Platform` 값 (D-194)
    public static let platformValue = "IOS"
}
