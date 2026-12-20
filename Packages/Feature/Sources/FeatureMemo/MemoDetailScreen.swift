import CoreDesignSystem
import Domain
import SwiftUI

/// SCR-MEMO-03 메모 상세 (`MemoDetail.dc.html`). 탭이 없는 화면이라 스낵바는 위에서 40 (D-126)
struct MemoDetailScreen: View {
    let state: MemoDetailState
    let send: (MemoDetailIntent) -> Void

    @Environment(\.personColors) private var personColors
    private typealias Board = DuriseoBoard.MemoDetail

    var body: some View {
        VStack(spacing: 0) {
            appBar
            if let memo = state.memo {
                ScrollView {
                    content(memo)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(Board.bodyPadding)
                }
                if state.isMine {
                    deleteBar
                }
            } else {
                Spacer()
            }
        }
        .background(DuriseoColor.surface0.ignoresSafeArea())
        .duriseoOverlays(
            dialog: state.isDeleteDialogOpen ? Self.deleteDialog : nil,
            isLoading: state.isLoading,
            snackbar: state.snackbar?.text,
            onDialogCancel: { send(.cancelDelete) },
            onDialogConfirm: { send(.confirmDelete) }
        )
        .snackbarAutoDismiss(state.snackbar) { send(.snackbarDismissed) }
    }

    /// 삭제 확인 (SCREENS SCR-MEMO-03 "다이얼로그")
    static var deleteDialog: DuriseoDialogContent {
        DuriseoDialogContent(
            title: String(localized: "memo.delete.title", bundle: .module),
            message: String(localized: "memo.delete.body", bundle: .module),
            confirmTitle: String(localized: "memo.delete.confirm", bundle: .module),
            role: .destructive
        )
    }

    // MARK: 앱바

    private var appBar: some View {
        HStack(spacing: 0) {
            MemoIconButton(icon: .back, label: "memo.back") { send(.tapBack) }
            Spacer()
            if let memo = state.memo {
                MemoToggleButtons(
                    memo: memo,
                    showsFavorite: true,
                    buttonSize: CGSize(width: Board.toggleWidth, height: Board.toggleHeight),
                    offColor: DuriseoColor.ink600,
                    onTogglePin: { send(.togglePin) },
                    onToggleFavorite: { send(.toggleFavorite) }
                )
                if state.isMine {
                    Button { send(.tapEdit) } label: {
                        Text("memo.detail.edit", bundle: .module)
                            .duriseoTextStyle(.appBarAction)
                            .foregroundStyle(DuriseoColor.brand700)
                            .padding(Board.editPadding)
                            .frame(height: Board.toggleHeight)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, DuriseoBoard.EventDetail.appBarPadding)
        .frame(height: DuriseoSize.appBar)
    }

    // MARK: 본문

    private func content(_ memo: Memo) -> some View {
        VStack(alignment: .leading, spacing: Board.sectionGap) {
            VStack(alignment: .leading, spacing: Board.titleGap) {
                // 제목이 없으면 제목 줄을 그리지 않는다 (목록의 본문 첫 줄 D-131은 목록·카드용)
                if let title = memo.title, !title.isEmpty {
                    Text(title)
                        .duriseoTextStyle(.memoDetailTitle)
                        .foregroundStyle(DuriseoColor.ink900)
                        .accessibilityAddTraits(.isHeader)
                }
                HStack(spacing: Board.metaGap) {
                    Circle()
                        .fill((state.author == .me ? personColors.me : personColors.partner).color)
                        .frame(width: Board.dot, height: Board.dot)
                        .accessibilityHidden(true)
                    Text(String(localized: "memo.detail.author \(state.authorName) \(state.dateText)", bundle: .module))
                        .duriseoTextStyle(.footnote)
                        .foregroundStyle(DuriseoColor.ink600)
                }
            }
            if let body = memo.body {
                Text(body)
                    .duriseoTextStyle(.memoDetailBody)
                    .foregroundStyle(DuriseoColor.ink900)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, Board.bodyTop)
                    .overlay(alignment: .top) { Rectangle().fill(DuriseoColor.line100).frame(height: 1) }
            }
            if !state.isMine, state.me != nil {
                Text("memo.detail.readOnly", bundle: .module)
                    .duriseoTextStyle(.memoNote)
                    .foregroundStyle(DuriseoColor.ink600)
            }
        }
    }

    // MARK: 삭제

    private var deleteBar: some View {
        Button { send(.tapDelete) } label: {
            Text("memo.detail.delete", bundle: .module)
                .duriseoTextStyle(.actionText)
                .foregroundStyle(DuriseoColor.danger700)
                .frame(maxWidth: .infinity)
                .frame(height: DuriseoBoard.EventDetail.deleteHeight)
                .overlay(RoundedRectangle(cornerRadius: DuriseoBoard.EventDetail.deleteRadius, style: .continuous).strokeBorder(DuriseoColor.line200, lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(DuriseoBoard.EventDetail.deleteBarPadding)
        .overlay(alignment: .top) { Rectangle().fill(DuriseoColor.line100).frame(height: 1) }
    }
}

// MARK: - Preview

private func detailState(_ memo: Memo?, dialog: Bool = false) -> MemoDetailState {
    var state = MemoDetailState(id: memo?.id ?? "m", now: MemoSample.now, timeZone: MemoSample.seoul)
    state.me = MemoSample.me()
    state.memo = memo
    state.isDeleteDialogOpen = dialog
    return state
}

#Preview("메모 상세") { MemoDetailScreen(state: detailState(MemoSample.memo("m1", "선물 아이디어", "향수 같이 시향해보기, 지난번에 본 머플러\n생일 전 주말에 같이 보러 가기", by: "me", hoursAgo: 20, favorite: true))) { _ in }.modifier(MemoPreviewColors()) }
#Preview("메모 상세 상대") { MemoDetailScreen(state: detailState(MemoSample.memo("p1", "장보기", "우유, 계란, 두부, 대파, 사과", hoursAgo: 6.3, pinned: true))) { _ in }.modifier(MemoPreviewColors()) }
#Preview("메모 상세 제목 없음") { MemoDetailScreen(state: detailState(MemoSample.memo("m3", nil, "부모님 생신 선물 같이 고르기\n생신 전 주말에 같이 보러 가자", by: "me", hoursAgo: 7 * 24))) { _ in }.modifier(MemoPreviewColors()) }
#Preview("메모 삭제 확인") { MemoDetailScreen(state: detailState(MemoSample.memo("m1", "선물 아이디어", "향수 같이 시향해보기", by: "me", hoursAgo: 20), dialog: true)) { _ in }.modifier(MemoPreviewColors()) }
