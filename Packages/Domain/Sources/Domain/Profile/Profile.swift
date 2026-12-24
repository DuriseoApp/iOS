import Foundation

/// 프로필 사진 하나를 가리키는 값 (`GET /users/{id}/profile-image?v=<version>`). 사진이 없으면 만들지 않는다
public struct ProfilePhotoKey: Hashable, Sendable {
    public let userId: String
    /// `profileImageVersion`. 사진을 바꿀 때마다 새 값이라 캐시 키로 쓴다 (API.md 8.1)
    public let version: String

    public init(userId: String, version: String) {
        self.userId = userId
        self.version = version
    }

    /// 나의 사진 (사진이 없으면 nil)
    public static func mine(_ me: Me) -> ProfilePhotoKey? {
        guard me.hasProfileImage, let version = me.profileImageVersion else { return nil }
        return ProfilePhotoKey(userId: me.id, version: version)
    }

    /// 상대의 사진 (상대가 없거나 사진이 없으면 nil)
    public static func partner(_ me: Me) -> ProfilePhotoKey? {
        guard let partner = me.space.partner, partner.hasProfileImage, let version = partner.profileImageVersion else { return nil }
        return ProfilePhotoKey(userId: partner.id, version: version)
    }
}

/// 이름·프로필 사진 (FR-AUTH-07). 쓰기는 온라인에서만 하고(아니면 `DataError.offline`), 성공하면 기기의 내 정보를 바꾼다
public protocol ProfileRepository: Sendable {
    /// `PATCH /me {nickname}`. 값은 `ProfileRules.normalizeName`으로 정리한 것
    func updateNickname(_ nickname: String) async throws(DataError)
    /// `PUT /me/profile-image` (multipart `file`). 올린 뒤 `GET /me`로 새 `profileImageVersion`을 받는다
    func uploadPhoto(_ jpegOrPng: Data, mimeType: String) async throws(DataError)
    /// `DELETE /me/profile-image` (사진이 없어도 204). 지운 뒤 `GET /me`
    func deletePhoto() async throws(DataError)
    /// 사진 바이트. 기기에 저장해 두고 같은 키는 다시 받지 않는다. 없거나(404) 받지 못하면 nil (글자 아바타로 보인다, FR-AUTH-07 AC4)
    func photo(_ key: ProfilePhotoKey) async -> Data?
}

/// 고른 사진 검사 결과 (D-147, D-153)
public enum PhotoCheck: Equatable, Sendable {
    case ok(mimeType: String)
    /// "10MB 이하의 사진을 골라 주세요"
    case tooLarge
    /// "JPEG나 PNG 사진만 쓸 수 있어요"
    case badType
}

/// 이름·사진 규칙 (FR-AUTH-07, NFR-LIMIT-01, NFR-FILE-01)
public enum ProfileRules {
    /// 이름 최대 길이 (코드 포인트, D-56, D-82)
    public static let nameMax = 10
    /// 원본 최대 바이트 (서버와 같음: 10 × 1024 × 1024, 정확히 10MB는 통과)
    public static let maxBytes = 10 * 1024 * 1024
    /// 픽셀 수 상한 (D-153). 넘으면 앱이 비율을 지켜 줄여서 올린다
    public static let maxPixels = 25_000_000

    /// 앞뒤 공백을 지운 이름 (D-82)
    public static func normalizeName(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// 지운 뒤 비면 [저장]을 누를 수 없고 오류 문구가 보인다 (D-146)
    public static func isNameValid(_ name: String) -> Bool {
        !normalizeName(name).isEmpty
    }

    /// 10자에서 더 입력되지 않는다 (D-146)
    public static func limitName(_ name: String) -> String {
        EventRules.limit(name, max: nameMax)
    }

    public static func nameLength(_ name: String) -> Int {
        name.unicodeScalars.count
    }

    /// 형식은 파일 앞 바이트로 본다: JPEG(FF D8 FF), PNG(89 50 4E 47 0D 0A 1A 0A). 그다음 크기 (D-147)
    public static func check(_ data: Data) -> PhotoCheck {
        let head = [UInt8](data.prefix(8))
        let mimeType: String
        if head.count >= 3, head[0] == 0xFF, head[1] == 0xD8, head[2] == 0xFF {
            mimeType = "image/jpeg"
        } else if head == [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A] {
            mimeType = "image/png"
        } else {
            return .badType
        }
        return data.count > maxBytes ? .tooLarge : .ok(mimeType: mimeType)
    }

    /// 25MP를 넘으면 비율을 지킨 채 25MP 안으로 들어가는 크기. 넘지 않으면 nil (D-153)
    public static func fittedSize(width: Int, height: Int) -> (width: Int, height: Int)? {
        guard width > 0, height > 0, width * height > maxPixels else { return nil }
        let scale = (Double(maxPixels) / Double(width * height)).squareRoot()
        var w = Int((Double(width) * scale).rounded(.down))
        var h = Int((Double(height) * scale).rounded(.down))
        while w * h > maxPixels {
            if w >= h { w -= 1 } else { h -= 1 }
        }
        return (max(w, 1), max(h, 1))
    }

    /// 로그인 계정 줄 (D-148): 회원은 "Google 로그인"·"카카오 로그인", 둘이면 "Google · 카카오", 게스트는 "게스트"
    public enum AccountLabel: Equatable, Sendable {
        case guest
        case google
        case kakao
        case both
    }

    public static func accountLabel(of me: Me) -> AccountLabel {
        if me.isGuest { return .guest }
        let google = me.providers.contains(.google)
        let kakao = me.providers.contains(.kakao)
        if google, kakao { return .both }
        return kakao ? .kakao : .google
    }
}
