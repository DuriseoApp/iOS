import DataLocal
import DataRemote
import Domain
import Foundation
import os
import Testing
@testable import DataRepository

private final class AuthRemoteStub: AuthRemote, @unchecked Sendable {
    func guest() async throws(DataError) -> AuthTokens { throw .offline }
    func social(provider: SocialProvider, token: String) async throws(DataError) -> AuthTokens { throw .offline }
    func link(provider: SocialProvider, token: String) async throws(DataError) {}
    func switchAccount(provider: SocialProvider, token: String) async throws(DataError) -> AuthTokens { throw .offline }
    func logout() async throws(DataError) {}
    func me() async throws(DataError) -> Me { throw .offline }
    func updateTimeZone(_ identifier: String) async throws(DataError) -> Me { throw .offline }
    func deleteMe() async throws(DataError) {}
}

private final class ProfileRemoteFake: ProfileRemote, @unchecked Sendable {
    struct State {
        var calls: [String] = []
        var me: Me
        var meError: DataError?
        var writeError: DataError?
        var photo: Data?
    }
    let state: OSAllocatedUnfairLock<State>

    init(me: Me) {
        state = OSAllocatedUnfairLock(initialState: State(me: me))
    }

    var calls: [String] { state.withLock { $0.calls } }

    func updateNickname(_ nickname: String) async throws(DataError) -> Me {
        let result: Result<Me, DataError> = state.withLock {
            $0.calls.append("nickname \(nickname)")
            if let error = $0.writeError { return .failure(error) }
            return .success(profileMe(nickname: nickname, version: $0.me.profileImageVersion))
        }
        return try result.get()
    }

    func uploadPhoto(_ data: Data, mimeType: String) async throws(DataError) {
        if let error = state.withLock({ s -> DataError? in s.calls.append("upload \(mimeType) \(data.count)"); return s.writeError }) { throw error }
    }

    func deletePhoto() async throws(DataError) {
        if let error = state.withLock({ s -> DataError? in s.calls.append("delete"); return s.writeError }) { throw error }
    }

    func photo(_ key: ProfilePhotoKey) async throws(DataError) -> Data {
        let data = state.withLock { s -> Data? in s.calls.append("photo \(key.userId) \(key.version)"); return s.photo }
        guard let data else { throw .api(ApiError(code: "NOT_FOUND")) }
        return data
    }

    func me() async throws(DataError) -> Me {
        let result: Result<Me, DataError> = state.withLock {
            $0.calls.append("me")
            if let error = $0.meError { return .failure(error) }
            return .success($0.me)
        }
        return try result.get()
    }
}

private struct NoSocial: SocialSessionClearing {
    func clearSocialSessions() async {}
}

private struct Network: NetworkMonitor {
    let online: Bool
    var isOnlineNow: Bool { online }
    func onlineUpdates() -> AsyncStream<Bool> { AsyncStream { $0.finish() } }
}

private func profileMe(nickname: String = "주코", version: String? = nil) -> Me {
    Me(id: "u1", accountType: .member, nickname: nickname, timeZone: "Asia/Seoul", providers: [.google], hasProfileImage: version != nil, profileImageVersion: version, createdAt: Date(timeIntervalSince1970: 0),
       space: MeSpace(id: "p1", type: .personal, myColor: "pick-orange", partner: nil, togetherColor: nil, startDate: nil, linkedAt: nil, importPending: false, importCounts: nil))
}

private struct Harness {
    let remote: ProfileRemoteFake
    let store: MeStore
    let photos: ProfilePhotoStore
    let repository: ProfileRepositoryImpl
    let generation = CacheGeneration()

    init(online: Bool = true, me: Me = profileMe()) async throws {
        let defaults = UserDefaults(suiteName: "test-\(UUID().uuidString)")!
        let database = try DuriseoDatabase.inMemory()
        store = MeStore(database: database)
        try await store.save(me)
        photos = ProfilePhotoStore(database: database)
        let tokens = KeychainTokenStorage(store: InMemorySecureStore(), defaults: defaults)
        let acknowledged = AcknowledgedSpaceStore(defaults: defaults)
        acknowledged.set(me.space.id)
        let session = SessionManager(tokenStorage: tokens, database: database, social: NoSocial(), acknowledged: acknowledged, generation: generation)
        let meRepository = MeRepositoryImpl(remote: AuthRemoteStub(), store: store, session: session, acknowledged: acknowledged, generation: generation)
        remote = ProfileRemoteFake(me: me)
        repository = ProfileRepositoryImpl(remote: remote, me: meRepository, photos: photos, network: Network(online: online), generation: generation)
    }
}

@Suite("프로필 저장소 (FR-AUTH-07)")
struct ProfileRepositoryTests {
    @Test("FR-AUTH-07 AC2 이름은 PATCH me 응답을 기기에 저장한다")
    func nickname() async throws {
        let h = try await Harness()
        try await h.repository.updateNickname("민지")
        #expect(h.remote.calls == ["nickname 민지"])
        #expect(try await h.store.current()?.nickname == "민지")
    }

    @Test("NFR-OFF-02 오프라인이면 요청하지 않고 offline")
    func offline() async throws {
        let h = try await Harness(online: false)
        await #expect(throws: DataError.offline) { try await h.repository.updateNickname("민지") }
        await #expect(throws: DataError.offline) { try await h.repository.deletePhoto() }
        #expect(h.remote.calls.isEmpty)
    }

    @Test("FR-AUTH-07 AC3 사진을 올리면 GET me로 새 버전을 저장한다")
    func upload() async throws {
        let h = try await Harness()
        h.remote.state.withLock { $0.me = profileMe(version: "v2") }
        try await h.repository.uploadPhoto(Data([1, 2, 3]), mimeType: "image/jpeg")
        #expect(h.remote.calls == ["upload image/jpeg 3", "me"])
        #expect(try await h.store.current()?.profileImageVersion == "v2")
    }

    @Test("FR-AUTH-07 AC5 사진을 지우면 GET me로 사진 없음을 저장한다")
    func delete() async throws {
        let h = try await Harness(me: profileMe(version: "v1"))
        h.remote.state.withLock { $0.me = profileMe(version: nil) }
        try await h.repository.deletePhoto()
        #expect(try await h.store.current()?.hasProfileImage == false)
    }

    @Test("FR-AUTH-07 AC6 쓰기 뒤 다시 읽기가 실패해도 쓰기는 성공이고 한 번 더 읽는다")
    func refreshRetry() async throws {
        let h = try await Harness()
        h.remote.state.withLock { $0.meError = .api(ApiError(code: "INTERNAL_ERROR")) }
        try await h.repository.deletePhoto()
        #expect(h.remote.calls == ["delete", "me", "me"])
    }

    @Test("FR-AUTH-07 AC7 서버가 사진을 거부하면 그 오류를 던지고 다시 읽지 않는다")
    func rejected() async throws {
        let h = try await Harness()
        let error = DataError.api(ApiError(code: "IMAGE_TYPE_NOT_ALLOWED"))
        h.remote.state.withLock { $0.writeError = error }
        await #expect(throws: error) { try await h.repository.uploadPhoto(Data([1]), mimeType: "image/png") }
        #expect(h.remote.calls == ["upload image/png 1"])
    }

    @Test("FR-AUTH-07 사진은 한 번 받으면 기기에 두고 다시 받지 않는다")
    func photoCache() async throws {
        let h = try await Harness()
        h.remote.state.withLock { $0.photo = Data([9, 9]) }
        let key = ProfilePhotoKey(userId: "u2", version: "v1")
        #expect(await h.repository.photo(key) == Data([9, 9]))
        #expect(await h.repository.photo(key) == Data([9, 9]))
        #expect(h.remote.calls == ["photo u2 v1"])
        // 버전이 바뀌면 새로 받는다
        _ = await h.repository.photo(ProfilePhotoKey(userId: "u2", version: "v2"))
        #expect(h.remote.calls.count == 2)
    }

    @Test("FR-AUTH-07 AC4 사진이 없으면(404) nil이라 글자 아바타")
    func photoMissing() async throws {
        let h = try await Harness()
        #expect(await h.repository.photo(ProfilePhotoKey(userId: "u2", version: "v1")) == nil)
    }
}
