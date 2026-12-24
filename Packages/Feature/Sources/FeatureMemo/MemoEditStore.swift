import CoreDesignSystem
import Domain
import Foundation
import Observation

/// SCR-MEMO-04를 여는 방법: 새로 추가(FAB) 또는 수정(상세의 [수정])
public enum MemoEditMode: Hashable, Sendable {
    case new
    case edit(MemoEditTarget)
}

/// SCR-MEMO-04 메모 작성·수정 상태 (FR-MEMO-02·03, FR-NOTI-04)
public struct MemoEditState: Equatable, Sendable {
    public var target: MemoEditTarget?
    public var isCouple = false
    public var title = ""
    public var body = ""
    /// "상대에게 알림 보내기", 기본 켜짐 (D-35)
    public var notifyPartner = true
    public var isLoading = false
    public var snackbar: SnackbarMessage?

    public init(mode: MemoEditMode) {
        if case .edit(let target) = mode {
            self.target = target
            title = target.title ?? ""
            body = target.body ?? ""
        }
    }

    public var isEdit: Bool { target != nil }
    /// 알림 스위치는 커플 공간의 새 메모만 (SCREENS SCR-MEMO-04 "조건")
    public var showsNotify: Bool { isCouple && !isEdit }
    /// 제목과 본문이 정리 뒤 모두 비면 [저장]을 누를 수 없다 (FR-MEMO-02 AC5, D-132)
    public var canSave: Bool { MemoRules.canSave(title: title, body: body) && !isLoading }

    /// 바꾼 필드만 (FR-MEMO-03 AC4, D-123). 비운 필드는 `null`(지움)
    var patch: MemoPatch {
        guard let target else { return MemoPatch() }
        let newTitle = MemoRules.normalizeTitle(title)
        let newBody = MemoRules.normalizeBody(body)
        return MemoPatch(
            title: newTitle == target.title ? nil : .some(newTitle),
            body: newBody == target.body ? nil : .some(newBody)
        )
    }
}

public enum MemoEditIntent: Sendable {
    case appeared
    case titleChanged(String)
    case bodyChanged(String)
    case notifyChanged(Bool)
    case tapSave
    case tapClose
    case snackbarDismissed
}

public enum MemoEditEffect: Equatable, Sendable {
    /// 이 화면을 닫는다. 문구가 있으면 아래 화면에 안내한다
    case close(message: String?)
    /// 이 화면과 아래 상세를 함께 닫는다 (수정 중 404, FR-MEMO-03 AC3)
    case closeAll(message: String?)
}

@MainActor @Observable
public final class MemoEditStore {
    public private(set) var state: MemoEditState
    public let effects: AsyncStream<MemoEditEffect>

    private let meRepository: any MeRepository
    private let memos: any MemoRepository
    private let effectContinuation: AsyncStream<MemoEditEffect>.Continuation
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var observer: Task<Void, Never>?

    public init(mode: MemoEditMode, me: any MeRepository, memos: any MemoRepository) {
        meRepository = me
        self.memos = memos
        state = MemoEditState(mode: mode)
        (effects, effectContinuation) = AsyncStream.makeStream()
    }

    deinit {
        tasks.forEach { $0.cancel() }
        observer?.cancel()
        effectContinuation.finish()
    }

    public func send(_ intent: MemoEditIntent) {
        switch intent {
        case .appeared:
            startObserving()
        case .titleChanged(let title):
            // 50자에서 더 입력되지 않고 오류 문구는 없다 (D-133)
            state.title = MemoRules.limit(title, max: MemoRules.titleMax)
        case .bodyChanged(let body):
            state.body = MemoRules.limit(body, max: MemoRules.bodyMax)
        case .notifyChanged(let on):
            if state.showsNotify { state.notifyPartner = on }
        case .tapSave:
            save()
        case .tapClose:
            guard !state.isLoading else { return }
            effectContinuation.yield(.close(message: nil))
        case .snackbarDismissed:
            state.snackbar = nil
        }
    }

    /// 알림 스위치를 보일지 정하려고 공간 종류를 구독한다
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
        let memos = self.memos
        if let target = state.target {
            let patch = state.patch
            // 바꾼 것이 없으면 요청 없이 닫는다 (D-123, Android와 같음)
            guard !patch.isEmpty else {
                effectContinuation.yield(.close(message: nil))
                return
            }
            run { () async throws(DataError) in try await memos.update(id: target.id, patch) }
        } else {
            // 개인 공간은 notifyPartner를 보내지 않는다 (FR-NOTI-04)
            let memo = NewMemo(
                title: MemoRules.normalizeTitle(state.title),
                body: MemoRules.normalizeBody(state.body),
                notifyPartner: state.showsNotify ? state.notifyPartner : nil
            )
            run { () async throws(DataError) in try await memos.create(memo) }
        }
    }

    /// 쓰기 하나를 실행한다. 성공하면 닫고, 수정 중 404는 상세까지 닫고 403은 이 화면만 닫아 상세에 공통 오류(상세가 다시 읽음),
    /// 그 밖(오프라인 등)은 이 화면에 안내한다 (D-121, NFR-OFF-02)
    private func run(_ work: @escaping @Sendable () async throws(DataError) -> Void) {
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
        if state.isEdit, case .api(let api) = failure {
            if api.knownCode == .notFound {
                effectContinuation.yield(.closeAll(message: failure.snackbarMessage))
                return
            }
            if api.knownCode == .notAuthor {
                effectContinuation.yield(.close(message: failure.snackbarMessage))
                return
            }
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
