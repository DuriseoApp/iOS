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
        task(id: message?.id) {
            guard message != nil else { return }
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { dismiss() }
        }
    }
}
