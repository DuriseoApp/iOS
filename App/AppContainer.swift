import CoreCommon
import DataLocal
import DataRemote
import Domain
import FeatureMain
import Foundation
import OSLog

/// 앱의 의존성을 앱 시작 때 한 번 만들어 Feature에 넘긴다 (docs/ARCHITECTURE.md 1장, D-192 생성자 주입). Android의 Hilt 모듈 자리다.
@MainActor
final class AppContainer {
    let config: AppConfig
    let apiClient: APIClient
    let networkMonitor: PathNetworkMonitor
    let clock: SystemClock
    /// 기기 저장소. 열지 못하면(디스크 문제) nil이고 오프라인 보기만 안 된다. 테이블은 기능 단위에서 생긴다
    let database: DuriseoDatabase?

    init(bundle: Bundle = .main) {
        config = AppConfig(infoDictionary: bundle.infoDictionary ?? [:])
        apiClient = APIClient(config: APIClientConfig(appConfig: config, logsFullTraffic: Self.isDebugBuild))
        networkMonitor = PathNetworkMonitor()
        clock = SystemClock()
        do {
            database = try DuriseoDatabase.onDisk()
        } catch {
            DuriseoLog.database.error("기기 저장소를 열지 못했어요: \(error.localizedDescription, privacy: .public)")
            database = nil
        }
        if config.apiHost.isEmpty {
            DuriseoLog.app.notice("서버 주소가 비어 있어요. Config/Secrets.xcconfig를 확인해 주세요 (docs/SETUP.md 2장)")
        }
    }

    var mainDependencies: MainDependencies {
        MainDependencies(networkMonitor: networkMonitor, clock: clock)
    }

    /// Debug·NoAdsDebug(구성 종류 debug)만 true. 요청·응답 전체 로그를 남긴다 (NFR-SEC-01은 Release만 막는다)
    private static var isDebugBuild: Bool {
        #if DEBUG
        true
        #else
        false
        #endif
    }
}
