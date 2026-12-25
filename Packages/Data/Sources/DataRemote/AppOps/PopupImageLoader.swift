import Domain
import Foundation
import os

/// `https://` 팝업 이미지를 받는다 (D-181, Q-23). 인증·공통 헤더 없는 별도 세션이고, 받은 바이트는 메모리에만 둔다
public final class PopupImageLoader: PopupImageLoading, @unchecked Sendable {
    private let session: URLSession
    private let cache = NSCache<NSString, NSData>()
    /// 받아 둘 최대 크기 (서버가 1MB까지 받으므로 넉넉히)
    private static let maxBytes = 5 * 1024 * 1024

    public init(session: URLSession = URLSession(configuration: .ephemeral)) {
        self.session = session
        cache.countLimit = 8
    }

    public func prefetch(_ url: String) async -> Bool {
        if cached(url) != nil { return true }
        guard let target = URL(string: url), target.scheme == "https" else { return false }
        do {
            let (data, response) = try await session.data(from: target)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode), !data.isEmpty, data.count <= Self.maxBytes else { return false }
            cache.setObject(data as NSData, forKey: url as NSString)
            return true
        } catch {
            return false
        }
    }

    public func cached(_ url: String) -> Data? {
        cache.object(forKey: url as NSString) as Data?
    }
}
