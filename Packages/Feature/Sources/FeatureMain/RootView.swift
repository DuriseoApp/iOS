import Domain
import SwiftUI

/// 앱이 `FeatureMain`에 넘기는 것 (docs/ARCHITECTURE.md 1장). 기능 단위에서 리포지토리 프로토콜이 더해진다.
public struct MainDependencies: Sendable {
    public let networkMonitor: any NetworkMonitor
    public let clock: any AppClock

    public init(networkMonitor: any NetworkMonitor, clock: any AppClock) {
        self.networkMonitor = networkMonitor
        self.clock = clock
    }
}

/// 앱의 맨 바깥 화면. 시작 화면 분기(로그인 여부)는 단위 2에서 더한다.
public struct RootView: View {
    private let dependencies: MainDependencies

    public init(dependencies: MainDependencies) {
        self.dependencies = dependencies
    }

    public var body: some View {
        MainView()
    }
}
