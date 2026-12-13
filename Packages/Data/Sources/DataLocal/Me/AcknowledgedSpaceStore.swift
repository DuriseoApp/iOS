import Foundation
import os

/// 기기에 저장한 "확인한 공간 ID" (API.md 4.4의 8단계, D-98). 서버에는 없다.
/// 저장 시점은 세 가지뿐이다: 개인 공간을 받을 때마다, 연결 완료 시트를 닫거나 마칠 때, 해제 초기화 때.
public final class AcknowledgedSpaceStore: Sendable {
    private let defaults: UncheckedDefaults
    private let current: OSAllocatedUnfairLock<String?>
    private let listeners = OSAllocatedUnfairLock(initialState: [UUID: AsyncStream<String?>.Continuation]())

    public init(defaults: UserDefaults = .standard) {
        self.defaults = UncheckedDefaults(defaults)
        current = OSAllocatedUnfairLock(initialState: defaults.string(forKey: Self.key))
    }

    public var value: String? { current.withLock { $0 } }

    public func set(_ spaceId: String?) {
        let changed = current.withLock { state -> Bool in
            guard state != spaceId else { return false }
            state = spaceId
            return true
        }
        guard changed else { return }
        defaults.value.set(spaceId, forKey: Self.key)
        for continuation in listeners.withLock({ Array($0.values) }) {
            continuation.yield(spaceId)
        }
    }

    /// 현재 값부터 바뀔 때마다
    public func observe() -> AsyncStream<String?> {
        AsyncStream { continuation in
            let id = UUID()
            listeners.withLock { $0[id] = continuation }
            continuation.yield(value)
            continuation.onTermination = { [weak self] _ in
                self?.listeners.withLock { _ = $0.removeValue(forKey: id) }
            }
        }
    }

    static let key = "duriseo.acknowledgedSpaceId"
}

/// 기기 캐시 세대. 지울 때마다 올라간다. 요청 전에 적어 둔 세대와 다르면(그 사이 지워짐) 늦게 온 응답을 저장하지 않는다
public final class CacheGeneration: Sendable {
    private let value = OSAllocatedUnfairLock(initialState: 0)

    public init() {}

    public var current: Int { value.withLock { $0 } }

    public func invalidate() {
        value.withLock { $0 += 1 }
    }
}

/// `UserDefaults`는 스레드 안전하지만 Sendable로 표시돼 있지 않다
struct UncheckedDefaults: @unchecked Sendable {
    let value: UserDefaults
    init(_ value: UserDefaults) { self.value = value }
}
