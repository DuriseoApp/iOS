import DataLocal
import DataRemote
import Domain
import Foundation
import os
import Testing
@testable import DataRepository

/// `GET /me`가 돌려줄 값을 정하는 가짜
private final class MeRemote: AuthRemote, @unchecked Sendable {
    let next = OSAllocatedUnfairLock<Me?>(initialState: nil)
    func guest() async throws(DataError) -> AuthTokens { throw .offline }
    func social(provider: SocialProvider, token: String) async throws(DataError) -> AuthTokens { throw .offline }
    func link(provider: SocialProvider, token: String) async throws(DataError) {}
    func switchAccount(provider: SocialProvider, token: String) async throws(DataError) -> AuthTokens { throw .offline }
    func logout() async throws(DataError) {}
    func me() async throws(DataError) -> Me {
        guard let me = next.withLock({ $0 }) else { throw .offline }
        return me
    }
    func updateTimeZone(_ identifier: String) async throws(DataError) -> Me { try await me() }
    func deleteMe() async throws(DataError) {}
}

private final class CoupleRemoteFake: CoupleRemote, @unchecked Sendable {
    let space = OSAllocatedUnfairLock<Space?>(initialState: nil)
    let error = OSAllocatedUnfairLock<DataError?>(initialState: nil)
    func currentInviteCode() async throws(DataError) -> InviteCode? { nil }
    func createInviteCode() async throws(DataError) -> InviteCode { throw .offline }
    func join(code: String) async throws(DataError) -> CoupleJoinResult { CoupleJoinResult(spaceId: "c1", restored: false, importPending: true) }
    func decideImport(_ importRecords: Bool) async throws(DataError) {
        if let error = error.withLock({ $0 }) { throw error }
    }
    func updateStartDate(_ date: LocalDate) async throws(DataError) -> Space {
        if let error = error.withLock({ $0 }) { throw error }
        return space.withLock { $0 }!
    }
    let sentColors = OSAllocatedUnfairLock<(members: [MemberColor], together: String?)?>(initialState: nil)
    func updateColors(members: [MemberColor], together: String?) async throws(DataError) -> Space {
        sentColors.withLock { $0 = (members, together) }
        if let error = error.withLock({ $0 }) { throw error }
        return space.withLock { $0 }!
    }
    let unlinkError = OSAllocatedUnfairLock<DataError?>(initialState: nil)
    func unlink() async throws(DataError) {
        if let error = unlinkError.withLock({ $0 }) { throw error }
    }
}

private struct NoSocial: SocialSessionClearing {
    func clearSocialSessions() async {}
}

private struct Online: NetworkMonitor {
    var isOnlineNow: Bool { true }
    func onlineUpdates() -> AsyncStream<Bool> { AsyncStream { $0.finish() } }
}

private func me(_ spaceId: String, _ type: MeSpace.SpaceType, importPending: Bool = false) -> Me {
    Me(
        id: "u1", accountType: .member, nickname: "주코", timeZone: "Asia/Seoul", providers: [.google], hasProfileImage: false, profileImageVersion: nil,
        createdAt: Date(timeIntervalSince1970: 0),
        space: MeSpace(id: spaceId, type: type, myColor: "pick-orange", partner: type == .couple ? MePartner(id: "u2", nickname: "민지", color: "pick-blue", hasProfileImage: false, profileImageVersion: nil) : nil, togetherColor: nil, startDate: nil, linkedAt: nil, importPending: importPending, importCounts: nil)
    )
}

private struct Harness {
    let remote = MeRemote()
    let coupleRemote = CoupleRemoteFake()
    let store: MeStore
    let acknowledged: AcknowledgedSpaceStore
    let tokens: KeychainTokenStorage
    let repository: MeRepositoryImpl
    let couple: CoupleRepositoryImpl

    init() throws {
        let defaults = UserDefaults(suiteName: "test-\(UUID().uuidString)")!
        let database = try DuriseoDatabase.inMemory()
        store = MeStore(database: database)
        acknowledged = AcknowledgedSpaceStore(defaults: defaults)
        tokens = KeychainTokenStorage(store: InMemorySecureStore(), defaults: defaults)
        try tokens.save(AuthTokens(accessToken: "a", accessTokenExpiresAt: .distantFuture, refreshToken: "r", refreshTokenExpiresAt: .distantFuture, isNewUser: false))
        let generation = CacheGeneration()
        let session = SessionManager(tokenStorage: tokens, database: database, social: NoSocial(), acknowledged: acknowledged, generation: generation)
        repository = MeRepositoryImpl(remote: remote, store: store, session: session, acknowledged: acknowledged, generation: generation)
        couple = CoupleRepositoryImpl(remote: coupleRemote, me: repository, generation: generation, networkMonitor: Online())
    }

    /// 서버가 이 값을 주는 `GET /me`
    func refresh(to value: Me) async {
        remote.next.withLock { $0 = value }
        await repository.refreshMe()
    }
}

/// 첫 값 다음으로 오는 값
private func nextValue<T: Sendable>(_ stream: AsyncStream<T>) async -> T? {
    var iterator = stream.makeAsyncIterator()
    return await iterator.next()
}

@Suite("공간 바뀜 감지 (API.md 4.4의 8단계, 4.5의 6단계)")
struct MeRepositoryTests {
    @Test("API 4.4 8단계 개인 공간을 받으면 확인한 공간 ID로 저장한다")
    func storesPersonal() async throws {
        let h = try Harness()
        await h.refresh(to: me("p1", .personal))
        #expect(h.acknowledged.value == "p1")
    }

    @Test("FR-COUPLE-05 AC3 다음 실행 때 공간이 커플에서 개인으로 바뀌었으면 초기화한다")
    func coupleToPersonal() async throws {
        let h = try Harness()
        await h.refresh(to: me("p1", .personal))
        await h.refresh(to: me("c1", .couple))
        var events = h.repository.spaceChanges().makeAsyncIterator()
        await h.refresh(to: me("p2", .personal))
        #expect(await events.next() == .unlinked)
        #expect(h.acknowledged.value == "p2")
        #expect(try await h.store.current()?.space.id == "p2")
        #expect(h.tokens.current() != nil)
    }

    @Test("API 4.5 6단계 ② 시트를 닫기 전 해제로 같은 개인 공간이 돌아와도 해제로 안다")
    func samePersonalBack() async throws {
        let h = try Harness()
        await h.refresh(to: me("p1", .personal))
        await h.refresh(to: me("c1", .couple, importPending: true))
        var events = h.repository.spaceChanges().makeAsyncIterator()
        await h.refresh(to: me("p1", .personal))
        #expect(await events.next() == .unlinked)
    }

    @Test("API 4.5 6단계 ① 확인한 공간 ID와 다른 개인 공간이면 해제다")
    func otherPersonal() async throws {
        let h = try Harness()
        h.acknowledged.set("p-old")
        var events = h.repository.spaceChanges().makeAsyncIterator()
        await h.refresh(to: me("p-new", .personal))
        #expect(await events.next() == .unlinked)
    }

    @Test("FR-COUPLE-03 AC6 커플이 되면 시트가 필요하고 확인하면 더 뜨지 않는다")
    func sheetAfterLink() async throws {
        let h = try Harness()
        await h.refresh(to: me("p1", .personal))
        await h.refresh(to: me("c1", .couple))
        #expect(MeRepositoryImpl.isLinkedSheetNeeded(me: try await h.store.current(), acknowledged: h.acknowledged.value))
        await h.repository.acknowledgeSpace()
        #expect(h.acknowledged.value == "c1")
        #expect(!MeRepositoryImpl.isLinkedSheetNeeded(me: try await h.store.current(), acknowledged: h.acknowledged.value))
    }

    @Test("FR-COUPLE-03 AC4 importPending이 true면 다음 실행 때 시트를 다시 요청한다")
    func importPending() {
        #expect(MeRepositoryImpl.isLinkedSheetNeeded(me: me("c1", .couple, importPending: true), acknowledged: "c1"))
        #expect(!MeRepositoryImpl.isLinkedSheetNeeded(me: me("p1", .personal, importPending: true), acknowledged: nil))
    }

    @Test("API 4.4 8단계 처음 로그인한 기기에서 커플이면 importPending만 본다")
    func firstLoginCouple() {
        #expect(!MeRepositoryImpl.isLinkedSheetNeeded(me: me("c1", .couple), acknowledged: nil))
        #expect(MeRepositoryImpl.isLinkedSheetNeeded(me: me("c1", .couple, importPending: true), acknowledged: nil))
    }

    @Test("D-125 다른 커플로 바뀌면 이동하지 않고 시트가 뜬다")
    func coupleToOtherCouple() async throws {
        let h = try Harness()
        await h.refresh(to: me("p1", .personal))
        await h.refresh(to: me("c1", .couple))
        await h.repository.acknowledgeSpace()
        await h.refresh(to: me("c2", .couple))
        #expect(h.acknowledged.value == "c1")
        #expect(MeRepositoryImpl.isLinkedSheetNeeded(me: try await h.store.current(), acknowledged: h.acknowledged.value))
    }

    @Test("D-103 초기화는 토큰을 남기고 기기 데이터를 지운 뒤 새 개인 공간을 읽는다")
    func reset() async throws {
        let h = try Harness()
        await h.refresh(to: me("p1", .personal))
        await h.refresh(to: me("c1", .couple))
        h.remote.next.withLock { $0 = me("p9", .personal) }
        var events = h.repository.spaceChanges().makeAsyncIterator()
        await h.repository.resetAfterUnlink()
        #expect(await events.next() == .unlinked)
        #expect(h.tokens.current() != nil)
        #expect(try await h.store.current()?.space.id == "p9")
        #expect(h.acknowledged.value == "p9")
    }

    @Test("D-98 linkedSheetNeeded는 내 정보와 확인한 공간 ID가 바뀔 때마다 계산한다")
    func sheetStream() async throws {
        let h = try Harness()
        await h.refresh(to: me("p1", .personal))
        var sheet = h.repository.linkedSheetNeeded().makeAsyncIterator()
        #expect(await sheet.next() == false)
        await h.refresh(to: me("c1", .couple))
        #expect(await sheet.next() == true)
        await h.repository.acknowledgeSpace()
        #expect(await sheet.next() == false)
    }
}

@Suite("커플 리포지토리 (FR-COUPLE-02~04)")
struct CoupleRepositoryTests {
    @Test("FR-COUPLE-02 AC1 연결 응답 뒤 내 정보를 다시 읽어 저장한다")
    func join() async throws {
        let h = try Harness()
        await h.refresh(to: me("p1", .personal))
        h.remote.next.withLock { $0 = me("c1", .couple, importPending: true) }
        _ = try await h.couple.join(code: "K7Q29X")
        #expect(try await h.store.current()?.space.type == .couple)
    }

    @Test("FR-COUPLE-03 가져오기를 정하면 기기의 가져오기 대기를 지운다")
    func decideImport() async throws {
        let h = try Harness()
        await h.refresh(to: me("c1", .couple, importPending: true))
        try await h.couple.decideImport(true)
        #expect(try await h.store.current()?.space.importPending == false)
    }

    @Test("FR-COUPLE-04 AC1 PATCH space 응답으로 기기의 처음 만난 날이 바뀐다")
    func startDate() async throws {
        let h = try Harness()
        await h.refresh(to: me("c1", .couple))
        h.coupleRemote.space.withLock { $0 = Space(id: "c1", type: .couple, togetherColor: "pick-purple", startDate: LocalDate(year: 2024, month: 5, day: 1), linkedAt: nil, members: []) }
        try await h.couple.updateStartDate(LocalDate(year: 2024, month: 5, day: 1)!)
        #expect(try await h.store.current()?.space.startDate == LocalDate(year: 2024, month: 5, day: 1))
    }

    @Test("D-103 PATCH space가 NOT_COUPLE이면 앱을 초기화하고 오류를 돌려준다")
    func notCouple() async throws {
        let h = try Harness()
        await h.refresh(to: me("p1", .personal))
        await h.refresh(to: me("c1", .couple))
        h.coupleRemote.error.withLock { $0 = .api(ApiError(code: "NOT_COUPLE")) }
        h.remote.next.withLock { $0 = me("p2", .personal) }
        var events = h.repository.spaceChanges().makeAsyncIterator()
        await #expect(throws: DataError.api(ApiError(code: "NOT_COUPLE"))) {
            try await h.couple.updateStartDate(LocalDate(year: 2024, month: 5, day: 1)!)
        }
        #expect(await events.next() == .unlinked)
        #expect(try await h.store.current()?.space.id == "p2")
    }

    @Test("FR-CAL-04 AC2 나 색은 내 userId로 상대 색은 상대 userId로 바뀐 것만 보낸다")
    func colors() async throws {
        let h = try Harness()
        await h.refresh(to: me("c1", .couple))
        h.coupleRemote.space.withLock { $0 = Space(id: "c1", type: .couple, togetherColor: "pick-green", startDate: nil, linkedAt: nil, members: [SpaceMember(userId: "u1", nickname: "주코", color: "pick-rose", hasProfileImage: false, profileImageVersion: nil)]) }
        try await h.couple.updateColors(ColorChange(me: "pick-rose", together: "pick-green"))
        let sent = h.coupleRemote.sentColors.withLock { $0 }
        #expect(sent?.members == [MemberColor(userId: "u1", color: "pick-rose")])
        #expect(sent?.together == "pick-green")
        let stored = try await h.store.current()
        #expect(stored?.space.myColor == "pick-rose")
        #expect(stored?.space.togetherColor == "pick-green")
    }

    @Test("FR-CAL-04 AC2 바꾼 것이 없으면 요청하지 않는다")
    func noColorChange() async throws {
        let h = try Harness()
        try await h.couple.updateColors(ColorChange())
        #expect(h.coupleRemote.sentColors.withLock { $0 } == nil)
    }

    @Test("FR-COUPLE-05 AC1 연결 해제는 DELETE couple 뒤 앱을 초기화한다")
    func unlink() async throws {
        let h = try Harness()
        await h.refresh(to: me("p1", .personal))
        await h.refresh(to: me("c1", .couple))
        h.remote.next.withLock { $0 = me("p2", .personal) }
        var events = h.repository.spaceChanges().makeAsyncIterator()
        try await h.couple.unlink()
        #expect(await events.next() == .unlinked)
        #expect(h.tokens.current() != nil)
    }

    @Test("API 4.5 1단계 DELETE couple의 NOT_COUPLE은 이미 해제된 것으로 보고 초기화한다")
    func unlinkNotCouple() async throws {
        let h = try Harness()
        await h.refresh(to: me("c1", .couple))
        h.coupleRemote.unlinkError.withLock { $0 = .api(ApiError(code: "NOT_COUPLE")) }
        h.remote.next.withLock { $0 = me("p2", .personal) }
        var events = h.repository.spaceChanges().makeAsyncIterator()
        try await h.couple.unlink()
        #expect(await events.next() == .unlinked)
    }

    @Test("D-124 연결 해제가 서버 오류면 초기화하지 않는다")
    func unlinkFails() async throws {
        let h = try Harness()
        await h.refresh(to: me("c1", .couple))
        h.coupleRemote.unlinkError.withLock { $0 = .api(.internalError()) }
        await #expect(throws: DataError.self) { try await h.couple.unlink() }
        #expect(try await h.store.current()?.space.id == "c1")
    }
}
