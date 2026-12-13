// 둘이서 iOS 앱 진입점 (docs/ARCHITECTURE.md 1장).
import CoreDesignSystem
import FeatureMain
import SwiftUI

@main
struct DuriseoApp: App {
    @State private var container = AppContainer()

    init() {
        DuriseoFonts.register()
    }

    var body: some Scene {
        WindowGroup {
            RootView(dependencies: container.mainDependencies)
                // Google·카카오 로그인 뒤 돌아온 URL (단위 2 결정 5·6)
                .onOpenURL { url in container.socialSignIn.handle(url) }
        }
    }
}
