import CoreDesignSystem
import Domain
import FeatureAnniversary
import FeatureCalendar
import FeatureMemo
import FeatureNotification
import FeatureSettings
import SwiftUI

/// 하단 탭 화면과 그 위에 쌓이는 일정 화면(SCR-CAL-02·03), 우리 색상(SCR-SET-03).
/// 기능 모듈끼리는 서로 모르므로 이동은 여기서 잇는다 (docs/ARCHITECTURE.md 1장)
struct MainFlowView: View {
    private enum Route: Hashable {
        case detail(String)
        case new(LocalDate)
        case edit(String)
        case colors
        case anniversaries
        case anniversaryEdit(AnniversaryEditMode)
        case pinnedMemos
        case memoDetail(String)
        case memoEdit(MemoEditMode)
        case notifications
    }

    private let dependencies: MainDependencies
    private let isCovered: Bool
    private let openMenu: () -> Void
    private let tutorialReplays: Int

    @State private var path: [Route] = []
    @State private var calendar: CalendarStore
    @State private var memo: MemoListStore
    /// 위 화면이 닫히며 일정 상세에 남긴 안내 (탭 없는 화면이라 위에서 40)
    @State private var detailMessage: SnackbarMessage?
    @State private var anniversaryMessage: SnackbarMessage?
    @State private var memoDetailMessage: SnackbarMessage?
    @State private var pinnedMemosMessage: SnackbarMessage?
    /// 고른 하단 탭. 위 화면이 닫히며 남긴 문구를 드러난 탭 루트에 보이려고 여기서 갖는다
    @State private var selectedTab = MainTab.initial

    init(dependencies: MainDependencies, isCovered: Bool, tutorialReplays: Int = 0, openMenu: @escaping () -> Void) {
        self.dependencies = dependencies
        self.isCovered = isCovered
        self.tutorialReplays = tutorialReplays
        self.openMenu = openMenu
        _calendar = State(initialValue: dependencies.calendarDependencies.makeStore())
        _memo = State(initialValue: dependencies.memoDependencies.makeListStore())
    }

    var body: some View {
        NavigationStack(path: $path) {
            MainView(calendar: calendar, memo: memo, selected: $selectedTab, isCovered: isCovered || !path.isEmpty)
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: Route.self) { destination(for: $0) }
        }
        // 튜토리얼 다시 보기: 쌓인 화면을 닫고 캘린더 탭으로. 캘린더가 다시 보이면 1단계부터 뜬다 (FR-SET-02 AC5)
        .onChange(of: tutorialReplays) { _, _ in
            path.removeAll()
            selectedTab = .calendar
            calendar.send(.showTutorial)
        }
        // 일정 화면을 쌓아도 캘린더 효과 구독이 끊기지 않게 스택 바깥에 둔다
        .task {
            for await effect in calendar.effects {
                switch effect {
                case .openMenu: openMenu()
                case .openAnniversaries: path.append(.anniversaries)
                case .openEvent(let id): path.append(.detail(id))
                case .newEvent(let date): path.append(.new(date))
                case .openNotifications: path.append(.notifications)
                }
            }
        }
        // 메모 탭 효과도 스택 바깥에서 받는다
        .task {
            for await effect in memo.effects {
                switch effect {
                case .openPinned: path.append(.pinnedMemos)
                case .openDetail(let id): path.append(.memoDetail(id))
                case .openNew: path.append(.memoEdit(.new))
                }
            }
        }
    }

    @ViewBuilder
    private func destination(for route: Route) -> some View {
        switch route {
        case .detail(let id):
            EventDetailView(id: id, dependencies: dependencies.calendarDependencies, message: detailMessage) { effect in
                switch effect {
                case .close(let message): close(count: 1, message: message)
                case .edit(let id): path.append(.edit(id))
                }
            }
        case .new(let date):
            EventEditView(mode: .new(date), dependencies: dependencies.calendarDependencies, onEffect: handleEdit)
        case .edit(let id):
            EventEditView(mode: .edit(id), dependencies: dependencies.calendarDependencies, onEffect: handleEdit)
        case .colors:
            ColorSettingsView(dependencies: settings) { close(count: 1, message: nil) }
        case .anniversaries:
            AnniversaryListView(dependencies: dependencies.anniversaryDependencies, message: anniversaryMessage) { effect in
                switch effect {
                case .close: close(count: 1, message: nil)
                case .openNew: path.append(.anniversaryEdit(.new))
                case .openEdit(let target): path.append(.anniversaryEdit(.edit(target)))
                }
            }
        case .pinnedMemos:
            PinnedMemosView(dependencies: dependencies.memoDependencies, message: pinnedMemosMessage) { effect in
                switch effect {
                case .close: close(count: 1, message: nil)
                case .openDetail(let id): path.append(.memoDetail(id))
                }
            }
        case .memoDetail(let id):
            MemoDetailView(id: id, dependencies: dependencies.memoDependencies, message: memoDetailMessage) { effect in
                switch effect {
                case .close(let message): close(count: 1, message: message)
                case .edit(let target): path.append(.memoEdit(.edit(target)))
                }
            }
        case .notifications:
            NotificationListView(dependencies: dependencies.notificationDependencies) { effect in
                switch effect {
                case .close: close(count: 1, message: nil)
                // 관련 화면을 알림 목록 위에 쌓는다. 설정(SCR-SET-01)은 전체 메뉴를 연다 (D-85)
                case .open(let destination):
                    switch destination {
                    case .event(let id): path.append(.detail(id))
                    case .memo(let id): path.append(.memoDetail(id))
                    case .anniversaries: path.append(.anniversaries)
                    case .settings: openMenu()
                    }
                }
            }
        case .memoEdit(let mode):
            MemoEditView(mode: mode, dependencies: dependencies.memoDependencies) { effect in
                switch effect {
                case .close(let message): close(count: 1, message: message)
                // 수정 중 404: 수정 화면과 아래 상세를 함께 닫는다 (FR-MEMO-03 AC3)
                case .closeAll(let message): close(count: 2, message: message)
                }
            }
        case .anniversaryEdit(let mode):
            AnniversaryEditView(mode: mode, dependencies: dependencies.anniversaryDependencies) { effect in
                switch effect {
                case .close(let message): close(count: 1, message: message)
                }
            }
        }
    }

    private func handleEdit(_ effect: EventEditEffect) {
        switch effect {
        case .close(let message): close(count: 1, message: message)
        // 수정 중 404: 수정 화면과 아래 상세를 함께 닫는다 (FR-CAL-03 AC7)
        case .closeAll(let message): close(count: path.count, message: message)
        case .openColors: path.append(.colors)
        }
    }

    /// 화면을 닫고, 문구가 있으면 드러난 화면에 안내한다 (일정 상세는 위에서 40, 캘린더 홈은 하단 탭 위)
    private func close(count: Int, message: String?) {
        path.removeLast(min(count, path.count))
        guard let message else { return }
        if case .detail = path.last {
            detailMessage = SnackbarMessage(message)
        } else if case .anniversaries = path.last {
            anniversaryMessage = SnackbarMessage(message)
        } else if case .memoDetail = path.last {
            memoDetailMessage = SnackbarMessage(message)
        } else if case .pinnedMemos = path.last {
            pinnedMemosMessage = SnackbarMessage(message)
        } else if path.isEmpty {
            switch selectedTab {
            case .calendar: calendar.send(.showMessage(message))
            case .memo: memo.send(.showMessage(message))
            }
        }
    }

    private var settings: SettingsDependencies {
        SettingsDependencies(auth: dependencies.auth, me: dependencies.me, couple: dependencies.couple, profile: dependencies.profile, socialSignIn: dependencies.socialSignIn, clock: dependencies.clock)
    }
}
