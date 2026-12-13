import CoreDesignSystem
import Domain
import Foundation
import Observation

/// SCR-COUPLE-02 상태 (FR-COUPLE-01·02)
public struct InviteCreateState: Equatable, Sendable {
    /// 코드를 받기 전이면 nil (빈 칸 6개, 복사·공유 비활성, D-95)
    public var code: InviteCode?
    public var now: Date
    /// 만료돼 새 코드를 받았다 (FR-COUPLE-01 AC5)
    public var renewed = false
    public var copied = false
    /// 429 `INVITE_REISSUE_TOO_SOON`이 알려 준 다시 만들 수 있는 시각 (응답 값보다 늦으면 이것을 쓴다)
    public var reissueBlockedUntil: Date?
    public var isLoading = false
    public var snackbar: SnackbarMessage?

    public init(code: InviteCode? = nil, now: Date, renewed: Bool = false, copied: Bool = false, reissueBlockedUntil: Date? = nil, isLoading: Bool = false, snackbar: SnackbarMessage? = nil) {
        self.code = code
        self.now = now
        self.renewed = renewed
        self.copied = copied
        self.reissueBlockedUntil = reissueBlockedUntil
        self.isLoading = isLoading
        self.snackbar = snackbar
    }

    /// 남은 시간 (분, 초). 코드가 없으면 nil
    public var remaining: (minutes: Int, seconds: Int)? {
        guard let code else { return nil }
        let total = max(0, Int(code.expiresAt.timeIntervalSince(now).rounded(.up)))
        return (total / 60, total % 60)
    }

    /// 다시 만들기까지 남은 초. 0이면 버튼이 켜진다 (FR-COUPLE-01 AC3)
    public var reissueWaitSeconds: Int {
        let until = [code?.reissueAvailableAt, reissueBlockedUntil].compactMap { $0 }.max()
        guard let until else { return 0 }
        return max(0, Int(until.timeIntervalSince(now).rounded(.up)))
    }

    public var isExpired: Bool {
        guard let code else { return false }
        return code.expiresAt <= now
    }
}

public enum InviteCreateIntent: Sendable {
    /// 화면이 보이고 앱이 활성인지 (D-42: 백그라운드에서는 발급하지 않음, 5초 확인도 하지 않음)
    case activeChanged(Bool)
    case tick
    case tapCopy
    case tapReissue
    case tapCheck
    case tapBack
    case snackbarDismissed
}

public enum InviteCreateEffect: Equatable, Sendable {
    case copyToPasteboard(String)
    case back
    /// 공간이 커플이 됐다 → 캘린더 + 연결 완료 시트 (FR-COUPLE-02 AC5)
    case linked
}

@MainActor @Observable
public final class InviteCreateStore {
    public private(set) var state: InviteCreateState
    public let effects: AsyncStream<InviteCreateEffect>

    private let couple: any CoupleRepository
    private let meRepository: any MeRepository
    private let networkMonitor: any NetworkMonitor
    private let clock: any AppClock
    private let effectContinuation: AsyncStream<InviteCreateEffect>.Continuation
    @ObservationIgnored private var isActive = false
    @ObservationIgnored private var isFetching = false
    @ObservationIgnored private var linkedSent = false
    @ObservationIgnored private var lastPoll: Date?
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var observeTask: Task<Void, Never>?

    /// 5초마다 내 정보를 확인한다 (D-48)
    static let pollInterval: TimeInterval = 5

    public init(couple: any CoupleRepository, me: any MeRepository, networkMonitor: any NetworkMonitor, clock: any AppClock) {
        self.couple = couple
        meRepository = me
        self.networkMonitor = networkMonitor
        self.clock = clock
        state = InviteCreateState(now: clock.now)
        (effects, effectContinuation) = AsyncStream.makeStream()
    }

    deinit {
        tasks.forEach { $0.cancel() }
        observeTask?.cancel()
        effectContinuation.finish()
    }

    public func send(_ intent: InviteCreateIntent) {
        switch intent {
        case .activeChanged(let active):
            isActive = active
            startObserving()
            if active {
                state.now = clock.now
                if state.code == nil || state.isExpired {
                    fetchCode(dueToExpiry: state.code != nil)
                }
            }
        case .tick:
            state.now = clock.now
            guard isActive else { return }
            if state.isExpired {
                fetchCode(dueToExpiry: true)
            }
            if lastPoll.map({ state.now.timeIntervalSince($0) >= Self.pollInterval }) ?? true {
                lastPoll = state.now
                poll(userInitiated: false)
            }
        case .tapCopy:
            guard let code = state.code else { return }
            state.copied = true
            effectContinuation.yield(.copyToPasteboard(code.code))
        case .tapReissue:
            reissue()
        case .tapCheck:
            poll(userInitiated: true)
        case .tapBack:
            effectContinuation.yield(.back)
        case .snackbarDismissed:
            state.snackbar = nil
        }
    }

    /// 내 정보의 공간이 커플이 되면 한 번만 이동한다
    private func startObserving() {
        guard observeTask == nil else { return }
        let stream = meRepository.observeMe()
        observeTask = Task { [weak self] in
            for await me in stream where me?.space.type == .couple {
                guard let self, !linkedSent else { continue }
                linkedSent = true
                effectContinuation.yield(.linked)
            }
        }
    }

    /// `current`를 먼저 보고 없을 때만 만든다 (FR-COUPLE-01 AC1·AC5, Android 결정 4)
    private func fetchCode(dueToExpiry: Bool) {
        guard !isFetching else { return }
        isFetching = true
        let couple = self.couple
        tasks.append(Task { [weak self] in
            var result: Result<InviteCode, DataError>
            do throws(DataError) {
                if let current = try await couple.currentInviteCode() {
                    result = .success(current)
                } else {
                    result = .success(try await couple.createInviteCode())
                }
            } catch {
                result = .failure(error)
            }
            guard let self else { return }
            isFetching = false
            switch result {
            case .success(let code):
                let changed = code.code != state.code?.code
                state.code = code
                if changed {
                    state.copied = false
                    state.renewed = dueToExpiry
                }
            case .failure(let error):
                handle(error)
            }
        })
    }

    private func reissue() {
        guard !state.isLoading, state.reissueWaitSeconds == 0 else { return }
        state.isLoading = true
        let couple = self.couple
        tasks.append(Task { [weak self] in
            var result: Result<InviteCode, DataError>
            do throws(DataError) {
                result = .success(try await couple.createInviteCode())
            } catch {
                result = .failure(error)
            }
            guard let self else { return }
            state.isLoading = false
            switch result {
            case .success(let code):
                state.code = code
                state.copied = false
                state.renewed = false
            case .failure(let error):
                if case .api(let api) = error, api.knownCode == .inviteReissueTooSoon, case .retryAfter(let seconds)? = api.details {
                    state.reissueBlockedUntil = clock.now.addingTimeInterval(TimeInterval(seconds))
                } else {
                    handle(error)
                }
            }
        })
    }

    /// 5초 확인은 조용히, [연결 확인하기]는 결과를 알린다 (FR-COUPLE-02 AC5, D-95)
    private func poll(userInitiated: Bool) {
        let me = meRepository
        if !networkMonitor.isOnlineNow {
            if userInitiated { state.snackbar = SnackbarMessage(DataError.offline.message) }
            return
        }
        tasks.append(Task { [weak self] in
            let ok = await me.refreshMe()
            let current = await me.currentMe()
            guard let self, userInitiated else { return }
            if !ok {
                state.snackbar = SnackbarMessage(DataError.api(.internalError()).message)
            } else if current?.space.type != .couple {
                state.snackbar = SnackbarMessage(String(localized: "invite.create.notYet", bundle: .module))
            }
        })
    }

    /// 낡은 로컬 상태(`ALREADY_COUPLED`·`GUEST_NOT_ALLOWED`)면 공통 오류 뒤 내 정보를 다시 읽는다 (D-95, API 4.4의 12단계)
    private func handle(_ error: DataError) {
        if let message = error.snackbarMessage {
            state.snackbar = SnackbarMessage(message)
        }
        if case .api(let api) = error, api.knownCode == .alreadyCoupled || api.knownCode == .guestNotAllowed {
            let me = meRepository
            tasks.append(Task { await me.refreshMe() })
        }
    }

    func waitForTasks() async {
        var index = 0
        while index < tasks.count {
            await tasks[index].value
            index += 1
        }
    }
}
