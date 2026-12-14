import CoreDesignSystem
import Domain
import Foundation
import Observation

/// 고칠 직접 기념일 (목록에서 누른 항목). 매년 반복이면 `date`는 누른 항목의 발생일이다 (D-156)
public struct AnniversaryEditTarget: Hashable, Sendable {
    public let id: String
    public let name: String
    public let date: LocalDate
    public let repeatsYearly: Bool

    public init(id: String, name: String, date: LocalDate, repeatsYearly: Bool) {
        self.id = id
        self.name = name
        self.date = date
        self.repeatsYearly = repeatsYearly
    }
}

/// SCR-ANNIV-02를 여는 방법: 새로 만들기 또는 고치기
public enum AnniversaryEditMode: Hashable, Sendable {
    case new
    case edit(AnniversaryEditTarget)
}

/// SCR-ANNIV-02 직접 기념일 작성·수정 상태 (FR-ANNIV-03)
public struct AnniversaryEditState: Equatable, Sendable {
    public var target: AnniversaryEditTarget?
    public var isCouple = false
    public var name = ""
    public var date: LocalDate
    /// 새로 열면 켜짐 (D-122)
    public var repeatsYearly = true
    /// 날짜 시트의 오늘 (기기 기준)
    public var today: LocalDate
    public var isDatePickerOpen = false
    public var isDeleteDialogOpen = false
    public var isLoading = false
    public var snackbar: SnackbarMessage?

    public init(mode: AnniversaryEditMode, today: LocalDate) {
        self.today = today
        switch mode {
        case .new:
            date = today
        case .edit(let target):
            self.target = target
            name = target.name
            date = target.date
            repeatsYearly = target.repeatsYearly
        }
    }

    public var isEdit: Bool { target != nil }
    /// 앞뒤 공백을 지운 뒤 비면 [저장]을 누를 수 없다 (D-122)
    public var canSave: Bool { AnniversaryRules.isNameValid(name) && !isLoading }
    public var nameLength: Int { AnniversaryRules.nameLength(name) }

    /// 수정 화면에서 바꾼 필드만 (D-156). 날짜를 바꾸지 않으면 `date`를 보내지 않아 등록일이 그대로다
    var patch: AnniversaryPatch {
        guard let target else { return AnniversaryPatch() }
        let normalized = AnniversaryRules.normalizeName(name)
        return AnniversaryPatch(
            name: normalized == target.name ? nil : normalized,
            date: date == target.date ? nil : date,
            repeatsYearly: repeatsYearly == target.repeatsYearly ? nil : repeatsYearly
        )
    }
}

public enum AnniversaryEditIntent: Sendable {
    case appeared
    case nameChanged(String)
    case tapDate
    case dateConfirmed(LocalDate)
    case dismissDatePicker
    case yearlyChanged(Bool)
    case tapSave
    case tapClose
    case tapDelete
    case cancelDelete
    case confirmDelete
    case snackbarDismissed
}

public enum AnniversaryEditEffect: Equatable, Sendable {
    /// 화면을 닫는다. 문구가 있으면 아래 목록에 안내한다 (D-121)
    case close(message: String?)
}

@MainActor @Observable
public final class AnniversaryEditStore {
    public private(set) var state: AnniversaryEditState
    public let effects: AsyncStream<AnniversaryEditEffect>

    private let meRepository: any MeRepository
    private let anniversaries: any AnniversaryRepository
    private let effectContinuation: AsyncStream<AnniversaryEditEffect>.Continuation
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var observer: Task<Void, Never>?

    public init(mode: AnniversaryEditMode, me: any MeRepository, anniversaries: any AnniversaryRepository, clock: any AppClock, timeZone: TimeZone = .current) {
        meRepository = me
        self.anniversaries = anniversaries
        state = AnniversaryEditState(mode: mode, today: LocalDate.on(clock.now, in: timeZone))
        (effects, effectContinuation) = AsyncStream.makeStream()
    }

    deinit {
        tasks.forEach { $0.cancel() }
        observer?.cancel()
        effectContinuation.finish()
    }

    public func send(_ intent: AnniversaryEditIntent) {
        switch intent {
        case .appeared:
            startObserving()
        case .nameChanged(let name):
            // 30자에서 더 입력되지 않는다 (D-122)
            state.name = AnniversaryRules.limitName(name)
        case .tapDate:
            guard !state.isLoading else { return }
            state.isDatePickerOpen = true
        case .dateConfirmed(let date):
            // 1950-01-01 ~ 2050-12-31 안에서만 (D-74)
            guard EventRules.isSelectable(date) else { return }
            state.date = date
            state.isDatePickerOpen = false
        case .dismissDatePicker:
            state.isDatePickerOpen = false
        case .yearlyChanged(let on):
            state.repeatsYearly = on
        case .tapSave:
            save()
        case .tapClose:
            guard !state.isLoading else { return }
            effectContinuation.yield(.close(message: nil))
        case .tapDelete:
            guard state.isEdit, !state.isLoading else { return }
            state.isDeleteDialogOpen = true
        case .cancelDelete:
            state.isDeleteDialogOpen = false
        case .confirmDelete:
            delete()
        case .snackbarDismissed:
            state.snackbar = nil
        }
    }

    /// 안내 문구를 고르려고 공간 종류를 구독한다
    private func startObserving() {
        guard observer == nil else { return }
        let stream = meRepository.observeMe()
        observer = Task { [weak self] in
            for await me in stream {
                self?.state.isCouple = me?.space.type == .couple
            }
        }
    }

    private func save() {
        guard state.canSave else { return }
        let anniversaries = self.anniversaries
        if let target = state.target {
            let patch = state.patch
            // 바꾼 것이 없으면 요청 없이 닫는다 (D-156)
            guard !patch.isEmpty else {
                effectContinuation.yield(.close(message: nil))
                return
            }
            run { () async throws(DataError) in try await anniversaries.update(id: target.id, patch) }
        } else {
            let new = NewAnniversary(name: AnniversaryRules.normalizeName(state.name), date: state.date, repeatsYearly: state.repeatsYearly)
            run { () async throws(DataError) in try await anniversaries.create(new) }
        }
    }

    private func delete() {
        guard let target = state.target, !state.isLoading else { return }
        state.isDeleteDialogOpen = false
        let anniversaries = self.anniversaries
        run { () async throws(DataError) in try await anniversaries.delete(id: target.id) }
    }

    /// 쓰기 하나를 실행한다. 성공하면 닫고, 404·403은 닫고 아래 목록에 공통 오류, 그 밖은 이 화면에 안내한다 (D-121, NFR-OFF-02)
    private func run(_ work: @escaping @Sendable () async throws(DataError) -> Void) {
        state.isDatePickerOpen = false
        state.isLoading = true
        tasks.append(Task { [weak self] in
            var failure: DataError?
            do throws(DataError) {
                try await work()
            } catch {
                failure = error
            }
            self?.finish(failure)
        })
    }

    private func finish(_ failure: DataError?) {
        guard let failure else {
            effectContinuation.yield(.close(message: nil))
            return
        }
        if case .api(let api) = failure, api.knownCode == .notFound || (api.knownCode == .notAuthor && state.isEdit) {
            effectContinuation.yield(.close(message: failure.snackbarMessage))
            return
        }
        state.isLoading = false
        if let message = failure.snackbarMessage { state.snackbar = SnackbarMessage(message) }
    }

    func waitForTasks() async {
        var index = 0
        while index < tasks.count {
            await tasks[index].value
            index += 1
        }
    }
}
