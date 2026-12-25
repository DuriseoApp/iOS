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

private func memo(_ id: String, by author: String = "me", pinned: Bool = false, favorite: Bool = false, hoursAgo: Double = 1) -> Memo {
    let created = now.addingTimeInterval(-hoursAgo * 3600)
    return Memo(id: id, title: id, body: nil, authorId: author, isPinned: pinned, pinnedAt: pinned ? created : nil, isFavorite: favorite, createdAt: created, updatedAt: created)
}

private func page(_ items: [Memo], total: Int? = nil, favorites: Int = 0, hasMore: Bool = false) -> MemoPage {
    MemoPage(items: items, totalCount: total ?? items.count, favoriteCount: favorites, hasMore: hasMore)
}

@MainActor
private func settle() async {
    for _ in 0..<20 { await Task.yield() }
}

@MainActor
private func make(_ memos: FakeMemoRepository = FakeMemoRepository()) async -> MemoListStore {
    let store = MemoListStore(me: FakeMeRepository(me: me()), memos: memos, clock: FixedClock(now), timeZone: seoul)
    store.send(.appeared)
    await settle()
    await store.waitForTasks()
    return store
}

@MainActor
@Suite("메모 목록 (SCR-MEMO-01, FR-MEMO-01·05·06)")
struct MemoListStoreTests {
    @Test("FR-MEMO-01 AC1 들어오면 최신순 첫 페이지와 고정 메모를 다시 받고 저장된 목록을 보여 준다")
    func newestFirst() async {
        let memos = FakeMemoRepository(pages: [.newest: page([memo("b"), memo("a")])])
        let store = await make(memos)
        #expect(store.state.view == .newest)
        #expect(store.state.page.items.map(\.id) == ["b", "a"])
        #expect(memos.calls == ["refresh newest", "refresh pinned"])
    }

    @Test("FR-MEMO-01 AC2 보기를 바꾸면 그 보기를 구독하고 첫 페이지를 받는다")
    func changeView() async {
        let memos = FakeMemoRepository(pages: [.newest: page([memo("b"), memo("a")]), .oldest: page([memo("a"), memo("b")])])
        let store = await make(memos)
        store.send(.selectView(.oldest))
        await settle()
        await store.waitForTasks()
        #expect(store.state.page.items.map(\.id) == ["a", "b"])
        #expect(memos.calls.suffix(2) == ["refresh oldest", "refresh pinned"])
    }

    @Test("FR-MEMO-01 AC3 D-57 작성자는 닉네임, NFR-TIME-02 작성일 표기")
    func authorName() async {
        let store = await make()
        #expect(store.state.authorName(of: memo("a")) == "주코")
        #expect(store.state.authorName(of: memo("b", by: "partner")) == "민지")
        #expect(store.state.author(of: memo("b", by: "partner")) == .partner)
        #expect(store.state.dateText(of: memo("a", hoursAgo: 5.8)) == "오늘 오전 9:12")
        #expect(store.state.dateText(of: memo("a", hoursAgo: 24)) == "어제")
    }

    @Test("FR-MEMO-05 AC2 고정 3개 이하는 모두 보이고 더보기가 없다")
    func pinnedThree() async {
        let memos = FakeMemoRepository(pinned: [memo("p1", pinned: true), memo("p2", pinned: true), memo("p3", pinned: true)])
        let store = await make(memos)
        #expect(store.state.visiblePins.count == 3)
        #expect(!store.state.showsMorePins)
    }

    @Test("FR-MEMO-05 AC3 고정 4개 이상이면 최근 3개와 더보기, 누르면 고정 메모 전체")
    func pinnedMore() async {
        let pins = (1...4).map { memo("p\($0)", pinned: true) }
        let store = await make(FakeMemoRepository(pinned: pins))
        #expect(store.state.visiblePins.map(\.id) == ["p1", "p2", "p3"])
        #expect(store.state.showsMorePins)
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapMorePins)
        #expect(await effects.next() == .openPinned)
    }

    @Test("FR-MEMO-05 AC1 핀을 누르면 고정을 바꾸고 지금 보기로 다시 받는다")
    func togglePin() async {
        let memos = FakeMemoRepository()
        let store = await make(memos)
        store.send(.selectView(.favorites))
        await store.waitForTasks()
        store.send(.togglePin(memo("a")))
        store.send(.togglePin(memo("p", pinned: true)))
        await store.waitForTasks()
        // 서로 다른 메모의 쓰기는 따로 돌아 순서가 정해져 있지 않다
        #expect(Set(memos.calls.suffix(2)) == ["pin a true", "pin p false"])
    }

    @Test("FR-MEMO-06 AC1 별을 누르면 즐겨찾기를 바꾼다")
    func toggleFavorite() async {
        let memos = FakeMemoRepository()
        let store = await make(memos)
        store.send(.toggleFavorite(memo("a", favorite: true)))
        await store.waitForTasks()
        #expect(memos.calls.last == "favorite a false")
    }

    @Test("NFR-OFF-02 오프라인이면 인터넷 연결이 필요해요")
    func offline() async {
        let memos = FakeMemoRepository()
        memos.failWrites(with: .offline)
        let store = await make(memos)
        store.send(.togglePin(memo("a")))
        await store.waitForTasks()
        #expect(store.state.snackbar?.text == "인터넷 연결이 필요해요")
    }

    @Test("SCR-MEMO-01 개수: 고정은 pinned 길이, 전체는 totalCount, 즐겨찾기는 favoriteCount")
    func counts() async {
        let memos = FakeMemoRepository(pages: [.newest: page([memo("a")], total: 12, favorites: 3)], pinned: [memo("p", pinned: true)])
        let store = await make(memos)
        #expect(store.state.pinned.count == 1)
        #expect(store.state.page.totalCount == 12)
        #expect(store.state.page.favoriteCount == 3)
    }

    @Test("SCR-MEMO-01 즐겨찾기 없음 안내는 받은 뒤 즐겨찾기 보기가 비었을 때만")
    func emptyStates() async {
        let store = await make()
        #expect(!store.state.showsFavoritesEmpty)
        store.send(.selectView(.favorites))
        await settle()
        await store.waitForTasks()
        #expect(store.state.showsFavoritesEmpty)
    }

    @Test("Q-27 앱으로 돌아오면 다시 불러온다")
    func refresh() async {
        let memos = FakeMemoRepository()
        let store = await make(memos)
        store.send(.becameActive)
        await store.waitForTasks()
        #expect(memos.calls == ["refresh newest", "refresh pinned", "refresh newest", "refresh pinned"])
    }

    @Test("FR-MEMO-01 스크롤 끝에서 다음 페이지가 있을 때만 받는다")
    func loadMore() async {
        let memos = FakeMemoRepository(pages: [.newest: page([memo("a")], hasMore: true)])
        let store = await make(memos)
        store.send(.reachedEnd)
        await store.waitForTasks()
        #expect(memos.calls.last == "more newest")
        let none = FakeMemoRepository(pages: [.newest: page([memo("a")])])
        let other = await make(none)
        other.send(.reachedEnd)
        await other.waitForTasks()
        #expect(!none.calls.contains("more newest"))
    }

    @Test("SCR-MEMO-01 메모를 누르면 상세, FAB은 새로 추가")
    func openDetail() async {
        let store = await make()
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapMemo(memo("a")))
        #expect(await effects.next() == .openDetail(id: "a"))
        store.send(.tapAdd)
        #expect(await effects.next() == .openNew)
    }

    @Test("D-121 위 화면이 남긴 문구를 안내한다")
    func showMessage() async {
        let store = await make()
        store.send(.showMessage("문제가 생겼어요"))
        #expect(store.state.snackbar?.text == "문제가 생겼어요")
    }
}
