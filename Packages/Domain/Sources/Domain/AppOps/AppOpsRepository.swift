import Foundation

/// 두 곳에서 읽은 값 한 벌. `server`가 nil이면 서버 값을 못 받았다(3초 안에 답이 없음, 오류, 오프라인).
/// `remote`는 Remote Config의 (마지막으로 활성화한) 값이다. 값이 없거나 Firebase가 없으면 비어 있다
public struct AppOpsSnapshot: Equatable, Sendable {
    public let remote: AppOpsData
    public let server: AppOpsData?

    public init(remote: AppOpsData, server: AppOpsData?) {
        self.remote = remote
        self.server = server
    }
}

/// 공지·업데이트 팝업의 원천 값 (FR-APP-01 AC6, D-176~D-178, API.md 4.9 2단계). 어느 팝업을 띄울지는 `AppPopupCoordinator`가 정한다
public protocol AppOpsRepository: Sendable {
    /// Remote Config와 서버를 **동시에** 읽는다. 서버는 3초까지만 기다리고, 실패·시간 초과·오프라인이면 `server`가 nil.
    /// Remote Config도 3초까지만 기다리고 늦으면 마지막으로 활성화한 값을 쓴다(늦게 도착해 값이 바뀌면 `changes`로 알린다, D-190 ①).
    /// 가져오기 간격은 5분이다 (D-178). 던지지 않는다
    func check() async -> AppOpsSnapshot

    /// Remote Config 값이 바뀔 때(실시간 리스너가 활성화한 뒤, 또는 `check` 때 늦게 도착한 값). `server`는 nil이다:
    /// 마지막으로 받은 서버 값과 합치는 것은 `AppPopupCoordinator`가 한다. 구독하는 동안만 듣는다
    func changes() -> AsyncStream<AppOpsSnapshot>
}

public extension AppOpsRepository {
    /// Remote Config가 없는 원천 (테스트 등)
    func changes() -> AsyncStream<AppOpsSnapshot> {
        AsyncStream { $0.finish() }
    }
}

/// 서버 어느 요청이든 426 `APP_VERSION_UNSUPPORTED`를 받으면 채운다 (R-20, 4.9 7단계). 토큰·로컬 데이터는 지우지 않는다.
/// 앱이 살아 있는 동안 유지한다 (D-190 ②)
public protocol ForceUpdateSignals: AnyObject, Sendable {
    var current: ForceUpdateSignal? { get }
    func received(_ signal: ForceUpdateSignal)
    /// 서버 목록에서 그 규칙이 사라졌을 때 닫는다
    func clear()
    /// 받을 때마다 (구독 전에 받은 마지막 신호도 먼저 보낸다)
    func updates() -> AsyncStream<ForceUpdateSignal>
}

/// "오늘 하루 안 보기"를 기기에 기억한다 (D-179). 기기 단위라 로그아웃·탈퇴로 지우지 않는다
public protocol PopupHiddenTodayStore: Sendable {
    /// `today`에 숨긴 `id`. 지난 날짜 기록은 이때 정리한다
    func hiddenIds(today: LocalDate) -> HiddenTodayIds
    /// `id`를 `today`(기기 시간대의 오늘) 자정까지 숨긴다. 공지와 규칙의 `id`는 따로 기억한다
    func hideToday(_ space: PopupIdSpace, id: String, today: LocalDate)
}

/// `https://` 팝업 이미지. 띄우기 전에 받아 두고(Q-23) 화면은 받아 둔 것을 그린다. 인증·공통 헤더 없이 받는다
public protocol PopupImageLoading: Sendable {
    /// 받아 두었으면 true, 못 받으면 false (던지지 않는다). 시간 제한은 부르는 쪽이 건다
    func prefetch(_ url: String) async -> Bool
    /// 받아 둔 바이트
    func cached(_ url: String) -> Data?
}
