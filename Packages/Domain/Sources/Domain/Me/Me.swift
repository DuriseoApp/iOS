import Foundation

/// 내 정보 (API.md 3.1 `Me`). 기기 저장소에 저장해 화면이 구독한다.
public struct Me: Codable, Equatable, Sendable {
    public enum AccountType: String, Codable, Sendable {
        case guest = "GUEST"
        case member = "MEMBER"
    }

    public let id: String
    public let accountType: AccountType
    public let nickname: String
    /// IANA 시간대 (`users.time_zone`)
    public let timeZone: String
    /// 연결된 로그인 수단. 게스트는 빈 배열
    public let providers: [SocialProvider]
    public let hasProfileImage: Bool
    public let profileImageVersion: String?
    /// 가입일 (게스트가 연동한 회원은 게스트로 시작한 시각)
    public let createdAt: Date
    public let space: MeSpace

    public init(id: String, accountType: AccountType, nickname: String, timeZone: String, providers: [SocialProvider], hasProfileImage: Bool, profileImageVersion: String?, createdAt: Date, space: MeSpace) {
        self.id = id
        self.accountType = accountType
        self.nickname = nickname
        self.timeZone = timeZone
        self.providers = providers
        self.hasProfileImage = hasProfileImage
        self.profileImageVersion = profileImageVersion
        self.createdAt = createdAt
        self.space = space
    }

    public var isGuest: Bool { accountType == .guest }

    public func with(timeZone: String) -> Me {
        Me(id: id, accountType: accountType, nickname: nickname, timeZone: timeZone, providers: providers, hasProfileImage: hasProfileImage, profileImageVersion: profileImageVersion, createdAt: createdAt, space: space)
    }
}

/// 현재 활성 공간 요약 (API.md 3.1 `MeSpace`)
public struct MeSpace: Codable, Equatable, Sendable {
    public enum SpaceType: String, Codable, Sendable {
        case personal = "PERSONAL"
        case couple = "COUPLE"
    }

    public let id: String
    public let type: SpaceType
    /// 내 사람 색 팔레트 키 (`pick-*`)
    public let myColor: String
    public let partner: MePartner?
    public let togetherColor: String?
    public let startDate: LocalDate?
    public let linkedAt: Date?
    public let importPending: Bool
    public let importCounts: ImportCounts?

    public init(id: String, type: SpaceType, myColor: String, partner: MePartner?, togetherColor: String?, startDate: LocalDate?, linkedAt: Date?, importPending: Bool, importCounts: ImportCounts?) {
        self.id = id
        self.type = type
        self.myColor = myColor
        self.partner = partner
        self.togetherColor = togetherColor
        self.startDate = startDate
        self.linkedAt = linkedAt
        self.importPending = importPending
        self.importCounts = importCounts
    }
}

/// 커플 공간의 상대 (API.md 3.1 `MePartner`)
public struct MePartner: Codable, Equatable, Sendable {
    public let id: String
    public let nickname: String
    public let color: String
    public let hasProfileImage: Bool
    public let profileImageVersion: String?

    public init(id: String, nickname: String, color: String, hasProfileImage: Bool, profileImageVersion: String?) {
        self.id = id
        self.nickname = nickname
        self.color = color
        self.hasProfileImage = hasProfileImage
        self.profileImageVersion = profileImageVersion
    }
}

/// 가져오기 대기 기록 개수 (API.md 3.1 `ImportCounts`, 단위 3)
public struct ImportCounts: Codable, Equatable, Sendable {
    public let events: Int
    public let anniversaries: Int
    public let memos: Int

    public init(events: Int, anniversaries: Int, memos: Int) {
        self.events = events
        self.anniversaries = anniversaries
        self.memos = memos
    }
}

/// 내 정보 (FR-SET-01). 화면은 `observeMe()`만 구독하고, 서버 값은 `refreshMe()`가 기기 저장소에 넣는다.
public protocol MeRepository: Sendable {
    /// 기기에 저장된 내 정보. 없으면 nil
    func observeMe() -> AsyncStream<Me?>
    /// 지금 기기에 저장된 내 정보 (한 번 읽기)
    func currentMe() async -> Me?
    /// `GET /me`를 기기 저장소에 넣는다. 저장하기 **전에** 해제를 살핀다 (API.md 4.5의 6단계):
    /// 해제면 로그인 정보를 뺀 기기 데이터를 지우고 `spaceChanges()`에 `.unlinked`를 낸다.
    /// 사용자 동작이 아니라 실패는 조용히 넘기고 false를 돌려준다
    @discardableResult
    func refreshMe() async -> Bool
    /// 기기 시간대가 `Me.timeZone`과 다르면 `PATCH /me {timeZone}` (NFR-TIME-01). 실패는 조용히
    func syncTimeZone(_ identifier: String) async
    /// 해제를 알았을 때 (구독자마다 따로 받는다)
    func spaceChanges() -> AsyncStream<SpaceChange>
    /// 연결 완료 시트(SCR-COUPLE-04)를 띄워야 하는지 (API.md 4.4의 8·10단계, D-98):
    /// 공간이 커플이고 가져오기 대기가 있거나, 확인한 공간 ID가 있는데 그 공간과 다르면 true
    func linkedSheetNeeded() -> AsyncStream<Bool>
    /// 시트를 닫거나 [시작하기]를 마쳤다: 지금 공간 ID를 확인한 공간 ID로 저장한다 (4.4의 8단계 저장 시점 2)
    func acknowledgeSpace() async
    /// 연결 해제를 알았을 때의 앱 초기화 (D-103): 토큰·소셜 SDK는 두고 기기 데이터를 지운 뒤 `GET /me`, 그리고 `.unlinked`
    func resetAfterUnlink() async
}
