// 둘이서 iOS 앱 진입점. 의존성 조립(AppContainer)은 단위 1에서 이 타깃에 만들어요 (docs/ARCHITECTURE.md 1장).
import FeatureMain
import SwiftUI

@main
struct DuriseoApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}
