import Foundation

/// 초대코드 (API.md 3.2 `InviteCode`)
public struct InviteCode: Codable, Equatable, Sendable {
    /// 6자리 대문자
    public let code: String
    /// 만료 시각 (생성 + 10분)
    public let expiresAt: Date
    /// 이 시각부터 다시 만들 수 있음 (생성 + 60초)
    public let reissueAvailableAt: Date

    public init(code: String, expiresAt: Date, reissueAvailableAt: Date) {
        self.code = code
        self.expiresAt = expiresAt
        self.reissueAvailableAt = reissueAvailableAt
    }
}

/// `POST /couple/join` 결과 (API.md 3.2)
public struct CoupleJoinResult: Codable, Equatable, Sendable {
    public let spaceId: String
    public let restored: Bool
    public let importPending: Bool

    public init(spaceId: String, restored: Bool, importPending: Bool) {
        self.spaceId = spaceId
        self.restored = restored
        self.importPending = importPending
    }
}

/// 공간 상세 (API.md 3.2 `Space`). `PATCH /space`·`PATCH /space/colors`의 응답
public struct Space: Codable, Equatable, Sendable {
    public let id: String
    public let type: MeSpace.SpaceType
    public let togetherColor: String?
    public let startDate: LocalDate?
    public let linkedAt: Date?
    public let members: [SpaceMember]

    public init(id: String, type: MeSpace.SpaceType, togetherColor: String?, startDate: LocalDate?, linkedAt: Date?, members: [SpaceMember]) {
        self.id = id
        self.type = type
        self.togetherColor = togetherColor
        self.startDate = startDate
        self.linkedAt = linkedAt
        self.members = members
    }
}

public struct SpaceMember: Codable, Equatable, Sendable {
    public let userId: String
    public let nickname: String
    public let color: String
    public let hasProfileImage: Bool
    public let profileImageVersion: String?

    public init(userId: String, nickname: String, color: String, hasProfileImage: Bool, profileImageVersion: String?) {
        self.userId = userId
        self.nickname = nickname
        self.color = color
        self.hasProfileImage = hasProfileImage
        self.profileImageVersion = profileImageVersion
    }
}

/// 앱이 알아챈 공간의 변화 (API.md 4.5의 6단계). 연결은 이벤트가 아니라 `MeRepository.linkedSheetNeeded()` 상태로 전한다
public enum SpaceChange: Equatable, Sendable {
    /// 연결이 해제된 것을 알았다. 로그인 정보를 뺀 기기 데이터는 이미 지웠다 → SCR-COUPLE-01 (D-103)
    case unlinked
}

/// 초대코드·연결·가져오기·처음 만난 날 (FR-COUPLE-01~04). 쓰기는 온라인에서만 (NFR-OFF-02)
public protocol CoupleRepository: Sendable {
    /// 지금 유효한 내 초대코드. 없으면 nil (404 `NOT_FOUND`, API 4.4의 1단계)
    func currentInviteCode() async throws(DataError) -> InviteCode?
    /// 새 코드를 만든다 (이전 코드는 바로 만료). 1분 안이면 429 `INVITE_REISSUE_TOO_SOON`
    func createInviteCode() async throws(DataError) -> InviteCode
    /// 코드로 연결한다. 성공하면 내 정보를 다시 읽어 저장한 뒤 돌려준다 (FR-COUPLE-02 AC1)
    func join(code: String) async throws(DataError) -> CoupleJoinResult
    /// 혼자 쓴 기록 가져오기 결정 (FR-COUPLE-03). 성공하면 기기의 내 정보에서 가져오기 대기를 지운다
    func decideImport(_ importRecords: Bool) async throws(DataError)
    /// 처음 만난 날 (FR-COUPLE-04). 응답 `Space`를 내 정보에 합친다. `NOT_COUPLE`이면 앱을 초기화하고 그 오류를 던진다 (D-103)
    func updateStartDate(_ date: LocalDate) async throws(DataError)
    /// 사람 색 (FR-CAL-04 AC2, D-100): 바뀐 것만 보낸다. 응답 `Space`를 내 정보에 합친다. `NOT_COUPLE`이면 초기화하고 그 오류를 던진다
    func updateColors(_ change: ColorChange) async throws(DataError)
    /// 연결 해제 (FR-COUPLE-05 AC1). 성공하거나 `NOT_COUPLE`(이미 해제됨)이면 앱을 초기화한다 (API 4.5의 1단계, D-103)
    func unlink() async throws(DataError)
}

/// 바꿀 사람 색. nil이면 그 대상은 바꾸지 않는다 (API.md 3.2 `PATCH /space/colors`)
public struct ColorChange: Equatable, Sendable {
    public var me: String?
    public var partner: String?
    public var together: String?

    public init(me: String? = nil, partner: String? = nil, together: String? = nil) {
        self.me = me
        self.partner = partner
        self.together = together
    }

    public var isEmpty: Bool { me == nil && partner == nil && together == nil }
}

public extension Me {
    /// `PATCH /space` 응답을 내 정보에 합친다. 공간이 다르면 그대로 (그 사이 공간이 바뀜)
    func merging(_ space: Space) -> Me {
        guard space.id == self.space.id else { return self }
        let mine = space.members.first { $0.userId == id }
        let other = space.members.first { $0.userId != id }
        let partner: MePartner? = other.map {
            MePartner(id: $0.userId, nickname: $0.nickname, color: $0.color, hasProfileImage: $0.hasProfileImage, profileImageVersion: $0.profileImageVersion)
        } ?? self.space.partner
        let newSpace = MeSpace(
            id: space.id, type: space.type, myColor: mine?.color ?? self.space.myColor, partner: partner,
            togetherColor: space.togetherColor, startDate: space.startDate, linkedAt: space.linkedAt,
            importPending: self.space.importPending, importCounts: self.space.importCounts
        )
        return Me(
            id: id, accountType: accountType, nickname: mine?.nickname ?? nickname, timeZone: timeZone, providers: providers,
            hasProfileImage: mine?.hasProfileImage ?? hasProfileImage,
            profileImageVersion: mine == nil ? profileImageVersion : mine?.profileImageVersion,
            createdAt: createdAt, space: newSpace
        )
    }

    /// 가져오기를 정한 뒤 (`importPending` false, 개수 없음)
    func withImportDecided() -> Me {
        let s = space
        return Me(
            id: id, accountType: accountType, nickname: nickname, timeZone: timeZone, providers: providers,
            hasProfileImage: hasProfileImage, profileImageVersion: profileImageVersion, createdAt: createdAt,
            space: MeSpace(id: s.id, type: s.type, myColor: s.myColor, partner: s.partner, togetherColor: s.togetherColor, startDate: s.startDate, linkedAt: s.linkedAt, importPending: false, importCounts: nil)
        )
    }
}
