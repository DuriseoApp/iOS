/// 기기가 온라인인지 알려 준다 (NFR-OFF-01·02). 구현은 `DataRemote`의 `PathNetworkMonitor`.
public protocol NetworkMonitor: Sendable {
    /// 지금 온라인인지. 쓰기 전에 확인한다 (`runOnlineWrite`)
    var isOnlineNow: Bool { get }
    /// 온라인 여부가 바뀔 때마다 값을 내보낸다. 구독을 시작하면 지금 값을 먼저 내보낸다
    func onlineUpdates() -> AsyncStream<Bool>
}
