import Domain
import Foundation
import os

/// "오늘 하루 안 보기" 기록 (D-179). 기기 단위라 `UserDefaults`에 두고 로그아웃·탈퇴(`clearAll`)로 지우지 않는다 (튜토리얼 표시 여부와 같음)
public final class PopupHiddenTodayDefaults: PopupHiddenTodayStore, @unchecked Sendable {
    private struct Record: Codable {
        var date: String
        var notices: [String]
        var rules: [String]
    }

    private let defaults: UserDefaults
    private let key = "appPopup.hiddenToday"
    private let lock = OSAllocatedUnfairLock()

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func hiddenIds(today: LocalDate) -> HiddenTodayIds {
        lock.withLock {
            guard let record = read(), record.date == today.isoString else {
                // 지난 날짜 기록은 정리한다
                defaults.removeObject(forKey: key)
                return .none
            }
            return HiddenTodayIds(notices: Set(record.notices), rules: Set(record.rules))
        }
    }

    public func hideToday(_ space: PopupIdSpace, id: String, today: LocalDate) {
        lock.withLock {
            var record = read().flatMap { $0.date == today.isoString ? $0 : nil } ?? Record(date: today.isoString, notices: [], rules: [])
            switch space {
            case .notice: if !record.notices.contains(id) { record.notices.append(id) }
            case .updateRule: if !record.rules.contains(id) { record.rules.append(id) }
            }
            if let data = try? JSONEncoder().encode(record) { defaults.set(data, forKey: key) }
        }
    }

    private func read() -> Record? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(Record.self, from: $0) }
    }
}
