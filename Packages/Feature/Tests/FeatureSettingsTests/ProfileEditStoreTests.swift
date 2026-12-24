import CoreDesignSystem
import Domain
import Foundation
import Testing
@testable import FeatureSettings

private func nextEffect<E: Sendable>(_ effects: AsyncStream<E>) async -> E? {
    var iterator = effects.makeAsyncIterator()
    return await iterator.next()
}

@MainActor
private func waitUntil(_ condition: () -> Bool) async {
    for _ in 0..<200 where !condition() {
        await Task.yield()
    }
}

private func photoMe(version: String?) -> Me {
    let base = SampleMe.make(guest: false)
    return Me(id: base.id, accountType: base.accountType, nickname: base.nickname, timeZone: base.timeZone, providers: base.providers, hasProfileImage: version != nil, profileImageVersion: version, createdAt: base.createdAt, space: base.space)
}

@MainActor
@Suite("SCR-SET-04 내 프로필 (FR-AUTH-07)")
struct ProfileEditStoreTests {
    private func make(_ me: Me = SampleMe.make(guest: false), profile: FakeProfileRepository = FakeProfileRepository(), preparer: FakePhotoPreparer = FakePhotoPreparer(), camera: Bool = true) async -> ProfileEditStore {
        let store = ProfileEditStore(me: FakeMeRepository(me: me), profile: profile, preparer: preparer, cameraAvailable: camera)
        store.send(.appeared)
        await waitUntil { store.state.me != nil }
        return store
    }

    @Test("SCR-SET-04 처음에는 바뀐 게 없어 [저장]이 꺼져 있다")
    func initial() async {
        let store = await make()
        #expect(store.state.name == "주코")
        #expect(!store.state.canSave)
        #expect(store.state.photoChange == .none)
    }

    @Test("FR-AUTH-07 AC6 이름은 10자에서 더 입력되지 않는다 (D-146)")
    func nameLimit() async {
        let store = await make()
        store.send(.nameChanged("가나다라마바사아자차카"))
        #expect(store.state.name == "가나다라마바사아자차")
        #expect(store.state.nameLength == 10)
    }

    @Test("FR-AUTH-07 AC6 공백만 남은 이름은 오류이고 [저장]을 누를 수 없다 (D-146)")
    func blankName() async {
        let store = await make()
        store.send(.nameChanged("   "))
        #expect(store.state.isNameError)
        #expect(!store.state.canSave)
        #expect(store.state.previewName.isEmpty)
    }

    @Test("FR-AUTH-07 AC6 공백만 다른 이름은 바뀐 것이 아니다")
    func whitespaceOnly() async {
        let store = await make()
        store.send(.nameChanged(" 주코 "))
        #expect(!store.state.nameChanged)
        #expect(!store.state.canSave)
    }

    @Test("FR-AUTH-07 AC6 이름만 바꾸면 PATCH me만 보내고 닫는다")
    func saveName() async {
        let profile = FakeProfileRepository()
        let store = await make(profile: profile)
        store.send(.nameChanged(" 민지 "))
        store.send(.tapSave)
        #expect(await nextEffect(store.effects) == .close)
        #expect(profile.calls == ["nickname 민지"])
    }

    @Test("FR-AUTH-07 AC6 이름 다음에 사진을 올린다. 고른 사진은 저장 전에는 올리지 않는다")
    func saveOrder() async {
        let profile = FakeProfileRepository()
        let store = await make(profile: profile)
        store.send(.photoPicked(Data([0xFF, 0xD8, 0xFF])))
        await waitUntil { store.state.pickedPhoto != nil }
        #expect(profile.calls.isEmpty)
        store.send(.nameChanged("민지"))
        store.send(.tapSave)
        #expect(await nextEffect(store.effects) == .close)
        #expect(profile.calls == ["nickname 민지", "upload image/jpeg"])
    }

    @Test("FR-AUTH-07 AC6 사진에서 실패하면 멈추고 화면에 머문다. 다시 누르면 사진만 다시 한다")
    func partialFailure() async {
        let profile = FakeProfileRepository()
        profile.fail("upload", with: .api(ApiError(code: "INTERNAL_ERROR")))
        let store = await make(profile: profile)
        store.send(.photoPicked(Data([1])))
        await waitUntil { store.state.pickedPhoto != nil }
        store.send(.nameChanged("민지"))
        store.send(.tapSave)
        await store.waitForWork()
        #expect(profile.calls == ["nickname 민지", "upload image/jpeg"])
        #expect(store.state.snackbar != nil)
        #expect(!store.state.isLoading)
        // 고른 사진은 그대로라 다시 누를 수 있다
        #expect(store.state.pickedPhoto != nil)
    }

    @Test("FR-AUTH-07 AC6 이름에서 실패하면 사진은 보내지 않는다")
    func nameFailure() async {
        let profile = FakeProfileRepository()
        profile.fail("nickname", with: .offline)
        let store = await make(profile: profile)
        store.send(.tapDefaultImage)
        store.send(.nameChanged("민지"))
        store.send(.tapSave)
        await store.waitForWork()
        #expect(profile.calls == ["nickname 민지"])
        #expect(store.state.snackbar?.text == DataError.offline.message)
    }

    @Test("FR-AUTH-07 AC5 기본 이미지로 바꾸고 저장하면 사진을 지운다")
    func deletePhoto() async {
        let profile = FakeProfileRepository()
        let store = await make(photoMe(version: "v1"), profile: profile)
        #expect(store.state.shownPhoto == ProfilePhotoKey(userId: SampleMe.make(guest: false).id, version: "v1"))
        store.send(.tapPhoto)
        store.send(.tapDefaultImage)
        #expect(!store.state.isSheetOpen)
        #expect(store.state.photoChange == .delete)
        #expect(store.state.shownPhoto == nil)
        store.send(.tapSave)
        #expect(await nextEffect(store.effects) == .close)
        #expect(profile.calls == ["delete"])
    }

    @Test("FR-AUTH-07 AC6 원래 사진이 없으면 기본 이미지는 바뀐 것이 아니다")
    func defaultWithoutPhoto() async {
        let store = await make()
        store.send(.tapDefaultImage)
        #expect(store.state.photoChange == .none)
        #expect(!store.state.canSave)
    }

    @Test("FR-AUTH-07 AC7 고를 때 10MB를 넘으면 안내하고 아바타는 그대로다 (D-147)")
    func tooLarge() async {
        let store = await make(preparer: FakePhotoPreparer { _ in .tooLarge })
        store.send(.photoPicked(Data([1])))
        await waitUntil { store.state.snackbar != nil }
        #expect(store.state.snackbar?.text == "10MB 이하의 사진을 골라 주세요")
        #expect(store.state.selection == .keep)
    }

    @Test("FR-AUTH-07 AC7 JPEG·PNG가 아니면 안내한다 (D-147)")
    func badType() async {
        let store = await make(preparer: FakePhotoPreparer { _ in .badType })
        store.send(.photoPicked(Data([1])))
        await waitUntil { store.state.snackbar != nil }
        #expect(store.state.snackbar?.text == "JPEG나 PNG 사진만 쓸 수 있어요")
    }

    @Test("FR-AUTH-07 AC7 서버가 415로 거부해도 같은 문구이고 고른 사진을 버린다")
    func serverRejects() async {
        let profile = FakeProfileRepository()
        profile.fail("upload", with: .api(ApiError(code: "IMAGE_TYPE_NOT_ALLOWED")))
        let store = await make(profile: profile)
        store.send(.photoPicked(Data([1])))
        await waitUntil { store.state.pickedPhoto != nil }
        store.send(.tapSave)
        await store.waitForWork()
        #expect(store.state.snackbar?.text == "JPEG나 PNG 사진만 쓸 수 있어요")
        #expect(store.state.selection == .keep)
    }

    @Test("FR-AUTH-07 AC9 사진 시트: 앨범·카메라는 기기 화면을 연다")
    func sheet() async {
        let store = await make()
        store.send(.tapPhoto)
        #expect(store.state.isSheetOpen)
        store.send(.tapAlbum)
        #expect(!store.state.isSheetOpen)
        #expect(await nextEffect(store.effects) == .openAlbum)
        store.send(.tapCamera)
        #expect(await nextEffect(store.effects) == .openCamera)
    }

    @Test("FR-AUTH-07 AC9 카메라가 없으면 [사진 찍기]를 눌러도 아무것도 하지 않는다")
    func noCamera() async {
        let store = await make(camera: false)
        #expect(!store.state.cameraAvailable)
        store.send(.tapCamera)
        store.send(.tapBack)
        #expect(await nextEffect(store.effects) == .close)
    }

    @Test("FR-AUTH-07 AC8 로그인 계정 줄 (D-148)")
    func accountLine() async {
        #expect(await make(SampleMe.make(guest: true)).state.accountLabel == .guest)
        #expect(await make(SampleMe.make(guest: false, provider: .kakao)).state.accountLabel == .kakao)
        #expect(ProfileEditScreen.accountText(.both) == "Google · 카카오")
        #expect(ProfileEditScreen.accountText(.google) == "Google 로그인")
    }
}
