import SwiftUI

/// 토큰에 없고 design-system.md가 "보드 값"으로 정한 글자 스타일 (화면에 숫자를 직접 쓰지 않으려고 여기 모은다)
public extension DuriseoTextStyle {
    /// 시작 화면 소개 17 / 400 / 행간 1.55 (design-system "시작 화면")
    static let startIntro = DuriseoTextStyle(size: 17, lineHeight: 26.35, weight: 400, relativeTo: .headline)
    /// 기능 칩 13 / 500
    static let chip = DuriseoTextStyle(size: 13, lineHeight: 18, weight: 500, relativeTo: .footnote)
    /// "간편하게 시작하기", 메뉴 행 값 13 / 400
    static let footnote = DuriseoTextStyle(size: 13, lineHeight: 18, weight: 400, relativeTo: .footnote)
    /// 게스트 설명·동의 문구·기존 계정 안내 12 / 400 / 행간 1.6
    static let note = DuriseoTextStyle(size: 12, lineHeight: 19.2, weight: 400, relativeTo: .caption)
    /// "또는" 구분선 12 / 400
    static let divider = DuriseoTextStyle(size: 12, lineHeight: 16, weight: 400, relativeTo: .caption)
    /// 메뉴 행 글자 16 / 500 (design-system "메뉴 행")
    static let menuRow = DuriseoTextStyle(size: 16, lineHeight: 24, weight: 500, relativeTo: .body)
    /// 로그아웃 15 / 600 (메뉴 행, 계정 화면 맨 아래)
    static let actionText = DuriseoTextStyle(size: 15, lineHeight: 22, weight: 600, relativeTo: .subheadline)
    /// 탈퇴하기 13 / 500
    static let subtleAction = DuriseoTextStyle(size: 13, lineHeight: 18, weight: 500, relativeTo: .footnote)
    /// 정보 행 라벨 14 / 400
    static let infoLabel = DuriseoTextStyle(size: 14, lineHeight: 22, weight: 400, relativeTo: .callout)
    /// 정보 행 값 15 / 600
    static let infoValue = DuriseoTextStyle(size: 15, lineHeight: 22, weight: 600, relativeTo: .subheadline)
    /// 로그인 카드 제목 16 / 700
    static let cardTitle = DuriseoTextStyle(size: 16, lineHeight: 24, weight: 700, relativeTo: .body)
    /// 연동 직후 상태 문구 13 / 400 / 행간 1.6
    static let statusNote = DuriseoTextStyle(size: 13, lineHeight: 20.8, weight: 400, relativeTo: .footnote)
    /// 게스트 ID 값 13 / 600
    static let guestID = DuriseoTextStyle(size: 13, lineHeight: 18, weight: 600, relativeTo: .footnote)
    /// "최근 사용" 배지 11 / 16 / 600
    static let badge = DuriseoTextStyle(size: 11, lineHeight: 16, weight: 600, relativeTo: .caption2)
}

/// 토큰에 없는 보드 수치 (design-system.md의 각 절)
public enum DuriseoBoard {
    /// 앱바 아이콘 버튼 48×48 (`Menu.dc.html` 20행, `Account.dc.html` 19행, `Calendar.dc.html` 45행)
    public static let iconButton: CGFloat = 48

    /// design-system "시작 화면"
    public enum Start {
        public static let topPadding: CGFloat = 96
        public static let groupSpacing: CGFloat = 28
        public static let logoSize = CGSize(width: 112, height: 72)
        public static let chipPadding = EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12)
        public static let guestIcon: CGFloat = 20
        /// "최근 사용" 배지: 위 −9, 오른쪽 14, 안쪽 위아래 2·좌우 8
        public static let badgeOffset = CGSize(width: -14, height: -9)
        public static let badgePadding = EdgeInsets(top: 2, leading: 8, bottom: 2, trailing: 8)
        /// "간편하게 시작하기" 아래, "또는" 위, 동의 문구 위에 더 띄우는 값
        public static let extraGap: CGFloat = 4
        public static let consentExtraGap: CGFloat = 6
    }

    /// design-system "메뉴 행"·"정보 행"·"로그인 카드"
    public enum Menu {
        public static let mainRowHeight: CGFloat = 56
        public static let rowHeight: CGFloat = 52
        public static let rowIcon: CGFloat = 22
        public static let rowIconGap: CGFloat = 14
        public static let chevron: CGFloat = 18
        public static let sectionTitleGap: CGFloat = 2
        public static let subtleActionHeight: CGFloat = 44
        public static let accountBottomPadding: CGFloat = 28
        public static let accountTopPadding: CGFloat = 8
        public static let cardIcon: CGFloat = 22
        public static let statusPadding = EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14)
        public static let cardSpacing: CGFloat = 14
    }
}

/// 커플 연결 화면의 보드 값 (design-system "연결 방법 카드", "초대코드 패널", "초대코드 입력 칸", "연결 완료 시트", "처음 만난 날 선택 시트")
public extension DuriseoTextStyle {
    /// 화면 제목 26 / 1.35 / 700 / -0.01em (`Connect.dc.html`·`InviteCreate.dc.html`·`InviteEnter.dc.html` h1)
    static let pageTitle = DuriseoTextStyle(size: 26, lineHeight: 35.1, weight: 700, letterSpacingEm: -0.01, relativeTo: .title)
    /// 화면 설명 15 / 1.6 (h1 아래 p)
    static let pageBody = DuriseoTextStyle(size: 15, lineHeight: 24, weight: 400, relativeTo: .body)
    /// 연결 카드 제목 20 / 700
    static let connectCardTitle = DuriseoTextStyle(size: 20, lineHeight: 28, weight: 700, relativeTo: .title2)
    /// 연결 카드 부제 14
    static let connectCardBody = DuriseoTextStyle(size: 14, lineHeight: 21, weight: 400, relativeTo: .callout)
    /// 시트 제목 22 / 1.35 / 700 / -0.01em
    static let sheetTitle = DuriseoTextStyle(size: 22, lineHeight: 29.7, weight: 700, letterSpacingEm: -0.01, relativeTo: .title2)
    /// 큰 버튼 글자 16 / 700 ([시작하기], [저장], [연결 확인하기])
    static let primaryButton = DuriseoTextStyle(size: 16, lineHeight: 22, weight: 700, relativeTo: .body)
    /// 새 코드 안내 13 / 1.5 / 600
    static let renewedNote = DuriseoTextStyle(size: 13, lineHeight: 19.5, weight: 600, relativeTo: .footnote)
    /// [코드 새로 만들기] 14 / 500 밑줄
    static let linkButton = DuriseoTextStyle(size: 14, lineHeight: 20, weight: 500, relativeTo: .callout)
    /// 남은 시간·안내 13 / 500
    static let codeMeta = DuriseoTextStyle(size: 13, lineHeight: 18, weight: 400, relativeTo: .footnote)
    /// 오류 줄 13 / 18 / 600 (design-system "초대코드 입력 오류 줄")
    static let errorLine = DuriseoTextStyle(size: 13, lineHeight: 18, weight: 600, relativeTo: .footnote)
    /// 날짜 칸 15 / 500, 요일 머리 12 / 600
    static let calendarDay = DuriseoTextStyle(size: 15, lineHeight: 20, weight: 500, relativeTo: .body)
    static let weekdayHeader = DuriseoTextStyle(size: 12, lineHeight: 16, weight: 600, relativeTo: .caption)
    /// 월 칩 14 / 500
    static let monthChip = DuriseoTextStyle(size: 14, lineHeight: 20, weight: 500, relativeTo: .callout)
}

public extension DuriseoBoard {
    enum Couple {
        /// 두 원 그림 164×56, 원 지름 52
        public static let marks = CGSize(width: 164, height: 56)
        public static let connectCardMinHeight: CGFloat = 136
        public static let connectCardPadding = EdgeInsets(top: 20, leading: 22, bottom: 20, trailing: 22)
        public static let iconTile: CGFloat = 48
        public static let soloRowMinHeight: CGFloat = 72
        public static let soloRowPadding: CGFloat = 18
        public static let soloCircle: CGFloat = 40
        public static let arrow: CGFloat = 22
        /// 초대코드 칸 42×56 / 입력 칸 높이 58
        public static let codeBox = CGSize(width: 42, height: 56)
        public static let entryBoxHeight: CGFloat = 58
        public static let panelPadding = EdgeInsets(top: 24, leading: 20, bottom: 20, trailing: 20)
        public static let panelSpacing: CGFloat = 14
        public static let statusPadding = EdgeInsets(top: 16, leading: 18, bottom: 16, trailing: 18)
        public static let statusRadius: CGFloat = 18
        /// 큰 버튼 모서리 16 (`radius-md` 14와 다른 보드 값)
        public static let bigButtonRadius: CGFloat = 16
        public static let bottomBarPadding = EdgeInsets(top: 16, leading: 24, bottom: 32, trailing: 24)
        public static let pageTopPadding: CGFloat = 12
        public static let pageSpacing: CGFloat = 28
        /// 만들기 카드의 아이콘 상자 면 rgba(255,255,255,0.18), 부제 글자 0.88 (`Connect.dc.html` 40·47행)
        public static let brandTileOpacity: Double = 0.18
        public static let brandSubtitleOpacity: Double = 0.88
        public static let metaIcon: CGFloat = 16
        public static let metaGap: CGFloat = 6
        /// 대기 카드 점: 바깥 20(`brand-100`), 안 8 (`InviteCreate.dc.html` 54행)
        public static let statusDotOuter: CGFloat = 20
        public static let statusDotInner: CGFloat = 8
        /// 새 코드 안내: 안쪽 10·14, 모서리 12, 13 / 1.5 / 600 `ink-700` (42행)
        public static let renewedPadding = EdgeInsets(top: 10, leading: 14, bottom: 10, trailing: 14)
        public static let tightGap: CGFloat = 2
    }

    enum Sheet {
        public static let padding = EdgeInsets(top: 10, leading: 24, bottom: 28, trailing: 24)
        public static let handle = CGSize(width: 36, height: 4)
        public static let linkedSpacing: CGFloat = 22
        public static let dateSpacing: CGFloat = 16
        public static let dayCircle: CGFloat = 36
        public static let dayRowHeight: CGFloat = 40
        public static let weekdayRowHeight: CGFloat = 28
        public static let monthChipHeight: CGFloat = 40
        public static let yearMinWidth: CGFloat = 88
        public static let smallIcon: CGFloat = 18
        public static let navIcon: CGFloat = 20
    }
}
