import Testing
@testable import FeatureNotification

/// 키트: 모듈이 빌드되고 테스트가 도는지만 확인해요. 단위 테스트가 생기면 지워요.
@Test("키트: 모듈이 빌드된다") func moduleBuilds() {
    #expect(FeatureNotificationModule.name == "FeatureNotification")
}
