import CoreDesignSystem
import Domain
import Foundation
import Observation

/// 메모 작성자 (D-57: 닉네임 + 사람 색 점)
public enum MemoAuthor: Equatable, Sendable {
    case me
    case partner
}

/// SCR-MEMO-01 메모 목록 상태 (FR-MEMO-01·05·06)
public struct MemoListState: Equatable, Sendable {
    public var me: Me?
    /// 고른 보기 (기본 최신순, FR-MEMO-01 AC1)
    public var view: MemoView = .newest
    /// 고른 보기의 기기 저장 목록
    public var page: MemoPage = .empty
    /// 고정 메모 전체, 최근 고정순
    public var pinned: [Memo] = []
    /// 고른 보기의 첫 페이지를 한 번이라도 받았는지 (빈 안내를 그 뒤에만 보인다)
    public var loaded = false
    /// 작성일 표기의 "오늘" 기준 (NFR-TIME-02)
    public var now: Date
    public var timeZone: TimeZone
    public var snackbar: SnackbarMessage?

    public init(now: Date, timeZone: TimeZone) {
        self.now = now
        self.timeZone = timeZone
    }

    /// 고정 영역에 보이는 핀 카드: 최근 고정 3개까지 (FR-MEMO-05 AC2·AC3)
    public var visiblePins: [Memo] { Array(pinned.prefix(MemoRules.visiblePins)) }
    /// 고정이 4개 이상이면 [고정 메모 전체 보기 (N) ›]
    public var showsMorePins: Bool { pinned.count > MemoRules.visiblePins }
    /// 즐겨찾기 보기가 비었을 때만 안내한다 (SCREENS SCR-MEMO-01 "즐겨찾기 없음")
    public var showsFavoritesEmpty: Bool { view == .favorites && loaded && page.items.isEmpty }

    public func author(of memo: Memo) -> MemoAuthor {
        memo.authorId == me?.id ? .me : .partner
    }

    /// 작성자 닉네임 (D-57). 상대가 없으면(해제 뒤 남은 메모) 빈 문자열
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

public enum MemoListIntent: Sendable {
    /// 메모 탭이 보이게 됐다 (탭으로 들어오거나 위 화면이 닫힘)
    case appeared
    case becameActive
    case selectView(MemoView)
    case reachedEnd
    case togglePin(Memo)
    case toggleFavorite(Memo)
    /// 메모를 누름: SCR-MEMO-03
    case tapMemo(Memo)
    /// FAB: SCR-MEMO-04 새로 추가
    case tapAdd
    case tapMorePins
    case snackbarDismissed
    /// 위 화면이 닫히며 남긴 문구
    case showMessage(String)
}

public enum MemoListEffect: Equatable, Sendable {
    /// SCR-MEMO-02 고정 메모 전체
    case openPinned
    /// SCR-MEMO-03 메모 상세
    case openDetail(id: String)
    /// SCR-MEMO-04 새로 추가
    case openNew
}

@MainActor @Observable
public final class MemoListStore {
    public private(set) var state: MemoListState
    public let effects: AsyncStream<MemoListEffect>

    private let meRepository: any MeRepository
    private let memos: any MemoRepository
    private let clock: any AppClock
    private let effectContinuation: AsyncStream<MemoListEffect>.Continuation
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    @ObservationIgnored private var observers: [Task<Void, Never>] = []
    @ObservationIgnored private var pageObserver: Task<Void, Never>?
    @ObservationIgnored private var observing = false
    @ObservationIgnored private var loadingMore = false
    /// 요청 중인 메모 (같은 버튼을 두 번 보내지 않게)
    @ObservationIgnored private var pending: Set<String> = []

    public init(me: any MeRepository, memos: any MemoRepository, clock: any AppClock, timeZone: TimeZone = .current) {
        meRepository = me
        self.memos = memos
        self.clock = clock
        state = MemoListState(now: clock.now, timeZone: timeZone)
        (effects, effectContinuation) = AsyncStream.makeStream()
    }

    deinit {
        tasks.forEach { $0.cancel() }
        observers.forEach { $0.cancel() }
        pageObserver?.cancel()
        effectContinuation.finish()
    }

    public func send(_ intent: MemoListIntent) {
        switch intent {
        case .appeared, .becameActive:
            // 들어올 때·앱으로 돌아올 때 다시 불러온다 (Q-27)
            state.now = clock.now
            startObserving()
            refreshInBackground()
        case .selectView(let view):
            guard view != state.view else { return }
            state.view = view
            state.loaded = false
            observePage()
            refreshInBackground()
        case .reachedEnd:
            loadMore()
        case .togglePin(let memo):
            write(memo) { (memos: any MemoRepository) async throws(DataError) in
                try await memos.setPinned(id: memo.id, !memo.isPinned)
            }
        case .toggleFavorite(let memo):
            write(memo) { (memos: any MemoRepository) async throws(DataError) in
                try await memos.setFavorite(id: memo.id, !memo.isFavorite)
            }
        case .tapMemo(let memo):
            effectContinuation.yield(.openDetail(id: memo.id))
        case .tapAdd:
            effectContinuation.yield(.openNew)
        case .tapMorePins:
            guard state.showsMorePins else { return }
            effectContinuation.yield(.openPinned)
        case .snackbarDismissed:
            state.snackbar = nil
        case .showMessage(let text):
            state.snackbar = SnackbarMessage(text)
        }
    }

    /// 당겨서 새로고침. 지금 보기의 첫 페이지와 고정 메모를 다시 받는다. 실패·오프라인은 안내하지 않고 저장된 목록 그대로 (NFR-OFF-01, D-112와 같은 방식)
    public func refresh() async {
        let memos = self.memos
        let view = state.view
        try? await memos.refresh(view)
        try? await memos.refreshPinned()
        if state.view == view { state.loaded = true }
    }

    private func startObserving() {
        guard !observing else { return }
        observing = true
        let meStream = meRepository.observeMe()
        observers.append(Task { [weak self] in
            for await me in meStream {
                self?.state.me = me
            }
        })
        let pinnedStream = memos.observePinned()
        observers.append(Task { [weak self] in
            for await pinned in pinnedStream {
                self?.state.pinned = pinned
            }
        })
        observePage()
    }

    /// 고른 보기의 기기 저장 목록을 구독한다. 보기를 바꾸면 다시 구독한다
    private func observePage() {
        pageObserver?.cancel()
        let view = state.view
        let stream = memos.observe(view)
        pageObserver = Task { [weak self] in
            for await page in stream {
                guard let self, state.view == view else { return }
                state.page = page
                if !page.items.isEmpty { state.loaded = true }
            }
        }
    }

    private func refreshInBackground() {
        tasks.append(Task { [weak self] in
            await self?.refresh()
        })
    }

    private func loadMore() {
        guard state.page.hasMore, !loadingMore else { return }
        loadingMore = true
        let memos = self.memos
        let view = state.view
        tasks.append(Task { [weak self] in
            try? await memos.loadMore(view)
            self?.loadingMore = false
        })
    }

    /// 고정·즐겨찾기 (온라인에서만, NFR-OFF-02). 실패하면 공통 문구로 안내한다 (오프라인 "인터넷 연결이 필요해요", 없는 메모는 공통 오류, D-121)
    private func write(_ memo: Memo, _ work: @escaping @Sendable (any MemoRepository) async throws(DataError) -> Void) {
        guard !pending.contains(memo.id) else { return }
        pending.insert(memo.id)
        let memos = self.memos
        tasks.append(Task { [weak self] in
            var failure: DataError?
            do throws(DataError) {
                try await work(memos)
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
