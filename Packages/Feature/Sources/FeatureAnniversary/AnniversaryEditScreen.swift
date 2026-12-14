import CoreDesignSystem
import Domain
import SwiftUI

/// SCR-ANNIV-02 직접 기념일 작성·수정 (`AnniversaryEdit.dc.html`). 탭이 없는 화면이라 스낵바는 위에서 40
struct AnniversaryEditScreen: View {
    let state: AnniversaryEditState
    let send: (AnniversaryEditIntent) -> Void

    private typealias Board = DuriseoBoard.AnniversaryEdit

    var body: some View {
        VStack(spacing: 0) {
            appBar
            ScrollView {
                VStack(alignment: .leading, spacing: Board.sectionGap) {
                    nameField
                    box
                    Text(state.isCouple ? "anniversary.edit.guide.couple" : "anniversary.edit.guide.solo", bundle: .module)
                        .duriseoTextStyle(.note)
                        .foregroundStyle(DuriseoColor.ink600)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(Board.bodyPadding)
            }
            .scrollDismissesKeyboard(.interactively)
            if state.isEdit {
                deleteButton
            }
        }
        .background(DuriseoColor.surface0.ignoresSafeArea())
        .overlay {
            if state.isDatePickerOpen {
                StartDatePickerSheet(
                    selected: state.date,
                    today: state.today,
                    kind: .eventDate(title: String(localized: "anniversary.edit.date", bundle: .module)),
                    onSave: { send(.dateConfirmed($0)) },
                    onDismiss: { send(.dismissDatePicker) }
                )
            }
        }
        .duriseoOverlays(
            dialog: state.isDeleteDialogOpen ? Self.deleteDialog(name: state.target?.name ?? state.name) : nil,
            isLoading: state.isLoading,
            snackbar: state.snackbar?.text,
            onDialogCancel: { send(.cancelDelete) },
            onDialogConfirm: { send(.confirmDelete) }
        )
        .snackbarAutoDismiss(state.snackbar) { send(.snackbarDismissed) }
    }

    /// 삭제 확인 (SCREENS SCR-ANNIV-02). 조사는 "이(가)" (D-161)
    static func deleteDialog(name: String) -> DuriseoDialogContent {
        DuriseoDialogContent(
            title: String(localized: "anniversary.delete.title", bundle: .module),
            message: String(localized: "anniversary.delete.body \(name)", bundle: .module),
            confirmTitle: String(localized: "anniversary.delete.confirm", bundle: .module),
            role: .destructive
        )
    }

    // MARK: 앱바

    private var appBar: some View {
        ZStack {
            Text(state.isEdit ? "anniversary.edit.title.edit" : "anniversary.edit.title.new", bundle: .module)
                .duriseoTextStyle(.titleMedium)
                .foregroundStyle(DuriseoColor.ink900)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 0) {
                Button { send(.tapClose) } label: {
                    DuriseoIcon.close.image
                        .resizable()
                        .frame(width: DuriseoSize.icon, height: DuriseoSize.icon)
                        .foregroundStyle(DuriseoColor.ink900)
                        .frame(width: DuriseoBoard.iconButton, height: DuriseoBoard.iconButton)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("anniversary.edit.close", bundle: .module))
                Spacer()
                Button { send(.tapSave) } label: {
                    Text("anniversary.edit.save", bundle: .module)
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

    // MARK: 이름

    private var nameField: some View {
        VStack(alignment: .leading, spacing: Board.labelGap) {
            HStack {
                Text("anniversary.edit.name", bundle: .module)
                    .duriseoTextStyle(.label)
                    .foregroundStyle(DuriseoColor.ink600)
                Spacer()
                // 글자 수 "N / 30" (D-122, 보드 그대로)
                Text(countText)
                    .duriseoTextStyle(.caption)
                    .foregroundStyle(DuriseoColor.ink500)
                    .accessibilityHidden(true)
            }
            TextField(text: Binding(get: { state.name }, set: { send(.nameChanged($0)) }), prompt: Text("anniversary.edit.placeholder", bundle: .module)) {
                Text("anniversary.edit.name", bundle: .module)
            }
            .duriseoTextStyle(.bodyLarge)
            .foregroundStyle(DuriseoColor.ink900)
            .submitLabel(.done)
            .padding(.horizontal, Board.inputPadding)
            .frame(height: Board.inputHeight)
            .overlay(RoundedRectangle(cornerRadius: Board.inputRadius, style: .continuous).strokeBorder(DuriseoColor.line300, lineWidth: 1))
            .accessibilityLabel(Text("anniversary.edit.name", bundle: .module))
            .accessibilityValue(Text(verbatim: state.name + ", " + countText))
        }
    }

    /// "N / 30"
    private var countText: String {
        String(localized: "anniversary.edit.count \(String(state.nameLength)) \(String(AnniversaryRules.nameMax))", bundle: .module)
    }

    // MARK: 날짜·매년 반복

    private var box: some View {
        VStack(spacing: 0) {
            Button { send(.tapDate) } label: {
                HStack(spacing: Board.rowIconGap) {
                    rowLabel(.calendar, "anniversary.edit.date")
                    Spacer(minLength: Board.rowIconGap)
                    Text(AnniversaryListScreen.fullDate(state.date))
                        .duriseoTextStyle(DuriseoTextStyle.formRow.with(weight: 600))
                        .foregroundStyle(DuriseoColor.ink900)
                }
                .padding(.horizontal, Board.rowPadding)
                .frame(height: Board.rowHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            Rectangle().fill(DuriseoColor.line100).frame(height: 1)
            HStack(spacing: Board.rowIconGap) {
                rowLabel(.repeat, "anniversary.edit.yearly")
                Spacer(minLength: Board.rowIconGap)
                Toggle(isOn: Binding(get: { state.repeatsYearly }, set: { send(.yearlyChanged($0)) })) {
                    Text("anniversary.edit.yearly", bundle: .module)
                }
                .labelsHidden()
                .tint(DuriseoColor.brand500)
                .accessibilityLabel(Text("anniversary.edit.yearly", bundle: .module))
            }
            .padding(.horizontal, Board.rowPadding)
            .padding(.vertical, Board.yearlyVertical)
            .frame(minHeight: Board.rowHeight)
        }
        .overlay(RoundedRectangle(cornerRadius: Board.boxRadius, style: .continuous).strokeBorder(DuriseoColor.line100, lineWidth: 1))
    }

    private func rowLabel(_ icon: DuriseoIcon, _ title: LocalizedStringKey) -> some View {
        HStack(spacing: Board.rowIconGap) {
            icon.image
                .resizable()
                .frame(width: Board.rowIcon, height: Board.rowIcon)
                .accessibilityHidden(true)
            Text(title, bundle: .module)
                .duriseoTextStyle(.formRow)
        }
        .foregroundStyle(DuriseoColor.ink600)
    }

    // MARK: 삭제

    private var deleteButton: some View {
        Button { send(.tapDelete) } label: {
            Text("anniversary.edit.delete", bundle: .module)
                .duriseoTextStyle(.appBarAction)
                .foregroundStyle(DuriseoColor.danger700)
                .frame(maxWidth: .infinity)
                .frame(height: Board.deleteHeight)
                .background(RoundedRectangle(cornerRadius: Board.deleteRadius, style: .continuous).fill(DuriseoColor.surface0))
                .overlay(RoundedRectangle(cornerRadius: Board.deleteRadius, style: .continuous).strokeBorder(DuriseoColor.line200, lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, Board.bodyPadding.leading)
        .padding(.bottom, Board.bodyPadding.bottom)
    }
}

// MARK: - Preview

private struct AnniversaryEditPreview: View {
    let state: AnniversaryEditState
    var body: some View {
        AnniversaryEditScreen(state: state) { _ in }
            .onAppear { DuriseoFonts.register() }
    }
}

private enum AnniversaryEditSample {
    static let target = AnniversaryEditTarget(id: "a1", name: "처음 여행 간 날", date: LocalDate(year: 2026, month: 12, day: 5)!, repeatsYearly: true)

    static func state(edit: Bool = false, couple: Bool = true, name: String = "처음 여행 간 날", deleteOpen: Bool = false) -> AnniversaryEditState {
        var state = AnniversaryEditState(mode: edit ? .edit(target) : .new, today: AnniversarySample.today)
        state.isCouple = couple
        state.name = name
        if !edit { state.date = LocalDate(year: 2026, month: 12, day: 5)! }
        state.isDeleteDialogOpen = deleteOpen
        return state
    }
}

#Preview("기념일 추가") { AnniversaryEditPreview(state: AnniversaryEditSample.state()) }
#Preview("기념일 수정") { AnniversaryEditPreview(state: AnniversaryEditSample.state(edit: true)) }
#Preview("기념일 추가 개인 공간") { AnniversaryEditPreview(state: AnniversaryEditSample.state(couple: false, name: "엄마 생신")) }
#Preview("기념일 삭제 확인") { AnniversaryEditPreview(state: AnniversaryEditSample.state(edit: true, deleteOpen: true)) }
#Preview("기념일 저장 못 함 (이름 없음)") { AnniversaryEditPreview(state: AnniversaryEditSample.state(name: "  ")) }
