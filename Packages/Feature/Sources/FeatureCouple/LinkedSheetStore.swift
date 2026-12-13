import CoreDesignSystem
import Domain
import Foundation
import Observation

/// SCR-COUPLE-04 연결 완료 시트 (FR-COUPLE-02~04·06, D-93·D-98)
public struct LinkedSheetState: Equatable, Sendable {
    public enum Choice: Equatable, Sendable {
        case keep
        case drop
    }

    public var me: Me?
    /// 시트에서 고른 처음 만난 날. [시작하기]에서 서버에 저장한다 (D-98)
    public var pickedDate: LocalDate?
    /// 처음 열면 [가져오기]가 미리 선택돼 있다 (D-76)
    public var choice: Choice = .keep
    public var isDatePickerOpen = false
    public var isDropDialogOpen = false
    public var isLoading = false
    public var snackbar: SnackbarMessage?

    public init(me: Me? = nil, pickedDate: LocalDate? = nil, choice: Choice = .keep, isDatePickerOpen: Bool = false, isDropDialogOpen: Bool = false, isLoading: Bool = false, snackbar: SnackbarMessage? = nil) {
        self.me = me
        self.pickedDate = pickedDate
        self.choice = choice
        self.isDatePickerOpen = isDatePickerOpen
        self.isDropDialogOpen = isDropDialogOpen
        self.isLoading = isLoading
        self.snackbar = snackbar
    }

    public var partnerName: String { me?.space.partner?.nickname ?? "" }
    /// 혼자 쓴 기록이 있음 = 가져오기 대기 (기록이 없으면 시트를 닫을 수 있다, FR-COUPLE-03 AC4)
    public var hasRecords: Bool { me?.space.importPending == true }
    public var counts: ImportCounts { me?.space.importCounts ?? ImportCounts(events: 0, anniversaries: 0, memos: 0) }
    /// 칸에 보일 날짜: 고른 날짜, 없으면 공간에 이미 있는 날짜 (FR-COUPLE-04 AC4)
    public var shownDate: LocalDate? { pickedDate ?? me?.space.startDate }
    /// 공간에 날짜가 이미 있으면 [나중에 하기]를 숨긴다
    public var showsLater: Bool { me?.space.startDate == nil }
}

public enum LinkedSheetIntent: Sendable {
    case tapDateField
    case dateSaved(LocalDate)
    case dismissDatePicker
    case tapLater
    case choose(LinkedSheetState.Choice)
    case tapStart
    case confirmDrop
    case cancelDrop
    case tapClose
    case snackbarDismissed
}

@MainActor @Observable
public final class LinkedSheetStore {
    public private(set) var state = LinkedSheetState()

    private let couple: any CoupleRepository
    private let meRepository: any MeRepository
    @ObservationIgnored private var observeTask: Task<Void, Never>?
    @ObservationIgnored private var requestTask: Task<Void, Never>?

    public init(couple: any CoupleRepository, me: any MeRepository) {
        self.couple = couple
        meRepository = me
        let stream = me.observeMe()
        observeTask = Task { [weak self] in
            for await me in stream {
                self?.receive(me)
            }
        }
    }

    deinit {
        observeTask?.cancel()
        requestTask?.cancel()
    }

    /// 요청 중에는 그때의 값을 얼려 시트가 흔들리지 않게 한다. 공간이 바뀌면 화면 안 선택을 처음으로 (Android 결정 19·21)
    private func receive(_ me: Me?) {
        guard !state.isLoading else { return }
        if me?.space.id != state.me?.space.id {
            state.pickedDate = nil
            state.choice = .keep
            state.isDatePickerOpen = false
            state.isDropDialogOpen = false
        }
        state.me = me
    }

    public func send(_ intent: LinkedSheetIntent) {
        switch intent {
        case .tapDateField:
            state.isDatePickerOpen = true
        case .dateSaved(let date):
            // 칸만 채운다. 서버에는 [시작하기]에서 (D-98)
            state.pickedDate = date
            state.isDatePickerOpen = false
        case .dismissDatePicker:
            state.isDatePickerOpen = false
        case .tapLater:
            state.pickedDate = nil
        case .choose(let choice):
            state.choice = choice
        case .tapStart:
            if state.hasRecords && state.choice == .drop {
                state.isDropDialogOpen = true
            } else {
                start()
            }
        case .confirmDrop:
            state.isDropDialogOpen = false
            start()
        case .cancelDrop:
            state.isDropDialogOpen = false
        case .tapClose:
            // 기록이 없을 때만 닫을 수 있다 (FR-COUPLE-03 AC4)
            guard !state.hasRecords, !state.isLoading else { return }
            let me = meRepository
            requestTask = Task { await me.acknowledgeSpace() }
        case .snackbarDismissed:
            state.snackbar = nil
        }
    }

    /// [시작하기] 순서: 날짜 → 가져오기 결정 → 확인 기록 (API 4.4의 9단계, D-98). 실패하면 멈추고 시트를 둔다
    private func start() {
        guard !state.isLoading, let me = state.me else { return }
        state.isLoading = true
        let couple = self.couple
        let meRepository = self.meRepository
        let date = state.pickedDate
        let decision: Bool? = me.space.importPending ? (state.choice == .keep) : nil
        requestTask = Task { [weak self] in
            var failure: DataError?
            var refreshAfter = false
            do throws(DataError) {
                if let date {
                    try await couple.updateStartDate(date)
                }
                if let decision {
                    do throws(DataError) {
                        try await couple.decideImport(decision)
                    } catch {
                        // 이미 정해짐(해제와 겹친 경우 포함): 정한 것으로 보고 넘어간 뒤 내 정보를 다시 읽는다 (D-103)
                        guard case .api(let api) = error, api.knownCode == .noImportPending else { throw error }
                        refreshAfter = true
                    }
                }
                await meRepository.acknowledgeSpace()
                if refreshAfter { await meRepository.refreshMe() }
            } catch {
                failure = error
            }
            guard let self else { return }
            state.isLoading = false
            if let failure {
                // NOT_COUPLE은 초기화가 화면을 옮긴다. 세션 끊김도 안내하지 않는다
                if case .api(let api) = failure, api.knownCode == .notCouple { return }
                if let message = failure.snackbarMessage { state.snackbar = SnackbarMessage(message) }
            } else {
                state.pickedDate = nil
                state.choice = .keep
            }
        }
    }

    func waitForRequest() async {
        await requestTask?.value
    }
}
