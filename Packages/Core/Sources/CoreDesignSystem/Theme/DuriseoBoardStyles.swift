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
