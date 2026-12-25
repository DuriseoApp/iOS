import CoreDesignSystem
import Domain
import FeatureCouple
import FeatureSettings
import SwiftUI
import UIKit

/// 전체 메뉴(SCR-SET-01) 흐름: 계정, 내 프로필(SCR-SET-04), 오픈소스 라이선스(SCR-SET-05), 우리 색상(SCR-SET-03), 연결 정보, 커플 연결(SCR-COUPLE-01~03).
/// 기능 모듈끼리는 서로 모르므로 이동은 여기서 잇는다 (docs/ARCHITECTURE.md 1장)
struct MenuFlowView: View {
    enum Outcome: Equatable {
        /// 닫기, 혼자 시작하기, 연결됨(캘린더 위에 연결 완료 시트가 저절로 뜬다)
        case closed
        case signedOut
        /// 그 계정으로 로그인 (FR-AUTH-03 AC3)
        case switchedAccount(isNewUser: Bool)
        /// 정보 › 튜토리얼 다시 보기: 메뉴를 닫고 캘린더에서 1단계부터 (FR-SET-02 AC5)
        case replayTutorial
    }

    private enum Destination: Hashable {
        case account
        /// SCR-SET-04 내 프로필 (단위 8-1)
        case profileEdit
        case colors
        case connectionInfo
        case coupleConnect
        case inviteCreate
        case inviteEnter
        /// 커플 연결(게스트)의 [로그인하고 연결하기] (D-79)
        case accountForCouple
        /// SCR-SET-05 오픈소스 라이선스 (단위 8-2)
        case licenses
    }

    let dependencies: MainDependencies
    let onOutcome: (Outcome) -> Void
    @State private var menu: MenuStore
    @State private var path: [Destination] = []
    @Environment(\.openURL) private var openURL

    init(dependencies: MainDependencies, onOutcome: @escaping (Outcome) -> Void) {
        self.dependencies = dependencies
        self.onOutcome = onOutcome
        _menu = State(initialValue: MenuStore(auth: dependencies.auth, me: dependencies.me, couple: dependencies.couple, clock: dependencies.clock))
    }

    var body: some View {
        NavigationStack(path: $path) {
            MenuView(store: menu)
                .navigationDestination(for: Destination.self) { destination(for: $0) }
        }
        // 다른 화면을 띄워도 메뉴의 효과 구독이 끊기지 않게 스택 바깥에 둔다
        .task {
            for await effect in menu.effects {
                switch effect {
                case .openAccount: path.append(.account)
                case .openProfileEdit: path.append(.profileEdit)
                case .openColors: path.append(.colors)
                case .openConnectionInfo: path.append(.connectionInfo)
                case .openCoupleConnect: path.append(.coupleConnect)
                case .close: onOutcome(.closed)
                case .signedOut: onOutcome(.signedOut)
                case .replayTutorial: onOutcome(.replayTutorial)
                case .openLicenses: path.append(.licenses)
                case .openURL(let url): openURL(url)
                case .openMail(let url):
                    // 메일 앱이 없으면(지웠으면) 열지 못한다 → 다이얼로그 (D-150)
                    openURL(url) { accepted in
                        if !accepted { menu.send(.mailUnavailable) }
                    }
                case .copy(let text):
                    // 복사 안내는 기기에 맡긴다 (스낵바 없음, 게스트 ID 복사와 같음)
                    UIPasteboard.general.string = text
                }
            }
        }
    }

    private var settings: SettingsDependencies {
        SettingsDependencies(auth: dependencies.auth, me: dependencies.me, couple: dependencies.couple, profile: dependencies.profile, socialSignIn: dependencies.socialSignIn, clock: dependencies.clock)
    }

    private func pop() {
        if !path.isEmpty { path.removeLast() }
    }

    @ViewBuilder
    private func destination(for destination: Destination) -> some View {
        switch destination {
        case .account, .accountForCouple:
            AccountView(auth: dependencies.auth, me: dependencies.me, socialSignIn: dependencies.socialSignIn, fromCouple: destination == .accountForCouple) { effect in
                switch effect {
                case .back, .returnToCouple: pop()
                case .signedOut: onOutcome(.signedOut)
                case .switchedAccount(let isNewUser): onOutcome(.switchedAccount(isNewUser: isNewUser))
                case .requestSocialToken: break
                }
            }
        case .licenses:
            LicensesView { pop() }
        case .profileEdit:
            ProfileEditView(dependencies: settings) { pop() }
        case .colors:
            ColorSettingsView(dependencies: settings) { pop() }
        case .connectionInfo:
            ConnectionInfoView(dependencies: settings) { effect in
                switch effect {
                case .back: pop()
                case .openInviteCreate: path.append(.inviteCreate)
                case .openInviteEnter: path.append(.inviteEnter)
                }
            }
        case .coupleConnect:
            // 앞 화면(전체 메뉴·연결 정보)이 있어 뒤로 버튼이 있다 (D-96)
            ConnectView(showsBack: true, dependencies: dependencies.coupleDependencies) { effect in
                switch effect {
                case .back: pop()
                case .openInviteCreate: path.append(.inviteCreate)
                case .openInviteEnter: path.append(.inviteEnter)
                case .startSolo: onOutcome(.closed)
                case .openAccountForLink: path.append(.accountForCouple)
                case .signedOut: onOutcome(.signedOut)
                }
            }
        case .inviteCreate:
            InviteCreateView(dependencies: dependencies.coupleDependencies) { effect in
                switch effect {
                case .back: pop()
                case .linked: onOutcome(.closed)
                case .copyToPasteboard: break
                }
            }
        case .inviteEnter:
            InviteEnterView(dependencies: dependencies.coupleDependencies) { effect in
                switch effect {
                case .back: pop()
                case .linked: onOutcome(.closed)
                case .scheduleRateLimitEnd: break
                }
            }
        }
    }
}
