import SwiftUI

/// 스낵바 한 번. 같은 문구가 연달아 와도 다시 보이게 id를 둔다
public struct SnackbarMessage: Equatable, Sendable {
    public let id: UUID
    public let text: String

    public init(_ text: String, id: UUID = UUID()) {
        self.id = id
        self.text = text
    }
}

public extension View {
    /// 스낵바가 보이면 잠시 뒤 걷는다. SCREENS는 머무는 시간을 정하지 않아 Android(Material `SnackbarDuration.Short`)와 같은 4초
    func snackbarAutoDismiss(_ message: SnackbarMessage?, dismiss: @escaping @MainActor () -> Void) -> some View {
        modifier(SnackbarAutoDismiss(id: message?.id, dismiss: dismiss))
    }
}

/// `.task(id:)`를 쓰지 않는다: Xcode 26 SDK에서 iOS 17 대상 Release 링크가 실패한다(iOS 26의 새 `task(id:name:…)` 기호를 찾음)
private struct SnackbarAutoDismiss: ViewModifier {
    let id: UUID?
    let dismiss: @MainActor () -> Void
    @State private var timer: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .onAppear { schedule(id) }
            .onChange(of: id) { _, newID in schedule(newID) }
            .onDisappear { timer?.cancel() }
    }

    private func schedule(_ id: UUID?) {
        timer?.cancel()
        guard id != nil else { return }
        let dismiss = self.dismiss
        timer = Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { dismiss() }
        }
    }
}

/// 날짜 표기 "2026년 10월 12일" (연·월·일, 요일 없음, 앞자리 0 없음. SCREENS SCR-SET-01 "문구·형식")
public enum DuriseoDateText {
    public static func yearMonthDay(year: Int, month: Int, day: Int) -> String {
        String(localized: "date.yearMonthDay \(String(year)) \(String(month)) \(String(day))", bundle: .module)
    }

    /// 작성일·받은 시각 (NFR-TIME-02, D-129, SCREENS 공통 "날짜·시각 표기"): 기기 시간대로
    /// 오늘 "오늘 오전 9:12", 어제 "어제", 올해 "M월 d일", 다른 해 "yyyy년 M월 d일"
    public static func relative(_ date: Date, now: Date, timeZone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let (year, month, day) = (parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        let startOfToday = calendar.startOfDay(for: now)
        let startOfDate = calendar.startOfDay(for: date)
        if startOfDate == startOfToday {
            let hour = parts.hour ?? 0
            let minute = parts.minute ?? 0
            let period = hour < 12 ? String(localized: "time.am", bundle: .module) : String(localized: "time.pm", bundle: .module)
            let hour12 = hour % 12 == 0 ? 12 : hour % 12
            let time = String(localized: "time.hourMinute \(period) \(String(hour12)) \(String(format: "%02d", minute))", bundle: .module)
            return String(localized: "date.today \(time)", bundle: .module)
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: startOfToday), startOfDate == yesterday {
            return String(localized: "date.yesterday", bundle: .module)
        }
        if year == calendar.component(.year, from: now) {
            return String(localized: "date.monthDay \(String(month)) \(String(day))", bundle: .module)
        }
        return yearMonthDay(year: year, month: month, day: day)
    }
}
