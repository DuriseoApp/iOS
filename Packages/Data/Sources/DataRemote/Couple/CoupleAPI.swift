import Domain
import Foundation

/// 공간·커플 서버 호출 (API.md 3.2). 리포지토리는 이 프로토콜만 안다
public protocol CoupleRemote: Sendable {
    /// 404 `NOT_FOUND`면 nil
    func currentInviteCode() async throws(DataError) -> InviteCode?
    func createInviteCode() async throws(DataError) -> InviteCode
    func join(code: String) async throws(DataError) -> CoupleJoinResult
    func decideImport(_ importRecords: Bool) async throws(DataError)
    func updateStartDate(_ date: LocalDate) async throws(DataError) -> Space
    func updateColors(members: [MemberColor], together: String?) async throws(DataError) -> Space
    func unlink() async throws(DataError)
}

/// `PATCH /space/colors`의 `members[]` 한 칸
public struct MemberColor: Encodable, Equatable, Sendable {
    public let userId: String
    public let color: String

    public init(userId: String, color: String) {
        self.userId = userId
        self.color = color
    }
}

public struct CoupleAPI: CoupleRemote {
    private let client: APIClient

    public init(client: APIClient) {
        self.client = client
    }

    private struct JoinBody: Encodable {
        let code: String
    }

    private struct ImportBody: Encodable {
        let `import`: Bool
    }

    private struct StartDateBody: Encodable {
        let startDate: LocalDate
    }

    public func currentInviteCode() async throws(DataError) -> InviteCode? {
        do throws(DataError) {
            return try await client.send(APIRequest(method: .get, path: "/invite-codes/current"), as: InviteCode.self)
        } catch {
            if case .api(let api) = error, api.knownCode == .notFound {
                return nil
            }
            throw error
        }
    }

    public func createInviteCode() async throws(DataError) -> InviteCode {
        try await client.send(APIRequest(method: .post, path: "/invite-codes"))
    }

    public func join(code: String) async throws(DataError) -> CoupleJoinResult {
        try await client.send(try APIRequest.json(.post, "/couple/join", body: JoinBody(code: code)))
    }

    public func decideImport(_ importRecords: Bool) async throws(DataError) {
        try await client.send(try APIRequest.json(.post, "/couple/import", body: ImportBody(import: importRecords)))
    }

    private struct ColorsBody: Encodable {
        let members: [MemberColor]?
        let together: String?

        // 없는 필드는 보내지 않는다 (바꾸지 않음, API 3.2)
        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encodeIfPresent(members, forKey: .members)
            try container.encodeIfPresent(together, forKey: .together)
        }

        enum CodingKeys: String, CodingKey {
            case members, together
        }
    }

    public func updateColors(members: [MemberColor], together: String?) async throws(DataError) -> Space {
        try await client.send(try APIRequest.json(.patch, "/space/colors", body: ColorsBody(members: members.isEmpty ? nil : members, together: together)))
    }

    public func unlink() async throws(DataError) {
        try await client.send(APIRequest(method: .delete, path: "/couple"))
    }

    public func updateStartDate(_ date: LocalDate) async throws(DataError) -> Space {
        try await client.send(try APIRequest.json(.patch, "/space", body: StartDateBody(startDate: date)))
    }
}
