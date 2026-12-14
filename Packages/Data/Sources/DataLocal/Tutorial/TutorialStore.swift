import Domain
import Foundation
import os

/// 캘린더 튜토리얼을 본 기록 (FR-CAL-06 AC4). `UserDefaults`에 두고 기기 데이터 지우기(`SessionManager.clearUserData`)는 건드리지 않는다
public final class TutorialStore: TutorialRepository {
    private let defaults: UncheckedDefaults
    private let lock = OSAllocatedUnfairLock()

    public init(defaults: UserDefaults = .standard) {
        self.defaults = UncheckedDefaults(defaults)
    }

    public func markCalendarTutorialShownIfFirst() -> Bool {
        lock.withLock {
            guard !defaults.value.bool(forKey: Self.key) else { return false }
            defaults.value.set(true, forKey: Self.key)
            return true
        }
    }

    static let key = "duriseo.calendarTutorialShown"
}
