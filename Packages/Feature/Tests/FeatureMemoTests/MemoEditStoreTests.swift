import CoreDesignSystem
import Domain
import Foundation
import Testing
@testable import FeatureMemo

private func me(couple: Bool = true) -> Me {
    Me(
        id: "me", accountType: .member, nickname: "주코", timeZone: "Asia/Seoul", providers: [.google], hasProfileImage: false, profileImageVersion: nil,
        createdAt: Date(timeIntervalSince1970: 0),
        space: MeSpace(
            id: "s", type: couple ? .couple : .personal, myColor: "pick-orange",
            partner: couple ? MePartner(id: "partner", nickname: "민지", color: "pick-blue", hasProfileImage: false, profileImageVersion: nil) : nil,
            togetherColor: couple ? "pick-purple" : nil, startDate: nil, linkedAt: nil, importPending: false, importCounts: nil
        )
    )
}

private let target = MemoEditTarget(id: "m1", title: "선물", body: "향수")

private func apiError(_ code: String) -> DataError { .api(ApiError(code: code)) }

@MainActor
private func make(_ mode: MemoEditMode = .new, couple: Bool = true, memos: FakeMemoRepository = FakeMemoRepository()) async -> MemoEditStore {
    let store = MemoEditStore(mode: mode, me: FakeMeRepository(me: me(couple: couple)), memos: memos)
    store.send(.appeared)
    for _ in 0..<20 { await Task.yield() }
    return store
}

@MainActor
@Suite("메모 작성·수정 (SCR-MEMO-04, FR-MEMO-02·03, FR-NOTI-04)")
struct MemoEditStoreTests {
    @Test("FR-MEMO-02 AC1 D-132 제목은 앞뒤 공백을 지우고 본문은 그대로 보내고 닫는다")
    func create() async {
        let memos = FakeMemoRepository()
        let store = await make(memos: memos)
        var effects = store.effects.makeAsyncIterator()
        store.send(.titleChanged("  장보기 "))
        store.send(.bodyChanged(" 우유"))
        store.send(.tapSave)
        await store.waitForTasks()
        #expect(memos.calls == ["create 장보기  우유 true"])
        #expect(await effects.next() == .close(message: nil))
    }

    @Test("D-132 공백뿐인 본문은 빈 값으로 보낸다")
    func trims() async {
        let memos = FakeMemoRepository()
        let store = await make(memos: memos)
        store.send(.titleChanged("장보기"))
        store.send(.bodyChanged(" \n "))
        store.send(.tapSave)
        await store.waitForTasks()
        #expect(memos.calls == ["create 장보기 - true"])
    }

    @Test("FR-MEMO-02 AC2 AC5 제목과 본문이 모두 비면 저장할 수 없다")
    func saveDisabled() async {
        let memos = FakeMemoRepository()
        let store = await make(memos: memos)
        store.send(.titleChanged("  "))
        store.send(.bodyChanged("\n"))
        #expect(!store.state.canSave)
        store.send(.tapSave)
        await store.waitForTasks()
        #expect(memos.calls.isEmpty)
    }

    @Test("D-133 제목 50자 본문 5000자에서 더 입력되지 않는다")
    func maxLength() async {
        let store = await make()
        store.send(.titleChanged(String(repeating: "가", count: 51)))
        store.send(.bodyChanged(String(repeating: "a", count: 5001)))
        #expect(store.state.title.unicodeScalars.count == 50)
        #expect(store.state.body.count == 5000)
    }

    @Test("FR-NOTI-04 커플 공간의 새 메모는 알림 스위치가 기본 켜짐이고 끄면 false를 보낸다")
    func notify() async {
        let memos = FakeMemoRepository()
        let store = await make(memos: memos)
        #expect(store.state.showsNotify)
        #expect(store.state.notifyPartner)
        store.send(.notifyChanged(false))
        store.send(.titleChanged("가"))
        store.send(.tapSave)
        await store.waitForTasks()
        #expect(memos.calls == ["create 가 - false"])
    }

    @Test("FR-NOTI-04 개인 공간과 수정은 스위치 없이 보내지 않는다")
    func soloNoNotify() async {
        let memos = FakeMemoRepository()
        let solo = await make(couple: false, memos: memos)
        #expect(!solo.state.showsNotify)
        solo.send(.titleChanged("가"))
        solo.send(.tapSave)
        await solo.waitForTasks()
        #expect(memos.calls == ["create 가 - -"])
        let edit = await make(.edit(target))
        #expect(!edit.state.showsNotify)
    }

    @Test("FR-MEMO-03 AC4 수정은 바꾼 필드만 보내고 비운 필드는 null")
    func patchOnlyChanged() async {
        let memos = FakeMemoRepository()
        let store = await make(.edit(target), memos: memos)
        #expect(store.state.title == "선물")
        store.send(.titleChanged(" 선물 "))
        store.send(.bodyChanged(""))
        store.send(.tapSave)
        await store.waitForTasks()
        #expect(memos.calls == ["update m1 title=- body=null"])
    }

    @Test("FR-MEMO-03 AC4 D-123 바꾼 것이 없으면 요청 없이 닫는다")
    func noChangeCloses() async {
        let memos = FakeMemoRepository()
        let store = await make(.edit(target), memos: memos)
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapSave)
        #expect(await effects.next() == .close(message: nil))
        #expect(memos.calls.isEmpty)
    }

    @Test("NFR-OFF-02 오프라인이면 이 화면에 안내하고 남는다")
    func offline() async {
        let memos = FakeMemoRepository()
        memos.failWrites(with: .offline)
        let store = await make(memos: memos)
        store.send(.titleChanged("가"))
        store.send(.tapSave)
        await store.waitForTasks()
        #expect(store.state.snackbar?.text == "인터넷 연결이 필요해요")
        #expect(!store.state.isLoading)
    }

    @Test("FR-MEMO-03 AC3 D-121 수정 중 서버에 없으면 상세까지 닫고 공통 오류")
    func notFound() async {
        let memos = FakeMemoRepository()
        memos.failWrites(with: apiError("NOT_FOUND"))
        let store = await make(.edit(target), memos: memos)
        var effects = store.effects.makeAsyncIterator()
        store.send(.titleChanged("새 제목"))
        store.send(.tapSave)
        await store.waitForTasks()
        #expect(await effects.next() == .closeAll(message: apiError("NOT_FOUND").snackbarMessage))
    }

    @Test("FR-MEMO-03 AC3 D-121 작성자가 아니면 수정만 닫고 상세에 공통 오류")
    func notAuthor() async {
        let memos = FakeMemoRepository()
        memos.failWrites(with: apiError("NOT_AUTHOR"))
        let store = await make(.edit(target), memos: memos)
        var effects = store.effects.makeAsyncIterator()
        store.send(.titleChanged("새 제목"))
        store.send(.tapSave)
        await store.waitForTasks()
        #expect(await effects.next() == .close(message: apiError("NOT_AUTHOR").snackbarMessage))
    }
}
