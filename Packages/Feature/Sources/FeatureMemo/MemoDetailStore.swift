import CoreDesignSystem
import Domain
import Foundation
import Observation

/// SCR-MEMO-03 메모 상세 상태 (FR-MEMO-03·05·06)
public struct MemoDetailState: Equatable, Sendable {
    public let id: String
    public var me: Me?
    /// 기기 저장 값. 상세를 받기 전에는 목록·고정에 있던 값
    public var memo: Memo?
    public var now: Date
    public var timeZone: TimeZone
    public var isDeleteDialogOpen = false
    public var isLoading = false
    public var snackbar: SnackbarMessage?

    public init(id: String, now: Date, timeZone: TimeZone) {
        self.id = id
        self.now = now
        self.timeZone = timeZone
    }

    /// 수정·삭제는 작성자만 (FR-MEMO-03 AC1·AC2)
    public var isMine: Bool {
        guard let memo, let me else { return false }
        return memo.authorId == me.id
    }

    public var author: MemoAuthor { isMine ? .me : .partner }

    public var authorName: String {
        isMine ? (me?.nickname ?? "") : (me?.space.partner?.nickname ?? "")
    }

    public var dateText: String {
        guard let memo else { return "" }
        return DuriseoDateText.relative(memo.createdAt, now: now, timeZone: timeZone)
    }
}

public enum MemoDetailIntent: Sendable {
    case appeared
    case becameActive
    case tapBack
    case togglePin
    case toggleFavorite
    /// [수정] (내 메모만): SCR-MEMO-04
    case tapEdit
    /// [메모 삭제] (내 메모만): 확인 다이얼로그
    case tapDelete
    case cancelDelete
    case confirmDelete
    /// 위 수정 화면이 닫히며 남긴 문구 (D-121)
    case showMessage(String)
    case snackbarDismissed
}

public enum MemoDetailEffect: Equatable, Sendable {
    /// 상세를 닫는다. 문구가 있으면 아래 화면에 안내한다
    case close(message: String?)
    case edit(MemoEditTarget)
}

@MainActor @Observable
public final class MemoDetailStore {
    public private(set) var state: MemoDetailState
    public let effects: AsyncStream<MemoDetailEffect>

    private let meRepository: any MeRepository
    private let memos: any MemoRepository
    private let clock: any AppClock
    private let effectContinuation: AsyncStream<MemoDetailEffect>.Continuation
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var observers: [Task<Void, Never>] = []
    @ObservationIgnored private var observing = false
    @ObservationIgnored private var hadMemo = false
    @ObservationIgnored private var closed = false
    @ObservationIgnored private var inFlight = 0
    /// 고정·즐겨찾기 요청 중 (같은 버튼을 두 번 보내지 않게)
    @ObservationIgnored private var writing = false

    public init(id: String, me: any MeRepository, memos: any MemoRepository, clock: any AppClock, timeZone: TimeZone = .current) {
        meRepository = me
        self.memos = memos
        self.clock = clock
        state = MemoDetailState(id: id, now: clock.now, timeZone: timeZone)
        (effects, effectContinuation) = AsyncStream.makeStream()
    }

    deinit {
        tasks.forEach { $0.cancel() }
        observers.forEach { $0.cancel() }
        effectContinuation.finish()
    }

    public func send(_ intent: MemoDetailIntent) {
        switch intent {
        case .appeared, .becameActive:
            // 들어올 때·앱으로 돌아올 때 다시 불러온다 (Q-27)
            state.now = clock.now
            startObserving()
            refresh()
        case .tapBack:
            close(message: nil)
        case .togglePin:
            guard let memo = state.memo, !state.isLoading else { return }
            let memos = self.memos
            write { () async throws(DataError) in try await memos.setPinned(id: memo.id, !memo.isPinned) }
        case .toggleFavorite:
            guard let memo = state.memo, !state.isLoading else { return }
            let memos = self.memos
            write { () async throws(DataError) in try await memos.setFavorite(id: memo.id, !memo.isFavorite) }
        case .tapEdit:
            guard state.isMine, let memo = state.memo else { return }
            effectContinuation.yield(.edit(MemoEditTarget(id: memo.id, title: memo.title, body: memo.body)))
        case .tapDelete:
            if state.isMine { state.isDeleteDialogOpen = true }
        case .cancelDelete:
            state.isDeleteDialogOpen = false
        case .confirmDelete:
            state.isDeleteDialogOpen = false
            delete()
        case .showMessage(let text):
            state.snackbar = SnackbarMessage(text)
        case .snackbarDismissed:
            state.snackbar = nil
        }
    }

    private func startObserving() {
        guard !observing else { return }
        observing = true
        let meStream = meRepository.observeMe()
        observers.append(Task { [weak self] in
            for await me in meStream { self?.state.me = me }
        })
        let memoStream = memos.observeDetail(id: state.id)
        observers.append(Task { [weak self] in
            for await memo in memoStream {
                guard let self else { return }
                state.memo = memo
                if memo != nil {
                    hadMemo = true
                } else if hadMemo, inFlight == 0 {
                    // 다른 경로(다시 불러오기 등)로 기기에서 지워졌다
                    close(message: nil)
                }
            }
        })
    }

    /// `GET /memos/{id}`. 404면 닫고 공통 오류, 그 밖의 실패는 조용히 기기 값을 보여 준다 (D-121, NFR-OFF-01)
    private func refresh() {
        let memos = self.memos
        let id = state.id
        run { () async throws(DataError) in
            try await memos.refreshDetail(id: id)
        } onError: { [weak self] error in
            guard let self, case .api(let api) = error, api.knownCode == .notFound else { return }
            close(message: error.snackbarMessage)
        }
    }

    /// 고정·즐겨찾기 (온라인에서만). 요청 중 덮개 없이 버튼을 막는다
    private func write(_ work: @escaping @Sendable () async throws(DataError) -> Void) {
        guard !writing else { return }
        writing = true
        run(work) { [weak self] in
            self?.writing = false
        } onError: { [weak self] error in
            self?.writing = false
            self?.handleWriteError(error)
        }
    }

    private func delete() {
        let memos = self.memos
        let id = state.id
        state.isLoading = true
        run { () async throws(DataError) in
            try await memos.delete(id: id)
        } onSuccess: { [weak self] in
            self?.state.isLoading = false
            self?.close(message: nil)
        } onError: { [weak self] error in
            self?.state.isLoading = false
            self?.handleWriteError(error)
        }
    }

    /// 쓰기 실패 (D-121): 404는 닫고 아래 화면에 공통 오류, 그 밖(403 `NOT_AUTHOR`는 리포지토리가 다시 읽음, 오프라인)은 여기서 안내
    private func handleWriteError(_ error: DataError) {
        if case .api(let api) = error, api.knownCode == .notFound {
            close(message: error.snackbarMessage)
        } else if let message = error.snackbarMessage {
            state.snackbar = SnackbarMessage(message)
        }
    }

    private func close(message: String?) {
        guard !closed else { return }
        closed = true
        effectContinuation.yield(.close(message: message))
    }

    private func run(
        _ work: @escaping @Sendable () async throws(DataError) -> Void,
        onSuccess: @escaping @MainActor () -> Void = {},
        onError: @escaping @MainActor (DataError) -> Void
    ) {
        inFlight += 1
        tasks.append(Task { [weak self] in
            var failure: DataError?
            do throws(DataError) {
                try await work()
            } catch {
                failure = error
            }
            self?.inFlight -= 1
            if let failure { onError(failure) } else { onSuccess() }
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
