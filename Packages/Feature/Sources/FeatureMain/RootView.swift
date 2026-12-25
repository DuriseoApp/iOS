import CoreCommon
import CoreDesignSystem
import Domain
import FeatureAuth
import FeatureAnniversary
import FeatureCalendar
import FeatureMemo
import FeatureNotification
import FeatureCouple
import FeatureSettings
import SwiftUI

/// 앱이 `FeatureMain`에 넘기는 것 (docs/ARCHITECTURE.md 1장). 기능 단위에서 리포지토리 프로토콜이 더해진다.
public struct MainDependencies: Sendable {
    public let networkMonitor: any NetworkMonitor
    public let clock: any AppClock
    public let auth: any AuthRepository
    public let me: any MeRepository
    public let couple: any CoupleRepository
    public let events: any EventRepository
    public let anniversaries: any AnniversaryRepository
    public let memos: any MemoRepository
    public let notifications: any NotificationRepository
    public let profile: any ProfileRepository
    public let tutorial: any TutorialRepository
    public let socialSignIn: any SocialSignIn

    public init(networkMonitor: any NetworkMonitor, clock: any AppClock, auth: any AuthRepository, me: any MeRepository, couple: any CoupleRepository, events: any EventRepository, anniversaries: any AnniversaryRepository, memos: any MemoRepository, notifications: any NotificationRepository, profile: any ProfileRepository, tutorial: any TutorialRepository, socialSignIn: any SocialSignIn) {
        self.networkMonitor = networkMonitor
        self.clock = clock
        self.auth = auth
        self.me = me
        self.couple = couple
        self.events = events
        self.anniversaries = anniversaries
        self.memos = memos
        self.notifications = notifications
        self.profile = profile
        self.tutorial = tutorial
        self.socialSignIn = socialSignIn
    }

    var coupleDependencies: CoupleDependencies {
        CoupleDependencies(auth: auth, me: me, couple: couple, networkMonitor: networkMonitor, clock: clock)
    }

    var anniversaryDependencies: AnniversaryDependencies {
        AnniversaryDependencies(me: me, anniversaries: anniversaries, couple: couple, clock: clock)
    }

    var notificationDependencies: NotificationDependencies {
        NotificationDependencies(notifications: notifications, events: events, memos: memos, network: networkMonitor, clock: clock)
    }

    var memoDependencies: MemoDependencies {
        MemoDependencies(me: me, memos: memos, clock: clock)
    }

    var calendarDependencies: CalendarDependencies {
        CalendarDependencies(me: me, events: events, anniversaries: anniversaries, notifications: notifications, couple: couple, tutorial: tutorial, clock: clock)
    }
}

/// 앱의 맨 바깥 화면: 로그인 여부와 공간으로 시작 화면(SCR-START-01), 커플 연결(SCR-COUPLE-01), 메인을 고른다
public struct RootView: View {
    private let dependencies: MainDependencies
    @State private var store: RootStore
    @State private var isMenuOpen = false
    /// 늘어날 때마다 캘린더가 튜토리얼을 1단계부터 다시 보여 준다 (FR-SET-02 AC5)
    @State private var tutorialReplays = 0
    @Environment(\.scenePhase) private var scenePhase

    public init(dependencies: MainDependencies) {
        self.dependencies = dependencies
        _store = State(initialValue: RootStore(auth: dependencies.auth, me: dependencies.me))
    }

    /// 아바타가 프로필 사진을 받는 곳 (FR-AUTH-07 AC3)
    private var photoSource: ProfilePhotoSource {
        let profile = dependencies.profile
        return ProfilePhotoSource { key in await profile.photo(key) }
    }

    public var body: some View {
        Group {
            switch store.route {
            case .start(let sessionReplaced):
                StartView(auth: dependencies.auth, socialSignIn: dependencies.socialSignIn, sessionReplaced: sessionReplaced) { destination in
                    store.signedIn(newMember: destination == .coupleConnect)
                }
            case .coupleConnect:
                CoupleFlowView(dependencies: dependencies, showsBack: false) { outcome in
                    switch outcome {
                    case .main: store.showMain()
                    case .signedOut: store.signedOut()
                    case .back: break
                    }
                }
            case .main:
                // 연결 완료 시트가 떠 있으면 튜토리얼은 닫힌 뒤에 뜬다 (FR-CAL-06 AC1)
                MainFlowView(dependencies: dependencies, isCovered: isMenuOpen || store.showsLinkedSheet, tutorialReplays: tutorialReplays) { isMenuOpen = true }
                    .overlay {
                        if store.showsLinkedSheet {
                            LinkedSheetView(dependencies: dependencies.coupleDependencies)
                        }
                    }
                    .animation(.easeOut(duration: 0.2), value: store.showsLinkedSheet)
            }
        }
        .id(store.routeID)
        .environment(\.personColors, store.personColors)
        .environment(\.profilePhotos, photoSource)
        .onChange(of: store.route) { _, route in
            if route != .main { isMenuOpen = false }
        }
        .onChange(of: scenePhase) { old, phase in
            if old == .background, phase == .active { store.becameActive() }
        }
        .fullScreenCover(isPresented: $isMenuOpen) {
            MenuFlowView(dependencies: dependencies) { outcome in
                isMenuOpen = false
                switch outcome {
                case .closed: break
                case .switchedAccount(let isNewUser): store.signedIn(newMember: isNewUser)
                case .signedOut: store.signedOut()
                case .replayTutorial: tutorialReplays += 1
                }
            }
            .environment(\.personColors, store.personColors)
            .environment(\.profilePhotos, photoSource)
        }
        .task { store.launched() }
    }
}

/// SCR-COUPLE-01 → 02·03, 게스트는 계정 화면(연동 뒤 01로 돌아옴, D-79). 전체 메뉴(단위 3-2)도 같이 쓴다
struct CoupleFlowView: View {
    enum Outcome: Equatable {
        /// 혼자 시작·연결됨 → 캘린더
        case main
        case signedOut
        /// 앞 화면으로 (전체 메뉴에서 들어왔을 때)
        case back
    }

    private enum Destination: Hashable {
        case inviteCreate
        case inviteEnter
        case account
    }

    let dependencies: MainDependencies
    let showsBack: Bool
    let onOutcome: (Outcome) -> Void
    @State private var path: [Destination] = []

    var body: some View {
        NavigationStack(path: $path) {
            ConnectView(showsBack: showsBack, dependencies: dependencies.coupleDependencies) { effect in
                switch effect {
                case .back: onOutcome(.back)
                case .openInviteCreate: path.append(.inviteCreate)
                case .openInviteEnter: path.append(.inviteEnter)
                case .startSolo: onOutcome(.main)
                case .openAccountForLink: path.append(.account)
                case .signedOut: onOutcome(.signedOut)
                }
            }
            .navigationDestination(for: Destination.self) { destination in
                switch destination {
                case .inviteCreate:
                    InviteCreateView(dependencies: dependencies.coupleDependencies) { effect in
                        switch effect {
                        case .back: path.removeLast()
                        case .linked: onOutcome(.main)
                        case .copyToPasteboard: break
                        }
                    }
                case .inviteEnter:
                    InviteEnterView(dependencies: dependencies.coupleDependencies) { effect in
                        switch effect {
                        case .back: path.removeLast()
                        case .linked: onOutcome(.main)
                        case .scheduleRateLimitEnd: break
                        }
                    }
                case .account:
                    AccountView(auth: dependencies.auth, me: dependencies.me, socialSignIn: dependencies.socialSignIn, fromCouple: true) { effect in
                        switch effect {
                        case .back, .returnToCouple: path.removeLast()
                        case .signedOut: onOutcome(.signedOut)
                        case .switchedAccount: onOutcome(.main)
                        case .requestSocialToken: break
                        }
                    }
                }
            }
        }
    }
}
