import CoreCommon
import DataLocal
import DataRemote
import Domain
import Foundation

/// `ProfileRepository` 구현 (FR-AUTH-07 AC3·AC5·AC6, 단위 8-1). 쓰기는 모두 `runOnlineWrite`로 감싼다 (NFR-OFF-02).
/// 낙관적 갱신은 없다: 서버가 성공한 뒤에만 기기의 내 정보가 바뀐다.
/// - 이름: 200 `Me`를 저장한다 (캐시 세대 규칙은 `syncTimeZone`과 같다).
/// - 사진: 204라 본문이 없어서 성공하면 `GET /me`로 새 사진 버전을 읽는다. 그 읽기가 실패해도 쓰기는 성공이다.
///   오프라인이 아닌 실패면 한 번 더 읽는다 (옛 사진이 남지 않게, Android와 같음)
public final class ProfileRepositoryImpl: ProfileRepository {
    private let remote: any ProfileRemote
    private let me: MeRepositoryImpl
    private let photos: ProfilePhotoStore
    private let network: any NetworkMonitor
    private let generation: CacheGeneration
    private let loading = PhotoLoads()

    public init(remote: any ProfileRemote, me: MeRepositoryImpl, photos: ProfilePhotoStore, network: any NetworkMonitor, generation: CacheGeneration) {
        self.remote = remote
        self.me = me
        self.photos = photos
        self.network = network
        self.generation = generation
    }

    public func updateNickname(_ nickname: String) async throws(DataError) {
        let requested = generation.current
        let remote = remote
        let updated = try await runOnlineWrite(network) { () async throws(DataError) -> Me in
            try await remote.updateNickname(nickname)
        }
        await me.saveWritten(updated, requestedGeneration: requested)
    }

    public func uploadPhoto(_ jpegOrPng: Data, mimeType: String) async throws(DataError) {
        let remote = remote
        try await runOnlineWrite(network) { () async throws(DataError) in
            try await remote.uploadPhoto(jpegOrPng, mimeType: mimeType)
        }
        await refreshMeAfterWrite()
    }

    public func deletePhoto() async throws(DataError) {
        let remote = remote
        try await runOnlineWrite(network) { () async throws(DataError) in
            try await remote.deletePhoto()
        }
        await refreshMeAfterWrite()
    }

    private func refreshMeAfterWrite() async {
        for attempt in 0..<2 {
            let requested = generation.current
            do throws(DataError) {
                let fresh = try await remote.me()
                await me.saveWritten(fresh, requestedGeneration: requested)
                return
            } catch {
                DuriseoLog.network.info("사진을 바꾼 뒤 내 정보를 다시 읽지 못했어요: \(String(describing: error), privacy: .public)")
                if error == .offline || attempt == 1 { return }
            }
        }
    }

    /// 기기에 있으면 그대로, 없으면 받아서 저장한다. 같은 키를 동시에 여러 아바타가 부르면 한 번만 받는다
    public func photo(_ key: ProfilePhotoKey) async -> Data? {
        if let stored = try? await photos.photo(key) {
            return stored
        }
        return await loading.run(key) { [remote, photos, generation] in
            let requested = generation.current
            do {
                let data = try await remote.photo(key)
                if requested == generation.current {
                    try? await photos.save(data, for: key)
                }
                return data
            } catch {
                // 404는 사진이 없거나 볼 수 없음: 글자 아바타로 보인다 (FR-AUTH-07 AC4)
                DuriseoLog.network.info("프로필 사진을 받지 못했어요: \(String(describing: error), privacy: .public)")
                return nil
            }
        }
    }
}

/// 같은 키의 받기를 하나로 묶는다
private actor PhotoLoads {
    private var running: [ProfilePhotoKey: Task<Data?, Never>] = [:]

    func run(_ key: ProfilePhotoKey, _ load: @escaping @Sendable () async -> Data?) async -> Data? {
        if let task = running[key] {
            return await task.value
        }
        let task = Task { await load() }
        running[key] = task
        let value = await task.value
        running[key] = nil
        return value
    }
}
