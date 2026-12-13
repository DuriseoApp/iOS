import Domain
import Foundation
import os
import Security

/// Keychain 한 항목을 읽고 쓰는 창구. 테스트는 메모리 구현으로 바꾼다 (시뮬레이터 없는 테스트에서 Keychain을 쓰지 않으려고)
public protocol SecureStore: Sendable {
    func read() -> Data?
    func write(_ data: Data) throws
    func delete()
}

/// 실제 Keychain. 기기 잠금을 한 번 푼 뒤에만 읽을 수 있고 다른 기기로 옮겨지지 않는다 (NFR-SEC-01, 단위 2 결정 3)
public struct KeychainSecureStore: SecureStore {
    public struct WriteError: Error {
        public let status: OSStatus
    }

    private let service: String
    private let account: String

    public init(service: String = "com.duriseo.ios.auth", account: String = "tokens") {
        self.service = service
        self.account = account
    }

    private var baseQuery: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account]
    }

    public func read() -> Data? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    public func write(_ data: Data) throws {
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        var status = SecItemUpdate(baseQuery as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var add = baseQuery
            add.merge(attributes) { _, new in new }
            status = SecItemAdd(add as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw WriteError(status: status) }
    }

    public func delete() {
        SecItemDelete(baseQuery as CFDictionary)
    }
}

/// 테스트·Preview용
public final class InMemorySecureStore: SecureStore {
    private let data = OSAllocatedUnfairLock<Data?>(initialState: nil)

    public init(_ initial: Data? = nil) {
        data.withLock { $0 = initial }
    }

    public func read() -> Data? { data.withLock { $0 } }
    public func write(_ data: Data) throws { self.data.withLock { $0 = data } }
    public func delete() { data.withLock { $0 = nil } }
}

/// 토큰 저장소. 요청마다 읽으므로 메모리에 들고 있고, 바뀔 때만 Keychain에 쓴다.
/// Keychain은 앱을 지워도 남으므로, 새로 설치한 뒤 처음 열면 남은 토큰을 지운다 (단위 2 결정 3: 재설치하면 시작 화면).
public final class KeychainTokenStorage: TokenStorage {
    private let store: any SecureStore
    private let cache: OSAllocatedUnfairLock<AuthTokens?>

    public init(store: any SecureStore = KeychainSecureStore(), defaults: UserDefaults = .standard) {
        self.store = store
        if !defaults.bool(forKey: Self.installMarkerKey) {
            store.delete()
            defaults.set(true, forKey: Self.installMarkerKey)
        }
        let decoded = store.read().flatMap { try? Self.decoder.decode(AuthTokens.self, from: $0) }
        cache = OSAllocatedUnfairLock(initialState: decoded)
    }

    public func current() -> AuthTokens? {
        cache.withLock { $0 }
    }

    public func save(_ tokens: AuthTokens) throws {
        let data = try Self.encoder.encode(tokens)
        try store.write(data)
        cache.withLock { $0 = tokens }
    }

    public func clear() {
        store.delete()
        cache.withLock { $0 = nil }
    }

    static let installMarkerKey = "duriseo.installMarker"

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }()
}
