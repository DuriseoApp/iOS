import Domain
import Foundation

/// 이름·프로필 사진 서버 호출 (API.md 3.1 `PATCH /me`, `PUT·DELETE /me/profile-image`, `GET /users/{id}/profile-image`)
public protocol ProfileRemote: Sendable {
    /// `PATCH /me`에 `nickname`만 보낸다 → 200 `Me`
    func updateNickname(_ nickname: String) async throws(DataError) -> Me
    /// multipart, 필드 `file` 하나 → 204. 413 `IMAGE_TOO_LARGE`, 415 `IMAGE_TYPE_NOT_ALLOWED`
    func uploadPhoto(_ data: Data, mimeType: String) async throws(DataError)
    /// → 204 (사진이 없어도 204)
    func deletePhoto() async throws(DataError)
    /// → 200 `image/jpeg`. 없거나 권한이 없으면 404 `NOT_FOUND`
    func photo(_ key: ProfilePhotoKey) async throws(DataError) -> Data
    func me() async throws(DataError) -> Me
}

public struct ProfileAPI: ProfileRemote {
    private let client: APIClient
    private let boundary: @Sendable () -> String

    public init(client: APIClient, boundary: @escaping @Sendable () -> String = { "duriseo-\(UUID().uuidString)" }) {
        self.client = client
        self.boundary = boundary
    }

    private struct NicknameBody: Encodable {
        let nickname: String
    }

    public func updateNickname(_ nickname: String) async throws(DataError) -> Me {
        try await client.send(try APIRequest.json(.patch, "/me", body: NicknameBody(nickname: nickname)))
    }

    public func uploadPhoto(_ data: Data, mimeType: String) async throws(DataError) {
        let boundary = boundary()
        let fileName = mimeType == "image/png" ? "profile.png" : "profile.jpg"
        var body = Data()
        body.append(Data("--\(boundary)\r\n".utf8))
        body.append(Data("Content-Disposition: form-data; name=\"file\"; filename=\"\(fileName)\"\r\n".utf8))
        body.append(Data("Content-Type: \(mimeType)\r\n\r\n".utf8))
        body.append(data)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        try await client.send(APIRequest(method: .put, path: "/me/profile-image", headers: ["Content-Type": "multipart/form-data; boundary=\(boundary)"], body: body))
    }

    public func deletePhoto() async throws(DataError) {
        try await client.send(APIRequest(method: .delete, path: "/me/profile-image"))
    }

    public func photo(_ key: ProfilePhotoKey) async throws(DataError) -> Data {
        let request = APIRequest(method: .get, path: "/users/\(key.userId)/profile-image", query: [URLQueryItem(name: "v", value: key.version)], headers: ["Accept": "image/jpeg"])
        return try await client.data(request)
    }

    public func me() async throws(DataError) -> Me {
        try await client.send(APIRequest(method: .get, path: "/me"))
    }
}
