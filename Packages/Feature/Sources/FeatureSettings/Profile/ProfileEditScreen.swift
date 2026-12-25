import CoreDesignSystem
import Domain
import SwiftUI

/// SCR-SET-04 내 프로필 (`ProfileEdit.dc.html`). 탭이 없는 화면이라 스낵바는 위에서 40 (D-126)
struct ProfileEditScreen: View {
    let state: ProfileEditState
    let send: (ProfileEditIntent) -> Void

    private typealias Board = DuriseoBoard.ProfileEdit
    @Environment(\.personColors) private var personColors

    var body: some View {
        VStack(spacing: 0) {
            appBar
            ScrollView {
                if state.me != nil {
                    VStack(alignment: .leading, spacing: Board.sectionGap) {
                        avatarSection
                        nameField
                        previewSection
                        accountRow
                    }
                    .padding(Board.bodyPadding)
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(DuriseoColor.surface0.ignoresSafeArea())
        .overlay {
            if state.isSheetOpen {
                ProfilePhotoSheet(cameraAvailable: state.cameraAvailable, color: personColors.me, send: send)
            }
        }
        .animation(.easeOut(duration: 0.2), value: state.isSheetOpen)
        .duriseoOverlays(dialog: nil, isLoading: state.isLoading, snackbar: state.snackbar?.text, onDialogCancel: {}, onDialogConfirm: {})
    }

    // MARK: 앱바

    private var appBar: some View {
        ZStack {
            Text("profile.edit.title", bundle: .module)
                .duriseoTextStyle(.titleMedium)
                .foregroundStyle(DuriseoColor.ink900)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 0) {
                Button { send(.tapBack) } label: {
                    DuriseoIcon.back.image
                        .resizable()
                        .frame(width: DuriseoSize.icon, height: DuriseoSize.icon)
                        .foregroundStyle(DuriseoColor.ink900)
                        .frame(width: DuriseoBoard.iconButton, height: DuriseoBoard.iconButton)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("nav.back", bundle: .module))
                Spacer()
                Button { send(.tapSave) } label: {
                    Text("profile.edit.save", bundle: .module)
                        .duriseoTextStyle(.appBarAction)
                        .foregroundStyle(state.canSave ? DuriseoColor.brand700 : DuriseoColor.ink300)
                        .padding(.horizontal, Board.saveHorizontal)
                        .frame(height: DuriseoBoard.iconButton)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!state.canSave)
            }
        }
        .padding(.horizontal, Board.appBarPadding)
        .frame(height: DuriseoSize.appBar)
    }

    // MARK: 아바타

    private var avatarSection: some View {
        VStack(spacing: Board.avatarGap) {
            ZStack(alignment: .bottomTrailing) {
                DuriseoAvatar(
                    letter: String(localized: "profile.letter.me", bundle: .module),
                    color: personColors.me,
                    size: Board.avatar,
                    fontSize: Board.avatarFont,
                    photo: state.shownPhoto,
                    preview: state.pickedPhoto?.preview,
                    label: Text(state.hasPhoto ? "profile.edit.avatar.photo" : "profile.edit.avatar.default", bundle: .module)
                )
                // 카메라 버튼은 [사진 변경]처럼 사진 시트를 연다 (D-149)
                Button { send(.tapPhoto) } label: {
                    DuriseoIcon.camera.image
                        .resizable()
                        .frame(width: Board.cameraIcon, height: Board.cameraIcon)
                        .foregroundStyle(DuriseoColor.ink900)
                        .frame(width: Board.cameraButton, height: Board.cameraButton)
                        .background(Circle().fill(DuriseoColor.surface0))
                        .overlay(Circle().strokeBorder(DuriseoColor.line200, lineWidth: 1))
                        .duriseoShadow(.sm)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .offset(x: Board.cameraOffset, y: Board.cameraOffset)
                .accessibilityLabel(Text("profile.edit.changeButton", bundle: .module))
            }
            Button { send(.tapPhoto) } label: {
                Text("profile.edit.change", bundle: .module)
                    .duriseoTextStyle(.smallButton)
                    .foregroundStyle(DuriseoColor.brand700)
                    .padding(.horizontal, Board.changeHorizontal)
                    .frame(height: Board.changeHeight)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: 이름

    private var nameField: some View {
        VStack(alignment: .leading, spacing: Board.labelGap) {
            HStack {
                Text("profile.edit.name", bundle: .module)
                    .duriseoTextStyle(.label)
                    .foregroundStyle(DuriseoColor.ink600)
                Spacer()
                Text(countText)
                    .duriseoTextStyle(.caption)
                    .foregroundStyle(DuriseoColor.ink500)
                    .accessibilityHidden(true)
            }
            TextField(text: Binding(get: { state.name }, set: { send(.nameChanged($0)) })) {
                Text("profile.edit.name", bundle: .module)
            }
            .duriseoTextStyle(.bodyLarge)
            .foregroundStyle(DuriseoColor.ink900)
            .submitLabel(.done)
            .padding(.horizontal, Board.inputPadding)
            .frame(height: Board.inputHeight)
            .background(RoundedRectangle(cornerRadius: Board.inputRadius, style: .continuous).fill(DuriseoColor.surface0))
            .overlay(
                RoundedRectangle(cornerRadius: Board.inputRadius, style: .continuous)
                    .strokeBorder(state.isNameError ? DuriseoColor.danger600 : DuriseoColor.line300, lineWidth: state.isNameError ? Board.inputErrorBorder : 1)
            )
            .accessibilityLabel(Text("profile.edit.name", bundle: .module))
            .accessibilityValue(Text(verbatim: state.name + ", " + countText))
            .accessibilityHint(Text(state.isNameError ? "profile.edit.nameError" : "profile.edit.help", bundle: .module))
            Text(state.isNameError ? "profile.edit.nameError" : "profile.edit.help", bundle: .module)
                .duriseoTextStyle(.profileHelp)
                .foregroundStyle(state.isNameError ? DuriseoColor.danger600 : DuriseoColor.ink600)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
        }
    }

    /// "N / 10"
    private var countText: String {
        String(localized: "profile.edit.count \(String(state.nameLength)) \(String(ProfileRules.nameMax))", bundle: .module)
    }

    // MARK: 상대에게 이렇게 보여요

    private var previewSection: some View {
        VStack(alignment: .leading, spacing: Board.previewGap) {
            Text("profile.edit.preview.title", bundle: .module)
                .duriseoTextStyle(.tag)
                .foregroundStyle(DuriseoColor.ink600)
            HStack(spacing: Board.previewGap) {
                DuriseoAvatar(
                    letter: String(localized: "profile.letter.me", bundle: .module),
                    color: personColors.me,
                    size: Board.previewAvatar,
                    fontSize: Board.previewAvatarFont,
                    photo: state.shownPhoto,
                    preview: state.pickedPhoto?.preview
                )
                VStack(alignment: .leading, spacing: Board.previewTextGap) {
                    Text(state.previewName.isEmpty ? String(localized: "profile.edit.preview.emptyName", bundle: .module) : state.previewName)
                        .duriseoTextStyle(.titleSmall)
                        .foregroundStyle(DuriseoColor.ink900)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Text("profile.edit.preview.sub", bundle: .module)
                        .duriseoTextStyle(DuriseoTextStyle.profileHelp)
                        .foregroundStyle(DuriseoColor.ink600)
                }
                Spacer(minLength: 0)
            }
            .padding(Board.previewCardPadding)
            .background(RoundedRectangle(cornerRadius: Board.previewCardRadius, style: .continuous).fill(DuriseoColor.surface0))
        }
        .padding(Board.previewPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Board.previewRadius, style: .continuous).fill(DuriseoColor.surface100))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("profile.edit.preview.label", bundle: .module))
    }

    // MARK: 로그인 계정 (D-148)

    @ViewBuilder
    private var accountRow: some View {
        if let label = state.accountLabel {
            HStack {
                Text("profile.edit.account", bundle: .module)
                    .duriseoTextStyle(.footnote)
                    .foregroundStyle(DuriseoColor.ink600)
                Spacer()
                Text(Self.accountText(label))
                    .duriseoTextStyle(.label)
                    .foregroundStyle(DuriseoColor.ink900)
            }
            .padding(Board.accountPadding)
            .accessibilityElement(children: .combine)
        }
    }

    static func accountText(_ label: ProfileRules.AccountLabel) -> String {
        switch label {
        case .guest: String(localized: "profile.edit.account.guest", bundle: .module)
        case .google: String(localized: "settings.account.google", bundle: .module)
        case .kakao: String(localized: "settings.account.kakao", bundle: .module)
        case .both: String(localized: "profile.edit.account.both", bundle: .module)
        }
    }
}

/// 사진 시트 (`ProfileEdit.dc.html` 79~96행, `SCR-SET-04--photo-sheet.png`)
struct ProfilePhotoSheet: View {
    let cameraAvailable: Bool
    let color: TokenColor
    let send: (ProfileEditIntent) -> Void

    private typealias Board = DuriseoBoard.ProfileEdit

    var body: some View {
        DuriseoBottomSheet(spacing: 0, padding: Board.sheetPadding, onDismiss: { send(.dismissSheet) }) {
            VStack(alignment: .leading, spacing: 0) {
                Text("profile.sheet.title", bundle: .module)
                    .duriseoTextStyle(.titleMedium)
                    .foregroundStyle(DuriseoColor.ink900)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, Board.sheetTitleTop)
                    .padding(.bottom, Board.sheetTitleBottom)
                row("profile.sheet.album", intent: .tapAlbum) { icon(.album) }
                if cameraAvailable {
                    row("profile.sheet.camera", intent: .tapCamera) { icon(.camera) }
                }
                row("profile.sheet.default", intent: .tapDefaultImage) {
                    DuriseoAvatar(letter: String(localized: "profile.letter.me", bundle: .module), color: color, size: Board.sheetIcon, fontSize: Board.sheetAvatarFont)
                }
                Button { send(.dismissSheet) } label: {
                    Text("profile.sheet.cancel", bundle: .module)
                        .duriseoTextStyle(.actionText)
                        .foregroundStyle(DuriseoColor.ink900)
                        .frame(maxWidth: .infinity)
                        .frame(height: Board.sheetCancelHeight)
                        .background(RoundedRectangle(cornerRadius: Board.sheetCancelRadius, style: .continuous).fill(DuriseoColor.surface0))
                        .overlay(RoundedRectangle(cornerRadius: Board.sheetCancelRadius, style: .continuous).strokeBorder(DuriseoColor.line200, lineWidth: 1))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.top, Board.sheetCancelTop)
            }
        }
    }

    private func icon(_ icon: DuriseoIcon) -> some View {
        icon.image
            .resizable()
            .frame(width: Board.sheetIcon, height: Board.sheetIcon)
            .foregroundStyle(DuriseoColor.ink900)
    }

    private func row(_ title: LocalizedStringKey, intent: ProfileEditIntent, @ViewBuilder leading: () -> some View) -> some View {
        Button { send(intent) } label: {
            HStack(spacing: Board.sheetRowGap) {
                leading().accessibilityHidden(true)
                Text(title, bundle: .module)
                    .duriseoTextStyle(.menuRow)
                    .foregroundStyle(DuriseoColor.ink900)
                Spacer(minLength: 0)
            }
            .frame(height: Board.sheetRowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Preview

private enum ProfileEditPreviewData {
    static func me(nickname: String = "주코", guest: Bool = false, providers: [SocialProvider] = [.google]) -> Me {
        Me(id: "u1", accountType: guest ? .guest : .member, nickname: nickname, timeZone: "Asia/Seoul", providers: guest ? [] : providers, hasProfileImage: false, profileImageVersion: nil, createdAt: .distantPast,
           space: MeSpace(id: "s1", type: .personal, myColor: "pick-orange", partner: nil, togetherColor: nil, startDate: nil, linkedAt: nil, importPending: false, importCounts: nil))
    }
}

#Preview("SCR-SET-04 기본") {
    ProfileEditScreen(state: ProfileEditState(me: ProfileEditPreviewData.me()), send: { _ in }).onAppear { DuriseoFonts.register() }
}

#Preview("SCR-SET-04 이름 비움") {
    ProfileEditScreen(state: ProfileEditState(me: ProfileEditPreviewData.me(), editedName: "  "), send: { _ in }).onAppear { DuriseoFonts.register() }
}

#Preview("SCR-SET-04 사진 시트") {
    ProfileEditScreen(state: ProfileEditState(me: ProfileEditPreviewData.me(), isSheetOpen: true), send: { _ in }).onAppear { DuriseoFonts.register() }
}

#Preview("SCR-SET-04 사진 오류") {
    ProfileEditScreen(state: ProfileEditState(me: ProfileEditPreviewData.me(), snackbar: SnackbarMessage(String(localized: "profile.photo.tooLarge", bundle: .module))), send: { _ in }).onAppear { DuriseoFonts.register() }
}

#Preview("SCR-SET-04 게스트") {
    ProfileEditScreen(state: ProfileEditState(me: ProfileEditPreviewData.me(guest: true)), send: { _ in }).onAppear { DuriseoFonts.register() }
}

#Preview("SCR-SET-04 Google · 카카오") {
    ProfileEditScreen(state: ProfileEditState(me: ProfileEditPreviewData.me(providers: [.google, .kakao])), send: { _ in }).onAppear { DuriseoFonts.register() }
}
