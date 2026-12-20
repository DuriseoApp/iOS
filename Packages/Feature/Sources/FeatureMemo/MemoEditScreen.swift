import CoreDesignSystem
import Domain
import SwiftUI

/// SCR-MEMO-04 메모 작성·수정 (`AddEvent.dc.html` 메모 종류). 탭이 없는 화면이라 스낵바는 위에서 40 (D-126)
struct MemoEditScreen: View {
    let state: MemoEditState
    let send: (MemoEditIntent) -> Void

    private typealias Board = DuriseoBoard.EventEdit

    var body: some View {
        VStack(spacing: 0) {
            appBar
            ScrollView {
                VStack(alignment: .leading, spacing: Board.sectionGap) {
                    titleField
                    bodyField
                    if state.showsNotify { notifyCard }
                }
                .padding(Board.bodyPadding)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(DuriseoColor.surface0.ignoresSafeArea())
        .duriseoOverlays(dialog: nil, isLoading: state.isLoading, snackbar: state.snackbar?.text, onDialogCancel: {}, onDialogConfirm: {})
        .snackbarAutoDismiss(state.snackbar) { send(.snackbarDismissed) }
    }

    // MARK: 앱바

    private var appBar: some View {
        ZStack {
            Text(state.isEdit ? "memo.edit.title.edit" : "memo.edit.title.new", bundle: .module)
                .duriseoTextStyle(.titleMedium)
                .foregroundStyle(DuriseoColor.ink900)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 0) {
                MemoIconButton(icon: .close, label: "memo.edit.close") { send(.tapClose) }
                Spacer()
                Button { send(.tapSave) } label: {
                    Text("memo.edit.save", bundle: .module)
                        .duriseoTextStyle(.appBarAction)
                        .foregroundStyle(state.canSave ? DuriseoColor.brand700 : DuriseoColor.ink300)
                        .padding(.horizontal, DuriseoBoard.EventDetail.textButtonPadding)
                        .frame(height: DuriseoBoard.iconButton)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!state.canSave)
            }
        }
        .padding(.horizontal, DuriseoBoard.EventDetail.appBarPadding)
        .frame(height: DuriseoSize.appBar)
    }

    // MARK: 입력

    private var titleField: some View {
        VStack(alignment: .leading, spacing: Board.labelGap) {
            Text("memo.edit.titleLabel", bundle: .module)
                .duriseoTextStyle(.label)
                .foregroundStyle(DuriseoColor.ink600)
            TextField(text: Binding(get: { state.title }, set: { send(.titleChanged($0)) }), prompt: Text("memo.edit.titlePlaceholder", bundle: .module)) {
                Text("memo.edit.titleLabel", bundle: .module)
            }
            .duriseoTextStyle(.titleInput)
            .foregroundStyle(DuriseoColor.ink900)
            .padding(.horizontal, Board.inputPadding)
            .frame(height: Board.inputHeight)
            .overlay(RoundedRectangle(cornerRadius: Board.inputRadius, style: .continuous).strokeBorder(DuriseoColor.line300, lineWidth: 1))
            .accessibilityLabel(Text("memo.edit.titleLabel", bundle: .module))
        }
    }

    private var bodyField: some View {
        VStack(alignment: .leading, spacing: Board.labelGap) {
            Text("memo.edit.bodyLabel", bundle: .module)
                .duriseoTextStyle(.label)
                .foregroundStyle(DuriseoColor.ink600)
            TextField(text: Binding(get: { state.body }, set: { send(.bodyChanged($0)) }), prompt: Text("memo.edit.bodyPlaceholder", bundle: .module), axis: .vertical) {
                Text("memo.edit.bodyLabel", bundle: .module)
            }
            .lineLimit(2...)
            .duriseoTextStyle(.eventMemo)
            .foregroundStyle(DuriseoColor.ink900)
            .padding(Board.memoPadding)
            .frame(minHeight: Board.memoMinHeight, alignment: .topLeading)
            .overlay(RoundedRectangle(cornerRadius: Board.inputRadius, style: .continuous).strokeBorder(DuriseoColor.line300, lineWidth: 1))
            .accessibilityLabel(Text("memo.edit.bodyLabel", bundle: .module))
        }
    }

    /// "상대에게 알림 보내기" (FR-NOTI-04). 커플 공간의 새 메모만
    private var notifyCard: some View {
        HStack(spacing: Board.notifyGap) {
            VStack(alignment: .leading, spacing: Board.notifyTextGap) {
                Text("memo.edit.notify", bundle: .module)
                    .duriseoTextStyle(.actionText)
                    .foregroundStyle(DuriseoColor.ink900)
                Text("memo.edit.notifyDescription", bundle: .module)
                    .duriseoTextStyle(.footnote)
                    .foregroundStyle(DuriseoColor.ink600)
            }
            Spacer(minLength: 0)
            Toggle(isOn: Binding(get: { state.notifyPartner }, set: { send(.notifyChanged($0)) })) {
                Text("memo.edit.notify", bundle: .module)
            }
            .labelsHidden()
            .tint(DuriseoColor.brand500)
        }
        .padding(Board.notifyPadding)
        .overlay(RoundedRectangle(cornerRadius: Board.notifyRadius, style: .continuous).strokeBorder(DuriseoColor.line100, lineWidth: 1))
    }
}

// MARK: - Preview

private func editState(_ mode: MemoEditMode, couple: Bool = true, title: String = "", body: String = "") -> MemoEditState {
    var state = MemoEditState(mode: mode)
    state.isCouple = couple
    if case .new = mode {
        state.title = title
        state.body = body
    }
    return state
}

#Preview("메모 새로 추가") { MemoEditScreen(state: editState(.new)) { _ in }.onAppear { DuriseoFonts.register() } }
#Preview("메모 수정") { MemoEditScreen(state: editState(.edit(MemoEditTarget(id: "m1", title: "선물 아이디어", body: "향수 같이 시향해보기, 지난번에 본 머플러")))) { _ in }.onAppear { DuriseoFonts.register() } }
#Preview("메모 새로 추가 개인 공간") { MemoEditScreen(state: editState(.new, couple: false, title: "주말에 살 것")) { _ in }.onAppear { DuriseoFonts.register() } }
