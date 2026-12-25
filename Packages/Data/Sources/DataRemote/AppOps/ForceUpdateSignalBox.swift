import Domain
import Foundation
import os

/// 426 신호를 앱이 살아 있는 동안 들고 있는다 (D-190 ②). `APIClient`가 채우고 팝업 화면이 듣는다
public final class ForceUpdateSignalBox: ForceUpdateSignals, @unchecked Sendable {
    private struct State {
        var current: ForceUpdateSignal?
        var listeners: [UUID: AsyncStream<ForceUpdateSignal>.Continuation] = [:]
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    public init() {}

    public var current: ForceUpdateSignal? { state.withLock { $0.current } }

    public func received(_ signal: ForceUpdateSignal) {
        let listeners = state.withLock { s -> [AsyncStream<ForceUpdateSignal>.Continuation] in
            s.current = signal
            return Array(s.listeners.values)
        }
        listeners.forEach { $0.yield(signal) }
    }

    public func clear() {
        state.withLock { $0.current = nil }
    }

    public func updates() -> AsyncStream<ForceUpdateSignal> {
        let (stream, continuation) = AsyncStream<ForceUpdateSignal>.makeStream()
        let id = UUID()
        let last = state.withLock { s -> ForceUpdateSignal? in
            s.listeners[id] = continuation
            return s.current
        }
        if let last { continuation.yield(last) }
        continuation.onTermination = { [weak self] _ in
            self?.state.withLock { _ = $0.listeners.removeValue(forKey: id) }
        }
        return stream
    }
}
