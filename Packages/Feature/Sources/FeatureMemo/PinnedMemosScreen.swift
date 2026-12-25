import CoreDesignSystem
import Domain
import SwiftUI

/// SCR-MEMO-02 고정 메모 전체 (`PinnedAll.dc.html`). 탭이 없는 화면이라 스낵바는 위에서 40 (D-126)
struct PinnedMemosScreen: View {
    let state: PinnedMemosState
    let send: (PinnedMemosIntent) -> Void
    var refresh: () async -> Void = {}

    private typealias Board = DuriseoBoard.MemoList

    var body: some View {
        VStack(spacing: 0) {
            DuriseoAppBar(title: String(localized: "memo.pinned.title \(String(state.pinned.count))", bundle: .module), style: .backCenteredTitle) {
                send(.tapBack)
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Board.pinnedGap) {
                    Text("memo.pinned.description", bundle: .module)
                        .duriseoTextStyle(.footnote)
                        .foregroundStyle(DuriseoColor.ink600)
                        .padding(.bottom, Board.pinnedGuideBottom)
                    ForEach(state.pinned) { memo in
                        MemoPinCard(
                            memo: memo,
                            author: state.author(of: memo),
                            authorName: state.authorName(of: memo),
                            authorPhoto: state.authorPhoto(of: memo),
                            dateText: state.dateText(of: memo),
                            showsFavorite: false,
                            onTap: { send(.tapMemo(memo)) },
                            onTogglePin: { send(.unpin(memo)) }
                        )
                    }
                    if state.isEmpty {
                        Text("memo.pinned.empty", bundle: .module)
                            .duriseoTextStyle(.memoPreview)
                            .foregroundStyle(DuriseoColor.ink600)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, Board.emptyVertical)
                    }
                }
                .padding(Board.pinnedBodyPadding)
            }
            .refreshable { await refresh() }
        }
        .background(DuriseoColor.surface0.ignoresSafeArea())
        .duriseoOverlays(dialog: nil, isLoading: false, snackbar: state.snackbar?.text, onDialogCancel: {}, onDialogConfirm: {})
        .snackbarAutoDismiss(state.snackbar) { send(.snackbarDismissed) }
    }
}

// MARK: - Preview

private func pinnedState(_ pinned: [Memo]) -> PinnedMemosState {
    var state = PinnedMemosState(now: MemoSample.now, timeZone: MemoSample.seoul)
    state.me = MemoSample.me()
    state.pinned = pinned
    state.loaded = true
    return state
}

#Preview("고정 메모 전체") { PinnedMemosScreen(state: pinnedState(MemoSample.pinned)) { _ in }.modifier(MemoPreviewColors()) }
#Preview("고정 메모 없음") { PinnedMemosScreen(state: pinnedState([])) { _ in }.modifier(MemoPreviewColors()) }
