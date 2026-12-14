import CoreDesignSystem
import Domain
import Foundation
import Testing
@testable import FeatureAnniversary

private let seoul = TimeZone(identifier: "Asia/Seoul")!
/// 서울 2026-10-12 15:00
private let now = Date(timeIntervalSince1970: 1_791_784_800)
private func day(_ y: Int, _ m: Int, _ d: Int) -> LocalDate { LocalDate(year: y, month: m, day: d)! }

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

/// 매년 반복 "생일"을 2026-11-20 발생일에서 눌렀다
private let target = AnniversaryEditTarget(id: "a1", name: "생일", date: day(2026, 11, 20), repeatsYearly: true)

@MainActor
private func settle() async {
    for _ in 0..<20 { await Task.yield() }
}

@MainActor
private func make(_ mode: AnniversaryEditMode = .new, couple: Bool = true, anniversaries: FakeAnniversaryRepository = FakeAnniversaryRepository()) async -> AnniversaryEditStore {
    let store = AnniversaryEditStore(mode: mode, me: FakeMeRepository(me: me(couple: couple)), anniversaries: anniversaries, clock: FixedClock(now), timeZone: seoul)
    store.send(.appeared)
    await settle()
    return store
}

private func apiError(_ code: String) -> DataError { .api(ApiError(code: code)) }

@MainActor
@Suite("직접 기념일 작성·수정 (SCR-ANNIV-02, FR-ANNIV-03)")
struct AnniversaryEditStoreTests {
    @Test("FR-ANNIV-03 AC4 D-122 새로 열면 날짜는 오늘이고 매년 반복은 켜져 있다")
    func defaults() async {
        let store = await make()
        #expect(!store.state.isEdit)
        #expect(store.state.date == day(2026, 10, 12))
        #expect(store.state.repeatsYearly)
        #expect(store.state.name.isEmpty)
    }

    @Test("FR-ANNIV-03 AC4 이름이 공백뿐이면 저장할 수 없다")
    func saveDisabled() async {
        let anniversaries = FakeAnniversaryRepository()
        let store = await make(anniversaries: anniversaries)
        store.send(.nameChanged("   "))
        #expect(!store.state.canSave)
        store.send(.tapSave)
        await store.waitForTasks()
        #expect(anniversaries.calls.isEmpty)
    }

    @Test("FR-ANNIV-03 AC4 이름은 30자에서 더 입력되지 않고 글자 수를 센다")
    func maxLength() async {
        let store = await make()
        store.send(.nameChanged(String(repeating: "가", count: 31)))
        #expect(store.state.nameLength == 30)
    }

    @Test("FR-ANNIV-03 AC1 D-104 이름은 앞뒤 공백을 지우고 만든 뒤 닫는다")
    func create() async {
        let anniversaries = FakeAnniversaryRepository()
        let store = await make(anniversaries: anniversaries)
        var effects = store.effects.makeAsyncIterator()
        store.send(.nameChanged("  처음 여행 간 날 "))
        store.send(.tapDate)
        store.send(.dateConfirmed(day(2026, 12, 5)))
        store.send(.yearlyChanged(false))
        store.send(.tapSave)
        await store.waitForTasks()
        #expect(anniversaries.calls == ["create 처음 여행 간 날 2026-12-05 false"])
        #expect(await effects.next() == .close(message: nil))
    }

    @Test("D-74 고를 수 없는 날짜는 받지 않는다")
    func dateRange() async {
        let store = await make()
        store.send(.tapDate)
        store.send(.dateConfirmed(day(2051, 1, 1)))
        #expect(store.state.date == day(2026, 10, 12))
        #expect(store.state.isDatePickerOpen)
    }

    @Test("D-156 수정은 누른 발생일을 보여 주고 바꾼 필드만 보낸다")
    func patchOnlyChanged() async {
        let anniversaries = FakeAnniversaryRepository()
        let store = await make(.edit(target), anniversaries: anniversaries)
        #expect(store.state.isEdit)
        #expect(store.state.date == day(2026, 11, 20))
        store.send(.nameChanged("생일 "))
        store.send(.yearlyChanged(false))
        store.send(.tapSave)
        await store.waitForTasks()
        #expect(anniversaries.calls == ["update a1 name=- date=- yearly=false"])
    }

    @Test("D-156 날짜를 바꾸면 고른 날을 보낸다")
    func patchDate() async {
        let anniversaries = FakeAnniversaryRepository()
        let store = await make(.edit(target), anniversaries: anniversaries)
        store.send(.tapDate)
        store.send(.dateConfirmed(day(2026, 11, 21)))
        store.send(.tapSave)
        await store.waitForTasks()
        #expect(anniversaries.calls == ["update a1 name=- date=2026-11-21 yearly=-"])
    }

    @Test("D-156 바꾼 것이 없으면 요청 없이 닫는다")
    func noChangeCloses() async {
        let anniversaries = FakeAnniversaryRepository()
        let store = await make(.edit(target), anniversaries: anniversaries)
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapSave)
        #expect(await effects.next() == .close(message: nil))
        #expect(anniversaries.calls.isEmpty)
    }

    @Test("NFR-OFF-02 오프라인이면 이 화면에 안내하고 남는다")
    func offline() async {
        let anniversaries = FakeAnniversaryRepository()
        anniversaries.failWrites(with: .offline)
        let store = await make(anniversaries: anniversaries)
        store.send(.nameChanged("가"))
        store.send(.tapSave)
        await store.waitForTasks()
        #expect(store.state.snackbar?.text == "인터넷 연결이 필요해요")
        #expect(!store.state.isLoading)
    }

    @Test("SCR-ANNIV-02 삭제는 확인 뒤에만 하고 취소하면 하지 않는다")
    func deleteConfirm() async {
        let anniversaries = FakeAnniversaryRepository()
        let store = await make(.edit(target), anniversaries: anniversaries)
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapDelete)
        #expect(store.state.isDeleteDialogOpen)
        store.send(.cancelDelete)
        #expect(!store.state.isDeleteDialogOpen)
        #expect(anniversaries.calls.isEmpty)
        store.send(.tapDelete)
        store.send(.confirmDelete)
        await store.waitForTasks()
        #expect(anniversaries.calls == ["delete a1"])
        #expect(await effects.next() == .close(message: nil))
    }

    @Test("D-161 삭제 확인 본문의 조사는 이(가)")
    func deleteBody() {
        #expect(AnniversaryEditScreen.deleteDialog(name: "데이트").message == "데이트이(가) 캘린더와 기념일 목록에서 사라져요.")
    }

    @Test("FR-ANNIV-03 AC5 D-121 서버에 없으면 닫고 아래 목록에 공통 오류")
    func notFound() async {
        let anniversaries = FakeAnniversaryRepository()
        anniversaries.failWrites(with: apiError("NOT_FOUND"))
        let store = await make(.edit(target), anniversaries: anniversaries)
        var effects = store.effects.makeAsyncIterator()
        store.send(.tapDelete)
        store.send(.confirmDelete)
        await store.waitForTasks()
        #expect(await effects.next() == .close(message: apiError("NOT_FOUND").snackbarMessage))
    }

    @Test("FR-ANNIV-03 AC5 D-121 작성자가 아니면 수정 화면을 닫고 공통 오류")
    func notAuthor() async {
        let anniversaries = FakeAnniversaryRepository()
        anniversaries.failWrites(with: apiError("NOT_AUTHOR"))
        let store = await make(.edit(target), anniversaries: anniversaries)
        var effects = store.effects.makeAsyncIterator()
        store.send(.nameChanged("새 이름"))
        store.send(.tapSave)
        await store.waitForTasks()
        let message = apiError("NOT_AUTHOR").snackbarMessage
        #expect(message != nil)
        #expect(await effects.next() == .close(message: message))
    }

    @Test("SCR-ANNIV-02 공간에 따라 안내 문구가 다르다")
    func guide() async {
        let couple = await make(couple: true)
        let solo = await make(couple: false)
        #expect(couple.state.isCouple)
        #expect(!solo.state.isCouple)
    }
}
