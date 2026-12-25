// 둘이서 iOS 앱 진입점 (docs/ARCHITECTURE.md 1장).
import CoreAds
import CoreDesignSystem
import FeatureMain
import SwiftUI

@main
struct DuriseoApp: App {
    @State private var container = AppContainer()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        DuriseoFonts.register()
    }

    var body: some Scene {
        WindowGroup {
            RootView(dependencies: container.mainDependencies)
                // 광고 세 곳 (FR-AD). 광고를 끈 빌드는 SDK를 시작하지 않고 광고 자리도 없다 (D-195)
                .environment(\.adsSettings, container.adsSettings)
                // Google·카카오 로그인 뒤 돌아온 URL (단위 2 결정 5·6)
                .onOpenURL { url in container.socialSignIn.handle(url) }
                // 공지·업데이트 팝업: 실행 때 확인하고 모든 화면 위 창에 띄운다 (D-178)
                .task {
                    AdsSDK.startIfEnabled(container.adsSettings)
                    container.appPopups.start()
                }
        }
        .onChange(of: scenePhase) { old, phase in
            // 앱으로 돌아올 때 다시 확인한다 (D-178)
            if old == .background, phase == .active { container.appPopups.returned() }
        }
    }
}
