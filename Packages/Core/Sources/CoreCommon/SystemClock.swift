import Domain
import Foundation

/// 실제 시각 (docs/ARCHITECTURE.md 7장). 테스트는 고정 시계를 쓴다.
public struct SystemClock: AppClock {
    public init() {}

    public var now: Date { Date() }
}
