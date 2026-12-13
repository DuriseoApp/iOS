import CoreDesignSystem
import Domain
import Foundation
import Observation

/// SCR-SET-01 연결 정보 (FR-SET-01, FR-COUPLE-05 AC1, D-94·D-97·D-124)
public struct ConnectionInfoState: Equatable, Sendable {
    public var me: Me?
    public var today: LocalDate
    public var isUnlinkDialogOpen = false
    public var isLoading = false
    public var snackbar: SnackbarMessage?

    public init(me: Me? = nil, today: LocalDate, isUnlinkDialogOpen: Bool = false, isLoading: Bool = false, snackbar: SnackbarMessage? = nil) {
        self.me = me
        self.today = today
        self.isUnlinkDialogOpen = isUnlinkDialogOpen
        self.isLoading = isLoading
        self.snackbar = snackbar
    }

    public var isCouple: Bool { me?.space.type == .couple }

    public var daysTogether: Int? {
        guard isCouple, let start = me?.space.startDate else { return nil }
        return StartDateRules.daysTogether(since: start, today: today)
    }
}

public enum ConnectionInfoIntent: Sendable {
    case appeared
    case tapBack
    case tapUnlink
    case confirmUnlink
    case cancelDialog
    case tapMakeCode
    case tapEnterCode
    case snackbarDismissed
}

public enum ConnectionInfoEffect: Equatable, Sendable {
    case back
    case openInviteCreate
    case openInviteEnter
}

@MainActor @Observable
public final class ConnectionInfoStore {
    public private(set) var state: ConnectionInfoState

    public let effects: AsyncStream<ConnectionInfoEffect>
    private let meRepository: any MeRepository
    private let couple: any CoupleRepository
    private let clock: any AppClock
    private let effectContinuation: AsyncStream<ConnectionInfoEffect>.Continuation
    @ObservationIgnored private var observeTask: Task<Void, Never>?
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []

    public init(me: any MeRepository, couple: any CoupleRepository, clock: any AppClock) {
        meRepository = me
        self.couple = couple
        self.clock = clock
        state = ConnectionInfoState(today: LocalDate.on(clock.now))
        (effects, effectContinuation) = AsyncStream.makeStream()
    }

    deinit {
        observeTask?.cancel()
        tasks.forEach { $0.cancel() }
        effectContinuation.finish()
    }

    public func send(_ intent: ConnectionInfoIntent) {
        switch intent {
        case .appeared:
            state.today = LocalDate.on(clock.now)
            if observeTask == nil {
                let stream = meRepository.observeMe()
                observeTask = Task { [weak self] in
                    for await me in stream { self?.state.me = me }
                }
            }
            // 들어올 때 다시 읽는다. 상대가 해제했으면 여기서 알아 초기화로 이어진다 (iOS는 푸시가 없음, D-191)
            let me = meRepository
            tasks.append(Task { await me.refreshMe() })
        case .tapBack: effectContinuation.yield(.back)
        case .tapMakeCode: effectContinuation.yield(.openInviteCreate)
        case .tapEnterCode: effectContinuation.yield(.openInviteEnter)
        case .tapUnlink: state.isUnlinkDialogOpen = true
        case .cancelDialog: state.isUnlinkDialogOpen = false
        case .confirmUnlink:
            state.isUnlinkDialogOpen = false
            unlink()
        case .snackbarDismissed:
            state.snackbar = nil
        }
    }

    /// 해제가 끝나면(또는 이미 해제됨) 리포지토리가 초기화하고 앱이 SCR-COUPLE-01로 간다. 실패하면 다이얼로그를 닫고 연결은 그대로 (D-124)
    private func unlink() {
        guard !state.isLoading else { return }
        state.isLoading = true
        let couple = self.couple
        tasks.append(Task { [weak self] in
            var failure: DataError?
            do throws(DataError) {
                try await couple.unlink()
            } catch {
                failure = error
            }
            guard let self else { return }
            state.isLoading = false
            if let failure, let message = failure.snackbarMessage {
                state.snackbar = SnackbarMessage(message)
            }
        })
    }

    func waitForTasks() async {
        var index = 0
        while index < tasks.count {
            await tasks[index].value
            index += 1
        }
    }
}
