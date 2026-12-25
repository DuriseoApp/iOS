import CoreDesignSystem
import Domain
import Foundation
import Observation

/// SCR-MEMO-02 고정 메모 전체 상태 (FR-MEMO-05 AC3)
public struct PinnedMemosState: Equatable, Sendable {
    public var me: Me?
    /// 고정 메모 전체, 최근 고정순
    public var pinned: [Memo] = []
    public var loaded = false
    public var now: Date
    public var timeZone: TimeZone
    public var snackbar: SnackbarMessage?

    public init(now: Date, timeZone: TimeZone) {
        self.now = now
        self.timeZone = timeZone
    }

    /// 비었을 때 "고정된 메모가 없어요."
    public var isEmpty: Bool { loaded && pinned.isEmpty }

    public func author(of memo: Memo) -> MemoAuthor {
        memo.authorId == me?.id ? .me : .partner
    }

    public func authorName(of memo: Memo) -> String {
        switch author(of: memo) {
        case .me: me?.nickname ?? ""
        case .partner: me?.space.partner?.nickname ?? ""
        }
    }

    /// 작성자 사진 (FR-AUTH-07 AC3). 없으면 글자 아바타
    public func authorPhoto(of memo: Memo) -> ProfilePhotoKey? {
        guard let me else { return nil }
        return author(of: memo) == .me ? .mine(me) : .partner(me)
    }

    public func dateText(of memo: Memo) -> String {
        DuriseoDateText.relative(memo.createdAt, now: now, timeZone: timeZone)
    }
}

public enum PinnedMemosIntent: Sendable {
    case appeared
    case becameActive
    /// 핀을 누르면 고정이 풀린다
    case unpin(Memo)
    /// 메모를 누름: SCR-MEMO-03
    case tapMemo(Memo)
    case tapBack
    case snackbarDismissed
    /// 위 화면이 닫히며 남긴 문구 (D-121)
    case showMessage(String)
}

public enum PinnedMemosEffect: Equatable, Sendable {
    case close
    case openDetail(id: String)
}

@MainActor @Observable
public final class PinnedMemosStore {
    public private(set) var state: PinnedMemosState
    public let effects: AsyncStream<PinnedMemosEffect>

    private let meRepository: any MeRepository
    private let memos: any MemoRepository
    private let clock: any AppClock
    private let effectContinuation: AsyncStream<PinnedMemosEffect>.Continuation
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var observers: [Task<Void, Never>] = []
    @ObservationIgnored private var pending: Set<String> = []

    public init(me: any MeRepository, memos: any MemoRepository, clock: any AppClock, timeZone: TimeZone = .current) {
        meRepository = me
        self.memos = memos
        self.clock = clock
        state = PinnedMemosState(now: clock.now, timeZone: timeZone)
        (effects, effectContinuation) = AsyncStream.makeStream()
    }

    deinit {
        tasks.forEach { $0.cancel() }
        observers.forEach { $0.cancel() }
        effectContinuation.finish()
    }

    public func send(_ intent: PinnedMemosIntent) {
        switch intent {
        case .appeared:
            state.now = clock.now
            startObserving()
            refreshInBackground()
        case .becameActive:
            state.now = clock.now
            refreshInBackground()
        case .unpin(let memo):
            unpin(memo)
        case .tapMemo(let memo):
            effectContinuation.yield(.openDetail(id: memo.id))
        case .tapBack:
            effectContinuation.yield(.close)
        case .snackbarDismissed:
            state.snackbar = nil
        case .showMessage(let text):
            state.snackbar = SnackbarMessage(text)
        }
    }

    /// 당겨서 새로고침. 실패는 조용히 (NFR-OFF-01)
    public func refresh() async {
        try? await memos.refreshPinned()
        state.loaded = true
    }

    private func startObserving() {
        guard observers.isEmpty else { return }
        let meStream = meRepository.observeMe()
        observers.append(Task { [weak self] in
            for await me in meStream {
                self?.state.me = me
            }
        })
        let pinnedStream = memos.observePinned()
        observers.append(Task { [weak self] in
            for await pinned in pinnedStream {
                guard let self else { return }
                state.pinned = pinned
                if !pinned.isEmpty { state.loaded = true }
            }
        })
    }

    private func refreshInBackground() {
        tasks.append(Task { [weak self] in
            await self?.refresh()
        })
    }

    /// 고정 해제 (온라인에서만). 성공하면 저장소가 고정 메모와 목록을 다시 받는다
    private func unpin(_ memo: Memo) {
        guard !pending.contains(memo.id) else { return }
        pending.insert(memo.id)
        let memos = self.memos
        tasks.append(Task { [weak self] in
            var failure: DataError?
            do throws(DataError) {
                try await memos.setPinned(id: memo.id, false)
            } catch {
                failure = error
            }
            guard let self else { return }
            pending.remove(memo.id)
            if let message = failure?.snackbarMessage { state.snackbar = SnackbarMessage(message) }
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
