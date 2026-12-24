import CoreDesignSystem
import Domain
import Foundation
import Observation

/// SCR-SET-01 전체 메뉴의 계정 부분 상태 (단위 2, FR-SET-01·FR-AUTH-04·05)
public struct MenuState: Equatable, Sendable {
    public var me: Me?
    /// 기기 시간대의 오늘 (D+N, 처음 만난 날 시트)
    public var today: LocalDate
    public var isLogoutDialogOpen = false
    public var isStartDatePickerOpen = false
    public var isLoading = false
    public var snackbar: SnackbarMessage?

    public init(me: Me? = nil, today: LocalDate = LocalDate.on(Date()), isLogoutDialogOpen: Bool = false, isStartDatePickerOpen: Bool = false, isLoading: Bool = false, snackbar: SnackbarMessage? = nil) {
        self.me = me
        self.today = today
        self.isLogoutDialogOpen = isLogoutDialogOpen
        self.isStartDatePickerOpen = isStartDatePickerOpen
        self.isLoading = isLoading
        self.snackbar = snackbar
    }

    public var isCouple: Bool { me?.space.type == .couple }

    /// 함께한 날 D+N. 처음 만난 날이 없으면 nil (D-99: 줄을 숨김)
    public var daysTogether: Int? {
        guard isCouple, let start = me?.space.startDate else { return nil }
        return StartDateRules.daysTogether(since: start, today: today)
    }

    /// 게스트 배너 (FR-AUTH-04 AC1)
    public var showsGuestBanner: Bool { me?.isGuest == true }
    /// 로그아웃은 회원만 (FR-AUTH-05 AC2)
    public var showsLogout: Bool { me?.accountType == .member }
}

public enum MenuIntent: Sendable {
    case appeared
    case tapAccount
    /// 프로필 카드 [내 프로필 수정]·내 아바타 연필 배지 (D-149)
    case tapEditProfile
    case tapColors
    /// 연결 정보 행. 게스트는 커플 연결(게스트 모양)로 (FR-AUTH-04 AC2)
    case tapConnection
    /// 프로필 카드 [상대와 연결하기]
    case tapConnectPartner
    case tapEditStartDate
    case startDateSaved(LocalDate)
    case dismissStartDate
    case tapLogout
    case confirmLogout
    case cancelDialog
    case tapClose
    case snackbarDismissed
}

public enum MenuEffect: Equatable, Sendable, CaseIterable {
    case openAccount
    /// SCR-SET-04
    case openProfileEdit
    case openColors
    case openConnectionInfo
    /// SCR-COUPLE-01 (뒤로 버튼 있음, D-96)
    case openCoupleConnect
    case close
    case signedOut
}

@MainActor @Observable
public final class MenuStore {
    public private(set) var state: MenuState
    public let effects: AsyncStream<MenuEffect>

    private let auth: any AuthRepository
    private let meRepository: any MeRepository
    private let couple: any CoupleRepository
    private let clock: any AppClock
    private let effectContinuation: AsyncStream<MenuEffect>.Continuation
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var observeTask: Task<Void, Never>?

    public init(auth: any AuthRepository, me: any MeRepository, couple: any CoupleRepository, clock: any AppClock) {
        self.auth = auth
        meRepository = me
        self.couple = couple
        self.clock = clock
        state = MenuState(today: LocalDate.on(clock.now))
        (effects, effectContinuation) = AsyncStream.makeStream()
    }

    deinit {
        tasks.forEach { $0.cancel() }
        observeTask?.cancel()
        effectContinuation.finish()
    }

    public func send(_ intent: MenuIntent) {
        switch intent {
        case .appeared:
            state.today = LocalDate.on(clock.now)
            startObserving()
            refresh()
        case .tapAccount:
            effectContinuation.yield(.openAccount)
        case .tapEditProfile:
            effectContinuation.yield(.openProfileEdit)
        case .tapColors:
            effectContinuation.yield(.openColors)
        case .tapConnection:
            effectContinuation.yield(state.me?.isGuest == true ? .openCoupleConnect : .openConnectionInfo)
        case .tapConnectPartner:
            effectContinuation.yield(.openCoupleConnect)
        case .tapEditStartDate:
            state.isStartDatePickerOpen = true
        case .dismissStartDate:
            if !state.isLoading { state.isStartDatePickerOpen = false }
        case .startDateSaved(let date):
            saveStartDate(date)
        case .tapLogout:
            state.isLogoutDialogOpen = true
        case .cancelDialog:
            state.isLogoutDialogOpen = false
        case .confirmLogout:
            state.isLogoutDialogOpen = false
            logout()
        case .tapClose:
            effectContinuation.yield(.close)
        case .snackbarDismissed:
            state.snackbar = nil
        }
    }

    private func startObserving() {
        guard observeTask == nil else { return }
        let stream = meRepository.observeMe()
        observeTask = Task { [weak self] in
            for await me in stream {
                self?.state.me = me
            }
        }
    }

    /// 들어올 때마다 다시 읽는다. 저장된 내 정보도 없이 실패하면 공통 오류 (SCREENS SCR-SET-01 "내 정보를 한 번도 받지 못했을 때", Q-14)
    private func refresh() {
        let meRepository = self.meRepository
        tasks.append(Task { [weak self] in
            let ok = await meRepository.refreshMe()
            guard let self, !ok, state.me == nil else { return }
            state.snackbar = SnackbarMessage(DataError.api(.internalError()).message)
        })
    }

    /// 전체 메뉴의 [처음 만난 날 수정]은 [저장]에서 바로 서버에 저장한다 (FR-COUPLE-04 AC1)
    private func saveStartDate(_ date: LocalDate) {
        guard !state.isLoading else { return }
        state.isLoading = true
        let couple = self.couple
        tasks.append(Task { [weak self] in
            var failure: DataError?
            do throws(DataError) {
                try await couple.updateStartDate(date)
            } catch {
                failure = error
            }
            guard let self else { return }
            state.isLoading = false
            if let failure {
                // NOT_COUPLE은 초기화가 화면을 옮긴다 (D-103)
                if case .api(let api) = failure, api.knownCode == .notCouple { return }
                if let message = failure.snackbarMessage { state.snackbar = SnackbarMessage(message) }
            } else {
                state.isStartDatePickerOpen = false
            }
        })
    }

    private func logout() {
        guard !state.isLoading else { return }
        state.isLoading = true
        let auth = self.auth
        tasks.append(Task { [weak self] in
            let error: DataError?
            do throws(DataError) {
                try await auth.logout()
                error = nil
            } catch let failure {
                error = failure
            }
            guard let self else { return }
            state.isLoading = false
            if let error {
                // 로그인 상태 그대로 (FR-AUTH-05 AC4). 세션이 끊긴 오류는 세션 종료 흐름이 시작 화면으로 보낸다
                if let message = error.snackbarMessage {
                    state.snackbar = SnackbarMessage(message)
                }
            } else {
                effectContinuation.yield(.signedOut)
            }
        })
    }

    func waitForTasks() async {
        for task in tasks { await task.value }
    }
}
