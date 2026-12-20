import CoreDesignSystem
import Domain
import Foundation
import Testing
@testable import FeatureMemo

private let now = Date(timeIntervalSince1970: 1_791_784_800)

private func memo(_ id: String) -> Memo {
    Memo(id: id, title: id, body: nil, authorId: "me", isPinned: true, pinnedAt: now, isFavorite: false, createdAt: now, updatedAt: now)
}

@MainActor
private func make(_ memos: FakeMemoRepository) async -> PinnedMemosStore {
    let store = PinnedMemosStore(me: FakeMeRepository(me: nil), memos: memos, clock: FixedClock(now), timeZone: TimeZone(identifier: "Asia/Seoul")!)
    store.send(.appeared)
    for _ in 0..<20 { await Task.yield() }
    await store.waitForTasks()
    return store
}

@MainActor
@Suite("고정 메모 전체 (SCR-MEMO-02, FR-MEMO-05 AC3)")
struct PinnedMemosStoreTests {
    @Test("FR-MEMO-05 AC3 고정 메모 전체를 최근 고정순 그대로 보여 준다")
    func all() async {
        let memos = FakeMemoRepository(pinned: [memo("p2"), memo("p1"), memo("p3"), memo("p4")])
        let store = await make(memos)
        #expect(store.state.pinned.map(\.id) == ["p2", "p1", "p3", "p4"])
        #expect(memos.calls == ["refresh pinned"])
    }

    @Test("SCR-MEMO-02 핀을 누르면 고정이 풀린다")
    func unpin() async {
        let memos = FakeMemoRepository(pinned: [memo("p1")])
        let store = await make(memos)
        store.send(.unpin(memo("p1")))
        await store.waitForTasks()
        #expect(memos.calls.last == "pin p1 false")
    }

    @Test("SCR-MEMO-02 비었으면 고정된 메모가 없어요")
    func empty() async {
        let store = await make(FakeMemoRepository())
        #expect(store.state.isEmpty)
    }

    @Test("SCR-MEMO-02 뒤로 가기는 닫는다")
    func back() async {
        let store = await make(FakeMemoRepository())
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapBack)
        #expect(await effects.next() == .close)
    }

    @Test("SCR-MEMO-02 핀 카드를 누르면 상세")
    func openDetail() async {
        let store = await make(FakeMemoRepository(pinned: [memo("p1")]))
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapMemo(memo("p1")))
        #expect(await effects.next() == .openDetail(id: "p1"))
    }
}
