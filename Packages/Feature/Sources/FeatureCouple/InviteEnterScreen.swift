import CoreDesignSystem
import SwiftUI

/// SCR-COUPLE-03 초대코드 입력하기. 보이지 않는 입력 칸 위에 칸 6개를 그린다 (Android 결정 10)
public struct InviteEnterScreen: View {
    private let state: InviteEnterState
    private let send: (InviteEnterIntent) -> Void
    private let onPaste: () -> Void
    @FocusState private var isFocused: Bool

    /// `onPaste`: 화면이 클립보드를 읽어 `.pasted`로 넘긴다 (사용자 결정 2)
    public init(state: InviteEnterState, send: @escaping (InviteEnterIntent) -> Void, onPaste: @escaping () -> Void = {}) {
        self.state = state
        self.send = send
        self.onPaste = onPaste
    }

    public var body: some View {
        VStack(spacing: 0) {
            BackOnlyBar(showsBack: true) { send(.tapBack) }
            ScrollView {
                VStack(alignment: .leading, spacing: DuriseoBoard.Couple.pageSpacing) {
                    PageHeading("invite.enter.title", message: "invite.enter.subtitle")
                    VStack(alignment: .leading, spacing: DuriseoSpacing.space3) {
                        Text("invite.enter.label", bundle: .module)
                            .duriseoTextStyle(.label)
                            .foregroundStyle(DuriseoColor.ink600)
                        codeField
                        if let error = state.error {
                            errorLine(error)
                        }
                        Button(action: onPaste) {
                            HStack(spacing: DuriseoBoard.Couple.metaGap) {
                                DuriseoIcon.paste.image.resizable().frame(width: DuriseoBoard.Sheet.smallIcon, height: DuriseoBoard.Sheet.smallIcon)
                                Text("invite.enter.paste", bundle: .module)
                            }
                        }
                        .buttonStyle(.duriseo(.outline))
                    }
                }
                .padding(EdgeInsets(top: DuriseoBoard.Couple.pageTopPadding, leading: DuriseoSpacing.space6, bottom: DuriseoSpacing.space6, trailing: DuriseoSpacing.space6))
            }
            BottomBar {
                Button { send(.tapConnect) } label: { Text("invite.enter.connect", bundle: .module) }
                    .buttonStyle(.duriseoPrimary)
                    .disabled(!state.canSubmit)
            }
        }
        .background(DuriseoColor.surface0.ignoresSafeArea())
        .duriseoOverlays(dialog: nil, isLoading: state.isLoading, snackbar: state.snackbar?.text, onDialogCancel: {}, onDialogConfirm: {})
        .onAppear { isFocused = true }
    }

    private var codeField: some View {
        ZStack {
            DuriseoCodeBoxes(
                code: state.code,
                style: .entry(current: isFocused && state.code.count < 6 ? state.code.count : nil, hasError: state.error?.marksBoxes == true)
            )
            .accessibilityHidden(true)
            TextField(
                "",
                text: Binding(get: { state.code }, set: { send(.codeChanged($0)) })
            )
            .focused($isFocused)
            .keyboardType(.asciiCapable)
            .textInputAutocapitalization(.characters)
            .autocorrectionDisabled()
            .textContentType(.oneTimeCode)
            .foregroundStyle(.clear)
            .tint(.clear)
            .accessibilityLabel(Text("invite.enter.label", bundle: .module))
        }
        .contentShape(Rectangle())
        .onTapGesture { isFocused = true }
    }

    private func errorLine(_ error: InviteCodeError) -> some View {
        HStack(spacing: DuriseoBoard.Couple.metaGap) {
            DuriseoIcon.errorCircle.image.resizable().frame(width: DuriseoBoard.Couple.metaIcon, height: DuriseoBoard.Couple.metaIcon)
            Text(Self.message(for: error))
                .duriseoTextStyle(.errorLine)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(DuriseoColor.danger600)
        .padding(.top, -DuriseoSpacing.space1)
        .accessibilityElement(children: .combine)
        .onAppear { AccessibilityNotification.Announcement(Self.message(for: error)).post() }
    }

    /// PRD FR-COUPLE-02 "초대코드 오류 문구" 6줄
    static func message(for error: InviteCodeError) -> String {
        switch error {
        case .notFound: String(localized: "invite.enter.error.notFound", bundle: .module)
        case .expired: String(localized: "invite.enter.error.expired", bundle: .module)
        case .used: String(localized: "invite.enter.error.used", bundle: .module)
        case .own: String(localized: "invite.enter.error.self", bundle: .module)
        case .unavailable: String(localized: "invite.enter.error.unavailable", bundle: .module)
        case .rateLimited(let minutes): String(localized: "invite.enter.error.rateLimited \(minutes)", bundle: .module)
        }
    }
}

#Preview("초대코드 입력") {
    InviteEnterScreen(state: InviteEnterState()) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("초대코드 입력 6자리") {
    InviteEnterScreen(state: InviteEnterState(code: "K7Q29X")) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("초대코드 입력 오류") {
    InviteEnterScreen(state: InviteEnterState(code: "K7Q29X", error: .notFound)) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("초대코드 입력 제한") {
    InviteEnterScreen(state: InviteEnterState(code: "K7Q29X", error: .rateLimited(minutes: 12))) { _ in }.onAppear { DuriseoFonts.register() }
}
