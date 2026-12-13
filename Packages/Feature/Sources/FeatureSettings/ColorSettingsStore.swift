import CoreDesignSystem
import Domain
import Foundation
import Observation

/// SCR-SET-03 우리 색상 (FR-CAL-04 AC2~AC7, D-100·D-101)
public struct ColorSettingsState: Equatable, Sendable {
    public enum Target: Equatable, Sendable, CaseIterable {
        case me
        case partner
        case together
    }

    /// 고른 팔레트 키. 서버 값으로 시작한다
    public struct Selection: Equatable, Sendable {
        public var me: String
        public var partner: String
        public var together: String

        public init(me: String, partner: String, together: String) {
            self.me = me
            self.partner = partner
            self.together = together
        }

        public subscript(target: Target) -> String {
            get {
                switch target {
                case .me: me
                case .partner: partner
                case .together: together
                }
            }
            set {
                switch target {
                case .me: me = newValue
                case .partner: partner = newValue
                case .together: together = newValue
                }
            }
        }

        /// 기본 색 (D-101): 보는 사람 기준 나 주황, 상대 파랑, 함께 보라
        public static let defaults = Selection(me: "pick-orange", partner: "pick-blue", together: "pick-purple")
    }

    public var isCouple: Bool
    public var original: Selection?
    public var selection: Selection?
    public var target: Target = .me
    public var today: LocalDate
    public var isLoading = false
    public var snackbar: SnackbarMessage?

    public init(isCouple: Bool = false, original: Selection? = nil, selection: Selection? = nil, target: Target = .me, today: LocalDate, isLoading: Bool = false, snackbar: SnackbarMessage? = nil) {
        self.isCouple = isCouple
        self.original = original
        self.selection = selection
        self.target = target
        self.today = today
        self.isLoading = isLoading
        self.snackbar = snackbar
    }

    /// 개인 공간은 바꿀 대상이 나뿐이다 (FR-CAL-04 AC5)
    public var targets: [Target] { isCouple ? Target.allCases : [.me] }

    /// 같은 색 경고 (FR-CAL-04 AC4). 개인 공간에는 없다. 저장은 막지 않는다
    public var hasDuplicate: Bool {
        guard isCouple, let s = selection else { return false }
        return s.me == s.partner || s.me == s.together || s.partner == s.together
    }

    /// [완료]에서 보낼 바뀐 것 (D-100)
    public var change: ColorChange {
        guard let original, let selection else { return ColorChange() }
        var change = ColorChange()
        if selection.me != original.me { change.me = selection.me }
        if isCouple {
            if selection.partner != original.partner { change.partner = selection.partner }
            if selection.together != original.together { change.together = selection.together }
        }
        return change
    }

    /// 미리보기와 대상 카드에 쓰는 사람 색 (모르는 키는 기본 사람 색)
    public var personColors: PersonColors {
        guard let s = selection else { return .default }
        return isCouple ? PersonColors(myKey: s.me, partnerKey: s.partner, togetherKey: s.together) : PersonColors(myKey: s.me, partnerKey: nil, togetherKey: nil)
    }
}

public enum ColorSettingsIntent: Sendable {
    case appeared
    case pickTarget(ColorSettingsState.Target)
    case pickColor(String)
    case tapReset
    case tapDone
    case tapBack
    case snackbarDismissed
}

public enum ColorSettingsEffect: Equatable, Sendable {
    case close
}

@MainActor @Observable
public final class ColorSettingsStore {
    public private(set) var state: ColorSettingsState
    public let effects: AsyncStream<ColorSettingsEffect>

    private let meRepository: any MeRepository
    private let couple: any CoupleRepository
    private let effectContinuation: AsyncStream<ColorSettingsEffect>.Continuation
    @ObservationIgnored private var observeTask: Task<Void, Never>?
    @ObservationIgnored private var requestTask: Task<Void, Never>?

    public init(me: any MeRepository, couple: any CoupleRepository, clock: any AppClock) {
        meRepository = me
        self.couple = couple
        state = ColorSettingsState(today: LocalDate.on(clock.now))
        (effects, effectContinuation) = AsyncStream.makeStream()
    }

    deinit {
        observeTask?.cancel()
        requestTask?.cancel()
        effectContinuation.finish()
    }

    public func send(_ intent: ColorSettingsIntent) {
        switch intent {
        case .appeared:
            guard observeTask == nil else { return }
            let stream = meRepository.observeMe()
            observeTask = Task { [weak self] in
                for await me in stream { self?.receive(me) }
            }
        case .pickTarget(let target):
            guard state.targets.contains(target) else { return }
            state.target = target
        case .pickColor(let key):
            // 색을 누르면 미리보기만 바뀐다 (D-100)
            let target = state.target
            state.selection?[target] = key
        case .tapReset:
            // 저장은 [완료]에서 (D-101)
            guard var selection = state.selection else { return }
            selection.me = ColorSettingsState.Selection.defaults.me
            if state.isCouple {
                selection.partner = ColorSettingsState.Selection.defaults.partner
                selection.together = ColorSettingsState.Selection.defaults.together
            }
            state.selection = selection
        case .tapDone:
            save()
        case .tapBack:
            // 뒤로 가기는 저장하지 않고 닫는다 (묻지 않음, D-100)
            effectContinuation.yield(.close)
        case .snackbarDismissed:
            state.snackbar = nil
        }
    }

    /// 처음 받은 서버 값으로 시작한다. 고르는 중에 서버 값이 바뀌어도 고른 것은 그대로 둔다
    private func receive(_ me: Me?) {
        guard let space = me?.space else { return }
        let fresh = ColorSettingsState.Selection(
            me: space.myColor,
            partner: space.partner?.color ?? ColorSettingsState.Selection.defaults.partner,
            together: space.togetherColor ?? ColorSettingsState.Selection.defaults.together
        )
        state.isCouple = space.type == .couple
        if state.selection == nil || state.selection == state.original {
            state.selection = fresh
        }
        state.original = fresh
        if !state.targets.contains(state.target) { state.target = .me }
    }

    private func save() {
        guard !state.isLoading else { return }
        let change = state.change
        guard !change.isEmpty else {
            effectContinuation.yield(.close)
            return
        }
        state.isLoading = true
        let couple = self.couple
        requestTask = Task { [weak self] in
            var failure: DataError?
            do throws(DataError) {
                try await couple.updateColors(change)
            } catch {
                failure = error
            }
            guard let self else { return }
            state.isLoading = false
            guard let failure else {
                effectContinuation.yield(.close)
                return
            }
            // NOT_COUPLE은 초기화가 화면을 옮긴다 (FR-COUPLE-05 AC5, D-103)
            if case .api(let api) = failure, api.knownCode == .notCouple { return }
            if let message = failure.snackbarMessage { state.snackbar = SnackbarMessage(message) }
        }
    }

    func waitForRequest() async {
        await requestTask?.value
    }
}
