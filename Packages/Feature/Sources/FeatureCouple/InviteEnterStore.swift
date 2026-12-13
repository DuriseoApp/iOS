import CoreDesignSystem
import Domain
import Foundation
import Observation

/// 초대코드 오류 (PRD FR-COUPLE-02 "초대코드 오류 문구", API 4.4의 12단계)
public enum InviteCodeError: Equatable, Sendable {
    case notFound
    case expired
    case used
    case own
    case unavailable
    /// 입력 제한. [N]분은 받은 순간 정하고 줄어들지 않는다
    case rateLimited(minutes: Int)

    /// 값 오류면 채운 칸 테두리가 `danger-600` (입력 제한은 그대로)
    public var marksBoxes: Bool {
        if case .rateLimited = self { return false }
        return true
    }
}

/// SCR-COUPLE-03 상태 (FR-COUPLE-01 AC4, FR-COUPLE-02)
public struct InviteEnterState: Equatable, Sendable {
    public var code = ""
    public var error: InviteCodeError?
    public var isLoading = false
    public var snackbar: SnackbarMessage?

    public init(code: String = "", error: InviteCodeError? = nil, isLoading: Bool = false, snackbar: SnackbarMessage? = nil) {
        self.code = code
        self.error = error
        self.isLoading = isLoading
        self.snackbar = snackbar
    }

    public var isRateLimited: Bool {
        if case .rateLimited = error { return true }
        return false
    }

    /// 6자리가 차면 바로 켜진다. 입력 제한 중에는 꺼진다
    public var canSubmit: Bool { code.count == 6 && !isLoading && !isRateLimited }
}

public enum InviteEnterIntent: Sendable {
    case codeChanged(String)
    /// 클립보드 글자 (없거나 허용하지 않으면 nil)
    case pasted(String?)
    case tapConnect
    case rateLimitEnded
    case tapBack
    case snackbarDismissed
}

public enum InviteEnterEffect: Equatable, Sendable {
    case back
    /// 연결됨 → 캘린더 + 연결 완료 시트 (FR-COUPLE-02 AC1)
    case linked
    /// 입력 제한이 풀릴 때 `rateLimitEnded`를 보낸다
    case scheduleRateLimitEnd(seconds: Int)
}

@MainActor @Observable
public final class InviteEnterStore {
    public private(set) var state = InviteEnterState()
    public let effects: AsyncStream<InviteEnterEffect>

    private let couple: any CoupleRepository
    private let meRepository: any MeRepository
    private let effectContinuation: AsyncStream<InviteEnterEffect>.Continuation
    @ObservationIgnored private var requestTask: Task<Void, Never>?

    public init(couple: any CoupleRepository, me: any MeRepository) {
        self.couple = couple
        meRepository = me
        (effects, effectContinuation) = AsyncStream.makeStream()
    }

    deinit {
        requestTask?.cancel()
        effectContinuation.finish()
    }

    /// 입력 정리: 대문자 + 영문·숫자만 + 6자 (보드 `clean()`, FR-COUPLE-01 AC4)
    public static func clean(_ text: String) -> String {
        String(text.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }.prefix(6))
    }

    public func send(_ intent: InviteEnterIntent) {
        switch intent {
        case .codeChanged(let text):
            setCode(Self.clean(text))
        case .pasted(let text):
            guard let text, !Self.clean(text).isEmpty else { return }
            setCode(Self.clean(text))
        case .tapConnect:
            connect()
        case .rateLimitEnded:
            if state.isRateLimited { state.error = nil }
        case .tapBack:
            effectContinuation.yield(.back)
        case .snackbarDismissed:
            state.snackbar = nil
        }
    }

    /// 코드를 고치면 값 오류는 지운다. 입력 제한 문구는 풀릴 때까지 남는다 (SCREENS "오류", 리드 보충)
    private func setCode(_ code: String) {
        guard code != state.code else { return }
        state.code = code
        if let error = state.error, error.marksBoxes {
            state.error = nil
        }
    }

    private func connect() {
        guard state.canSubmit else { return }
        state.isLoading = true
        let couple = self.couple
        let code = state.code
        requestTask = Task { [weak self] in
            var failure: DataError?
            do throws(DataError) {
                _ = try await couple.join(code: code)
            } catch {
                failure = error
            }
            guard let self else { return }
            state.isLoading = false
            guard let failure else {
                effectContinuation.yield(.linked)
                return
            }
            handle(failure)
        }
    }

    private func handle(_ error: DataError) {
        guard case .api(let api) = error else {
            state.snackbar = SnackbarMessage(error.message)
            return
        }
        switch api.knownCode {
        case .inviteNotFound: state.error = .notFound
        case .inviteExpired: state.error = .expired
        case .inviteUsed: state.error = .used
        case .inviteSelf: state.error = .own
        case .inviteUnavailable: state.error = .unavailable
        case .inviteRateLimited:
            var seconds = 60
            if case .retryAfter(let value)? = api.details { seconds = max(1, value) }
            state.error = .rateLimited(minutes: max(1, Int((Double(seconds) / 60).rounded(.up))))
            effectContinuation.yield(.scheduleRateLimitEnd(seconds: seconds))
        case .alreadyCoupled, .guestNotAllowed:
            state.snackbar = SnackbarMessage(error.message)
            let me = meRepository
            requestTask = Task { await me.refreshMe() }
        default:
            if let message = error.snackbarMessage { state.snackbar = SnackbarMessage(message) }
        }
    }

    func waitForRequest() async {
        await requestTask?.value
        await requestTask?.value
    }
}
