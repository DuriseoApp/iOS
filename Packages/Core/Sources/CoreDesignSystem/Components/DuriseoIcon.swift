import Domain
import SwiftUI

/// 디자인의 아이콘 (Docs `design/icons/`, 24 격자·선 1.8·둥근 끝, tokens `icon`). 템플릿 렌더링이라 색은 `foregroundStyle`로 준다.
public enum DuriseoIcon: String, Sendable {
    /// `tab-calendar.svg`
    case tabCalendar = "TabCalendar"
    /// `tab-memo.svg`
    case tabMemo = "TabMemo"
    /// 사람 (`Menu.dc.html` 계정 행, `Main.dc.html` 게스트 버튼)
    case person = "Person"
    /// 정보: 원 + 느낌표 (게스트 안내 배너)
    case info = "Info"
    /// 메뉴 행 화살표 (선 2)
    case chevronRight = "ChevronRight"
    /// 뒤로 가기 (`Account.dc.html` 앱바)
    case back = "Back"
    /// 닫기 (`Menu.dc.html` 앱바)
    case close = "Close"
    /// 체크 (선 2.2, 로그인 카드)
    case check = "Check"
    /// 전체 메뉴 가로줄 3개 (`Calendar.dc.html` 앱바)
    case menu = "Menu"
    /// 초대코드 만들기 (표 + 더하기, `Connect.dc.html` 41행)
    case ticketPlus = "TicketPlus"
    /// 초대코드 입력하기 (키보드, `Connect.dc.html` 53행)
    case keyboard = "Keyboard"
    /// 남은 시간 (시계, `InviteCreate.dc.html`)
    case clock = "Clock"
    /// 코드 복사
    case copy = "Copy"
    /// 공유하기
    case share = "Share"
    /// 붙여넣기 (`InviteEnter.dc.html`)
    case paste = "Paste"
    /// 달력 (처음 만난 날 칸, 하단 탭 달력과 같은 모양)
    case calendar = "Calendar"
    /// 연도·월 선택 열기 ⌄ / 닫기 ⌃ (선 2)
    case chevronDown = "ChevronDown"
    case chevronUp = "ChevronUp"
    /// 이전 달·이전 연도 (선 2)
    case chevronLeft = "ChevronLeft"
    /// 오류 줄 (원 + 느낌표, 선 2)
    case errorCircle = "ErrorCircle"
    /// 우리 색상 행 (팔레트, `Menu.dc.html` 102행)
    case palette = "Palette"
    /// 연결 정보 행 (고리, `Menu.dc.html` 120행)
    case link = "Link"
    /// 아직 없음 원 안 더하기, 캘린더 FAB (선 2)
    case plus = "Plus"
    /// 알림 버튼 (`Calendar.dc.html` 46행)
    case bell = "Bell"
    /// 매년 반복 줄 (돌아가는 두 화살표, `AnniversaryEdit.dc.html` 39행)
    case `repeat` = "Repeat"
    /// 핀 꺼짐·켜짐 (`Memo.dc.html` 핀 버튼, 켜짐은 채움, design-system "아이콘")
    case pin = "Pin"
    case pinFill = "PinFill"
    /// 즐겨찾기 별 꺼짐·켜짐 (`Memo.dc.html` 별 버튼)
    case star = "Star"
    case starFill = "StarFill"
    /// 메모 (접힌 모서리 종이, `Notifications.dc.html` 종류 아이콘)
    case memo = "Memo"
    /// 카메라 (`ProfileEdit.dc.html` 카메라 버튼·[사진 찍기])
    case camera = "Camera"
    /// 앨범 (`ProfileEdit.dc.html` [앨범에서 선택])
    case album = "Album"
    /// 연필 (`Menu.dc.html` 아바타 배지, 선 2)
    case pencil = "Pencil"

    public var image: Image {
        Image(rawValue, bundle: .module).renderingMode(.template)
    }
}

/// 시작 화면 로고 112×72 (`design/logo/duriseo-mark-start.svg`). 브랜드 고정색이라 템플릿이 아니다
public enum DuriseoLogo {
    public static var start: Image {
        Image("StartLogo", bundle: .module).renderingMode(.original)
    }

    /// 작은 마크 (`design/logo/duriseo-mark.svg`, 프로필 카드 34×22·연결 상태 40×28)
    public static var mark: Image {
        Image("Mark", bundle: .module).renderingMode(.original)
    }
}

/// 이 타깃의 리소스 묶음 (글꼴, 아이콘, 문구). 테스트에서 리소스를 확인할 때 쓴다
enum DesignSystemResources {
    static var bundle: Bundle { .module }
}

/// 공지·업데이트 팝업의 기본 이미지 4종 (`design/illustrations/popup-*.svg`, D-181). 브랜드 고정색이라 템플릿이 아니다
public enum DuriseoPopupArt {
    public static func image(_ preset: PopupPreset) -> Image {
        let name: String
        switch preset {
        case .maintenance: name = "PopupMaintenance"
        case .error: name = "PopupError"
        case .update: name = "PopupUpdate"
        case .notice: name = "PopupNotice"
        }
        return Image(name, bundle: .module).renderingMode(.original)
    }
}
