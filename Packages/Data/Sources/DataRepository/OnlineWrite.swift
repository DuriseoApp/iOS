import Domain

/// 쓰기는 온라인에서만 한다 (NFR-OFF-02, D-28). 오프라인이면 `block`을 부르지 않고 `.offline`을 던진다.
/// 리포지토리의 작성·수정·삭제·고정 등은 모두 이것으로 감싼다. 낙관적 갱신은 하지 않는다 (docs/ARCHITECTURE.md 2장).
public func runOnlineWrite<Value: Sendable>(
    _ networkMonitor: any NetworkMonitor,
    _ block: () async throws(DataError) -> Value
) async throws(DataError) -> Value {
    guard networkMonitor.isOnlineNow else {
        throw DataError.offline
    }
    return try await block()
}
