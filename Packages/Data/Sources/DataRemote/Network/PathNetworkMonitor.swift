import Domain
import Foundation
// Network 프레임워크 타입은 스레드 안전하지만 아직 Sendable 표시가 없는 SDK가 있어 @preconcurrency로 가져온다
@preconcurrency import Network
import os

/// `NWPathMonitor`로 온라인 여부를 본다 (NFR-OFF-01·02). 경로가 `satisfied`면 온라인이다.
public final class PathNetworkMonitor: NetworkMonitor, Sendable {
    private let monitor = NWPathMonitor()
    private let online = OSAllocatedUnfairLock(initialState: true)
    private let continuations = OSAllocatedUnfairLock(initialState: [UUID: AsyncStream<Bool>.Continuation]())

    public init() {
        let online = self.online
        let continuations = self.continuations
        monitor.pathUpdateHandler = { path in
            let isOnline = path.status == .satisfied
            online.withLock { $0 = isOnline }
            for continuation in continuations.withLock({ Array($0.values) }) {
                continuation.yield(isOnline)
            }
        }
        monitor.start(queue: DispatchQueue(label: "com.duriseo.ios.network-monitor"))
    }

    deinit {
        monitor.cancel()
    }

    public var isOnlineNow: Bool { online.withLock { $0 } }

    public func onlineUpdates() -> AsyncStream<Bool> {
        let id = UUID()
        let continuations = self.continuations
        return AsyncStream { continuation in
            continuation.yield(isOnlineNow)
            continuations.withLock { $0[id] = continuation }
            continuation.onTermination = { _ in
                continuations.withLock { $0[id] = nil }
            }
        }
    }
}
