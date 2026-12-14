import Foundation

/// 캘린더 튜토리얼을 이 기기에서 봤는지 (FR-CAL-06 AC4). 서버를 쓰지 않고, 로그아웃·탈퇴·앱 초기화로 지우지 않는다
public protocol TutorialRepository: Sendable {
    /// 아직 안 봤으면 본 것으로 저장하고 true. 이미 봤으면 false (처음 뜰 때 저장, FR-CAL-06 AC4)
    func markCalendarTutorialShownIfFirst() -> Bool
}
