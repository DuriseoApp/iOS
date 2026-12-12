// FeatureMain: 앱의 첫 화면 분기, 하단 탭, 모든 feature 화면 연결(내비게이션)
// 키트 단계의 빈 모듈이에요. 실제 내용은 docs/PLAN.md의 작업 단위에서 채워요.

import SwiftUI

/// 앱의 맨 바깥 화면. 단위 1에서 하단 탭(캘린더·메모, D-30)으로 바꿔요.
public struct RootView: View {
    public init() {}

    public var body: some View {
        Color.clear
    }
}

public enum FeatureMainModule {
    public static let name = "FeatureMain"
}
