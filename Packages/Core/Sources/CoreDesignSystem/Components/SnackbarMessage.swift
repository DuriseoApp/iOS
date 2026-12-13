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
}
