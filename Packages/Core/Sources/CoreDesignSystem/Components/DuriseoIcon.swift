import SwiftUI

/// 디자인의 아이콘 (Docs `design/icons/`, 24 격자·선 1.8·둥근 끝, tokens `icon`). 템플릿 렌더링이라 색은 `foregroundStyle`로 준다.
public enum DuriseoIcon: String, Sendable {
    /// `tab-calendar.svg`
    case tabCalendar = "TabCalendar"
    /// `tab-memo.svg`
    case tabMemo = "TabMemo"

    public var image: Image {
        Image(rawValue, bundle: .module).renderingMode(.template)
    }
}

/// 이 타깃의 리소스 묶음 (글꼴, 아이콘, 문구). 테스트에서 리소스를 확인할 때 쓴다
enum DesignSystemResources {
    static var bundle: Bundle { .module }
}
