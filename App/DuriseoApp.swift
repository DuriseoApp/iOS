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
        }
    }
}
