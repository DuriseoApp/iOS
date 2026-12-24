import Domain
import SwiftUI
import UIKit

/// 아바타가 프로필 사진 바이트를 받는 곳 (FR-AUTH-07). 앱이 `ProfileRepository.photo`를 넣는다. 기본값은 늘 nil이라 Preview·테스트는 글자 아바타다
public struct ProfilePhotoSource: Sendable {
    public let load: @Sendable (ProfilePhotoKey) async -> Data?

    public init(load: @escaping @Sendable (ProfilePhotoKey) async -> Data?) {
        self.load = load
    }

    public static let none = ProfilePhotoSource { _ in nil }
}

private struct ProfilePhotoSourceKey: EnvironmentKey {
    static let defaultValue = ProfilePhotoSource.none
}

public extension EnvironmentValues {
    var profilePhotos: ProfilePhotoSource {
        get { self[ProfilePhotoSourceKey.self] }
        set { self[ProfilePhotoSourceKey.self] = newValue }
    }
}

/// 디코드한 사진을 메모리에 둔다 (목록을 다시 그릴 때 깜빡이지 않게). 키가 버전을 포함해 사진이 바뀌면 새로 받는다
final class ProfileImageCache: @unchecked Sendable {
    static let shared = ProfileImageCache()
    private let cache = NSCache<NSString, UIImage>()

    private init() {
        cache.countLimit = 32
    }

    func image(for key: ProfilePhotoKey) -> UIImage? {
        cache.object(forKey: Self.name(key))
    }

    func set(_ image: UIImage, for key: ProfilePhotoKey) {
        cache.setObject(image, forKey: Self.name(key))
    }

    private static func name(_ key: ProfilePhotoKey) -> NSString {
        "\(key.userId)/\(key.version)" as NSString
    }
}
