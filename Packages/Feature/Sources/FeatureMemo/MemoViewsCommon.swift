import CoreDesignSystem
import Domain
import SwiftUI

private typealias Board = DuriseoBoard.MemoList

/// 핀 카드 (`Memo.dc.html`·`PinnedAll.dc.html`): `brand-50` 면, 작성자 아바타·닉네임·작성일, 핀(·별) 버튼, 제목, 미리보기 2줄
struct MemoPinCard: View {
    let memo: Memo
    let author: MemoAuthor
    let authorName: String
    var authorPhoto: ProfilePhotoKey?
    let dateText: String
    /// 고정 메모 전체(SCR-MEMO-02)에는 별 버튼이 없다
    var showsFavorite = true
    let onTap: () -> Void
    let onTogglePin: () -> Void
    var onToggleFavorite: () -> Void = {}

    @Environment(\.personColors) private var personColors

    var body: some View {
        VStack(alignment: .leading, spacing: Board.cardGap) {
            HStack(spacing: 0) {
                HStack(spacing: Board.avatarGap) {
                    DuriseoAvatar(
                        letter: String(localized: author == .me ? "memo.author.me" : "memo.author.partner", bundle: .module),
                        color: author == .me ? personColors.me : personColors.partner,
                        size: Board.avatar,
                        fontSize: Board.avatarFont,
                        photo: authorPhoto
                    )
                    Text(String(localized: "memo.meta \(authorName) \(dateText)", bundle: .module))
                        .duriseoTextStyle(.divider)
                        .foregroundStyle(DuriseoColor.ink600)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                MemoToggleButtons(memo: memo, showsFavorite: showsFavorite, onTogglePin: onTogglePin, onToggleFavorite: onToggleFavorite)
            }
            Button(action: onTap) {
                VStack(alignment: .leading, spacing: Board.cardTextGap) {
                    Text(MemoRules.displayTitle(of: memo))
                        .duriseoTextStyle(.memoCardTitle)
                        .foregroundStyle(DuriseoColor.ink900)
                        .lineLimit(1)
                    let preview = MemoRules.preview(of: memo)
                    if !preview.isEmpty {
                        Text(preview)
                            .duriseoTextStyle(.memoPreview)
                            .foregroundStyle(DuriseoColor.ink700)
                            .lineLimit(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.trailing, Board.cardTextTrailing)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint(Text(String(localized: "memo.meta \(authorName) \(dateText)", bundle: .module)))
        }
        .padding(Board.cardPadding)
        .background(RoundedRectangle(cornerRadius: Board.cardRadius, style: .continuous).fill(DuriseoColor.brand50))
    }
}

/// 메모 행 (`Memo.dc.html` 일반 목록): 제목·미리보기 한 줄씩, 사람 색 점 + 닉네임 · 작성일, 핀·별 버튼
struct MemoRow: View {
    let memo: Memo
    let author: MemoAuthor
    let authorName: String
    let dateText: String
    let onTap: () -> Void
    let onTogglePin: () -> Void
    let onToggleFavorite: () -> Void

    @Environment(\.personColors) private var personColors

    var body: some View {
        HStack(spacing: Board.rowGap) {
            Button(action: onTap) {
                VStack(alignment: .leading, spacing: Board.rowTextGap) {
                    Text(MemoRules.displayTitle(of: memo))
                        .duriseoTextStyle(.titleSmall)
                        .foregroundStyle(DuriseoColor.ink900)
                        .lineLimit(1)
                    let preview = MemoRules.preview(of: memo)
                    if !preview.isEmpty {
                        Text(preview)
                            .duriseoTextStyle(.bodySmall)
                            .foregroundStyle(DuriseoColor.ink600)
                            .lineLimit(1)
                    }
                    HStack(spacing: Board.metaGap) {
                        Circle()
                            .fill((author == .me ? personColors.me : personColors.partner).color)
                            .frame(width: Board.dot, height: Board.dot)
                            .accessibilityHidden(true)
                        Text(String(localized: "memo.meta \(authorName) \(dateText)", bundle: .module))
                            .duriseoTextStyle(.divider)
                            .foregroundStyle(DuriseoColor.ink500)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            MemoToggleButtons(memo: memo, showsFavorite: true, onTogglePin: onTogglePin, onToggleFavorite: onToggleFavorite)
        }
        .padding(.vertical, Board.rowVertical)
        .overlay(alignment: .bottom) { Rectangle().fill(DuriseoColor.line100).frame(height: 1) }
    }
}

/// 핀·별 버튼 (44, 아이콘 20). 켜진 핀은 `brand-500` 채움, 켜진 별은 `favorite-600` 채움, 꺼지면 `ink-400` 선 (design-system "아이콘")
struct MemoToggleButtons: View {
    let memo: Memo
    let showsFavorite: Bool
    /// 목록·카드 44×44, 상세 앱바 44×48
    var buttonSize = CGSize(width: Board.toggleButton, height: Board.toggleButton)
    /// 꺼진 색: 목록 `ink-400`, 상세 앱바 `ink-600` (보드)
    var offColor: Color = DuriseoColor.ink400
    let onTogglePin: () -> Void
    let onToggleFavorite: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            toggle(
                icon: memo.isPinned ? .pinFill : .pin,
                color: memo.isPinned ? DuriseoColor.brand500 : offColor,
                label: memo.isPinned ? "memo.pin.on" : "memo.pin.off",
                isOn: memo.isPinned,
                action: onTogglePin
            )
            if showsFavorite {
                toggle(
                    icon: memo.isFavorite ? .starFill : .star,
                    color: memo.isFavorite ? DuriseoColor.favorite600 : offColor,
                    label: memo.isFavorite ? "memo.favorite.on" : "memo.favorite.off",
                    isOn: memo.isFavorite,
                    action: onToggleFavorite
                )
            }
        }
    }

    private func toggle(icon: DuriseoIcon, color: Color, label: LocalizedStringKey, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            icon.image
                .resizable()
                .frame(width: Board.toggleIcon, height: Board.toggleIcon)
                .foregroundStyle(color)
                .frame(width: buttonSize.width, height: buttonSize.height)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label, bundle: .module))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// 앱바 아이콘 버튼 (48, 아이콘 24)
struct MemoIconButton: View {
    let icon: DuriseoIcon
    let label: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            icon.image
                .resizable()
                .frame(width: DuriseoSize.icon, height: DuriseoSize.icon)
                .foregroundStyle(DuriseoColor.ink900)
                .frame(width: DuriseoBoard.iconButton, height: DuriseoBoard.iconButton)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label, bundle: .module))
    }
}
