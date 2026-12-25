import CoreAds
import CoreCommon
import DataLocal
import DataRemote
import DataRepository
import Domain
import FeatureAppOps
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
    let database: DuriseoDatabase
    let tokenStorage: KeychainTokenStorage
    let session: SessionManager
    let socialSignIn: LiveSocialSignIn
    let auth: AuthRepositoryImpl
    let me: MeRepositoryImpl
    let couple: CoupleRepositoryImpl
    let events: EventRepositoryImpl
    let anniversaries: AnniversaryRepositoryImpl
    let memos: MemoRepositoryImpl
    let notifications: NotificationRepositoryImpl
    let profile: ProfileRepositoryImpl
    /// 426 신호 (모든 클라이언트가 채운다, D-180)
    let forceUpdates = ForceUpdateSignalBox()
    /// 공지·업데이트 팝업 (SCR-APP-01·02, 단위 9)
    let appPopups: AppPopupPresenter
    /// 광고 설정 (FR-AD-04, D-195). NoAdsDebug와 단위 ID가 빈 Release는 꺼짐
    var adsSettings: AdsSettings { AdsSettings(config: config) }

    init(bundle: Bundle = .main) {
        config = AppConfig(infoDictionary: bundle.infoDictionary ?? [:])
        networkMonitor = PathNetworkMonitor()
        clock = SystemClock()
        database = Self.openDatabase()
        if config.apiHost.isEmpty {
            DuriseoLog.app.notice("서버 주소가 비어 있어요. Config/Secrets.xcconfig를 확인해 주세요 (docs/SETUP.md 2장)")
        }

        // 토큰·세션 (단위 2 결정 1~4)
        tokenStorage = KeychainTokenStorage()
        let acknowledged = AcknowledgedSpaceStore()
        let generation = CacheGeneration()
        session = SessionManager(tokenStorage: tokenStorage, database: database, social: LiveSocialSessionClearing(config: config), acknowledged: acknowledged, generation: generation)
        let clientConfig = APIClientConfig(appConfig: config, logsFullTraffic: Self.isDebugBuild)
        // 갱신은 토큰 없는 클라이언트로 보낸다 (인증 클라이언트로 보내면 401이 다시 갱신을 부른다)
        let refreshAPI = AuthAPI(client: APIClient(config: clientConfig, forceUpdates: forceUpdates))
        let refresher = TokenRefresher(tokenStorage: tokenStorage, sessionEnding: session) { (refreshToken: String) async throws(DataError) -> AuthTokens in
            try await refreshAPI.refresh(refreshToken: refreshToken)
        }
        apiClient = APIClient(config: clientConfig, auth: AuthContext(tokenStorage: tokenStorage, refresher: refresher, sessionEnding: session), forceUpdates: forceUpdates)
        let authAPI = AuthAPI(client: apiClient)

        me = MeRepositoryImpl(remote: authAPI, store: MeStore(database: database), session: session, acknowledged: acknowledged, generation: generation)
        auth = AuthRepositoryImpl(remote: authAPI, tokenStorage: tokenStorage, session: session, me: me, settings: DeviceSettings(), networkMonitor: networkMonitor)
        couple = CoupleRepositoryImpl(remote: CoupleAPI(client: apiClient), me: me, generation: generation, networkMonitor: networkMonitor)
        anniversaries = AnniversaryRepositoryImpl(remote: AnniversaryAPI(client: apiClient), store: AnniversaryStore(database: database), generation: generation, networkMonitor: networkMonitor)
        notifications = NotificationRepositoryImpl(remote: NotificationAPI(client: apiClient), store: NotificationStore(database: database), generation: generation, networkMonitor: networkMonitor, clock: clock)
        memos = MemoRepositoryImpl(remote: MemoAPI(client: apiClient), store: MemoStore(database: database), generation: generation, networkMonitor: networkMonitor)
        events = EventRepositoryImpl(remote: EventAPI(client: apiClient), store: EventStore(database: database), generation: generation, networkMonitor: networkMonitor)
        profile = ProfileRepositoryImpl(remote: ProfileAPI(client: apiClient), me: me, photos: ProfilePhotoStore(database: database), network: networkMonitor, generation: generation)

        socialSignIn = LiveSocialSignIn(config: config)
        socialSignIn.configure()

        // 공지·업데이트 팝업 (API.md 4.9): 공개 조회는 토큰 없이 공통 헤더만 붙인다
        let images = PopupImageLoader()
        let coordinator = AppPopupCoordinator(
            // GoogleService-Info.plist가 있으면 Firebase를 켜고 Remote Config도 읽는다 (단위 9-2, docs/SETUP.md)
            repository: AppOpsRepositoryImpl(remote: AppOpsAPI(client: APIClient(config: clientConfig, forceUpdates: forceUpdates)), gateway: FirebaseRemoteConfigGateway.makeIfAvailable()),
            hiddenStore: PopupHiddenTodayDefaults(),
            forceSignals: forceUpdates,
            images: images,
            environment: AppEnvironment(build: Int(config.appBuild) ?? 0, osVersion: clientConfig.osMajorVersion),
            clock: clock
        )
        appPopups = AppPopupPresenter(store: AppPopupStore(coordinator: coordinator, forceSignals: forceUpdates, appStoreURL: config.appStoreURL), images: images)
    }

    var mainDependencies: MainDependencies {
        MainDependencies(networkMonitor: networkMonitor, clock: clock, auth: auth, me: me, couple: couple, events: events, anniversaries: anniversaries, memos: memos, notifications: notifications, profile: profile, tutorial: TutorialStore(), socialSignIn: socialSignIn)
    }

    /// 앱 지원 폴더의 DB. 열지 못하면(디스크 문제) 메모리 DB로 돌고 오프라인 보기만 안 된다
    private static func openDatabase() -> DuriseoDatabase {
        do {
            return try DuriseoDatabase.onDisk()
        } catch {
            DuriseoLog.database.error("기기 저장소를 열지 못했어요: \(error.localizedDescription, privacy: .public)")
            // 메모리 DB는 마이그레이션만 하므로 실패하지 않는다
            return try! DuriseoDatabase.inMemory()
        }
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
