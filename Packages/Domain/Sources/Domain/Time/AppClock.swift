import Foundation

/// 현재 시각 (docs/ARCHITECTURE.md 7장). 테스트에서 고정하려고 주입받는다.
/// Swift 표준의 `Clock`(경과 시간용)과 겹치지 않게 이름을 `AppClock`으로 했다.
public protocol AppClock: Sendable {
    var now: Date { get }
}
