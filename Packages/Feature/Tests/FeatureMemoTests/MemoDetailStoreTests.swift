import CoreDesignSystem
import Domain
import Foundation
import Testing
@testable import FeatureMemo

private let seoul = TimeZone(identifier: "Asia/Seoul")!
/// 서울 2026-10-12 15:00
private let now = Date(timeIntervalSince1970: 1_791_784_800)

private func me() -> Me {
    Me(
        id: "me", accountType: .member, nickname: "주코", timeZone: "Asia/Seoul", providers: [.google], hasProfileImage: false, profileImageVersion: nil,
        createdAt: Date(timeIntervalSince1970: 0),
        space: MeSpace(
            id: "s", type: .couple, myColor: "pick-orange",
            partner: MePartner(id: "partner", nickname: "민지", color: "pick-blue", hasProfileImage: false, profileImageVersion: nil),
            togetherColor: "pick-purple", startDate: nil, linkedAt: nil, importPending: false, importCounts: nil
        )
    )
}

private func memo(_ id: String = "m1", by author: String = "me", pinned: Bool = false, favorite: Bool = false) -> Memo {
    let created = now.addingTimeInterval(-24 * 3600)
    return Memo(id: id, title: "선물", body: "향수", authorId: author, isPinned: pinned, pinnedAt: nil, isFavorite: favorite, createdAt: created, updatedAt: created)
}

private func apiError(_ code: String) -> DataError { .api(ApiError(code: code)) }

@MainActor
private func settle() async {
    for _ in 0..<20 { await Task.yield() }
}

@MainActor
private func make(_ memos: FakeMemoRepository) async -> MemoDetailStore {
    let store = MemoDetailStore(id: "m1", me: FakeMeRepository(me: me()), memos: memos, clock: FixedClock(now), timeZone: seoul)
    store.send(.appeared)
    await settle()
    await store.waitForTasks()
    return store
}

private func repository(_ memo: Memo?) -> FakeMemoRepository {
    let memos = FakeMemoRepository()
    if let memo { memos.emitDetail(memo.id, memo) }
    return memos
}

@MainActor
@Suite("메모 상세 (SCR-MEMO-03, FR-MEMO-03·05·06)")
struct MemoDetailStoreTests {
    @Test("FR-MEMO-03 AC1 내 메모는 수정·삭제할 수 있고 들어오면 상세를 다시 받는다")
    func mine() async {
        let memos = repository(memo())
        let store = await make(memos)
        #expect(store.state.isMine)
        #expect(store.state.authorName == "주코")
        #expect(store.state.dateText == "어제")
        #expect(memos.calls == ["detail m1"])
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapEdit)
        #expect(await effects.next() == .edit(MemoEditTarget(id: "m1", title: "선물", body: "향수")))
    }

    @Test("FR-MEMO-03 AC2 상대 메모는 수정·삭제가 없다")
    func partner() async {
        let store = await make(repository(memo(by: "partner")))
        #expect(!store.state.isMine)
        #expect(store.state.authorName == "민지")
        store.send(.tapDelete)
        #expect(!store.state.isDeleteDialogOpen)
    }

    @Test("FR-MEMO-05 FR-MEMO-06 상세에서 고정·즐겨찾기를 바꾼다")
    func togglePin() async {
        let memos = repository(memo(by: "partner", favorite: true))
        let store = await make(memos)
        store.send(.togglePin)
        await store.waitForTasks()
        store.send(.toggleFavorite)
        await store.waitForTasks()
        #expect(memos.calls.suffix(2) == ["pin m1 true", "favorite m1 false"])
    }

    @Test("NFR-OFF-02 오프라인이면 이 화면에 안내한다")
    func offline() async {
        let memos = repository(memo())
        memos.failWrites(with: .offline)
        let store = await make(memos)
        store.send(.togglePin)
        await store.waitForTasks()
        #expect(store.state.snackbar?.text == "인터넷 연결이 필요해요")
    }

    @Test("SCR-MEMO-03 삭제는 확인 뒤에만 하고 끝나면 닫는다")
    func deleteConfirm() async {
        let memos = repository(memo())
        let store = await make(memos)
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapDelete)
        #expect(store.state.isDeleteDialogOpen)
        store.send(.cancelDelete)
        #expect(!memos.calls.contains("delete m1"))
        store.send(.tapDelete)
        store.send(.confirmDelete)
        await store.waitForTasks()
        #expect(memos.calls.last == "delete m1")
        #expect(await effects.next() == .close(message: nil))
    }

    @Test("FR-MEMO-03 AC3 D-121 열 때 서버에 없으면 닫고 아래 화면에 공통 오류")
    func notFound() async {
        let memos = repository(memo())
        memos.failReads(with: apiError("NOT_FOUND"))
        let store = await make(memos)
        var effects = store.effects.makeAsyncIterator()
        #expect(await effects.next() == .close(message: apiError("NOT_FOUND").snackbarMessage))
    }

    @Test("FR-MEMO-03 AC3 D-121 지울 때 작성자가 아니면 여기서 공통 오류")
    func notAuthor() async {
        let memos = repository(memo())
        memos.failWrites(with: apiError("NOT_AUTHOR"))
        let store = await make(memos)
        store.send(.tapDelete)
        store.send(.confirmDelete)
        await store.waitForTasks()
        #expect(store.state.snackbar?.text == apiError("NOT_AUTHOR").snackbarMessage)
        #expect(!store.state.isLoading)
    }

    @Test("SCR-MEMO-03 기기에서 지워지면 닫는다")
    func vanished() async {
        let memos = repository(memo())
        let store = await make(memos)
        var effects = store.effects.makeAsyncIterator()
        memos.emitDetail("m1", nil)
        #expect(await effects.next() == .close(message: nil))
    }

    @Test("D-121 위 수정 화면이 남긴 문구를 안내한다")
    func showMessage() async {
        let store = await make(repository(memo()))
        store.send(.showMessage("문제가 생겼어요"))
        #expect(store.state.snackbar?.text == "문제가 생겼어요")
    }

    @Test("SCR-MEMO-03 삭제 확인 문구")
    func deleteDialog() {
        #expect(MemoDetailScreen.deleteDialog.title == "메모를 삭제할까요?")
        #expect(MemoDetailScreen.deleteDialog.message == "삭제하면 상대 메모장에서도 사라지고 되돌릴 수 없어요.")
    }
}
