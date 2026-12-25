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
    /// "광고" 배지 11 / 16 / 700 (`AdDemoMemo.dc.html` 97행)
    static let adBadge = DuriseoTextStyle(size: 11, lineHeight: 16, weight: 700, relativeTo: .caption2)
    /// 메모 광고 카드 광고주 이름 12 / 400 (`AdDemoMemo.dc.html` 97행)
    static let adAdvertiser = DuriseoTextStyle(size: 12, lineHeight: 16, weight: 400, relativeTo: .caption)
    /// 광고 설명 13 / 400 (메모 카드 한 줄)
    static let adBody = DuriseoTextStyle(size: 13, lineHeight: 18, weight: 400, relativeTo: .footnote)
    /// 기념일 광고 카드 설명 13 / 행간 1.5 (`AdDemoAnniversaries.dc.html` 80행)
    static let adBodyLarge = DuriseoTextStyle(size: 13, lineHeight: 19.5, weight: 400, relativeTo: .footnote)
    /// 기념일 광고 카드 행동 버튼 14 / 700 (`AdDemoAnniversaries.dc.html` 81행)
    static let adActionLarge = DuriseoTextStyle(size: 14, lineHeight: 20, weight: 700, relativeTo: .callout)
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
        /// 앱 정보 카드: 안쪽 위아래 20·좌우 16, 사이 6, 마크 36×25 (`Menu.dc.html` 144~145행)
        public static let appInfoPadding = EdgeInsets(top: 20, leading: 16, bottom: 20, trailing: 16)
        public static let appInfoGap: CGFloat = 6
        public static let appInfoMark = CGSize(width: 36, height: 25)
        /// 오픈소스 라이선스 펼친 칸: 안쪽 16, 모서리 12, 아래 16 (design-system "오픈소스 라이선스 목록")
        public static let licenseBodyPadding: CGFloat = 16
        public static let licenseBodyBottom: CGFloat = 16
        public static let licenseRowGap: CGFloat = 12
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

public extension DuriseoBoard {
    /// design-system "프로필 카드·연결 상태 카드", `Menu.dc.html` 39~66행, `ConnectionInfo.dc.html` 32~68행
    enum Profile {
        public static let cardPadding = EdgeInsets(top: 22, leading: 16, bottom: 16, trailing: 16)
        public static let cardSpacing: CGFloat = 18
        public static let avatar: CGFloat = 72
        public static let avatarFont: CGFloat = 24
        public static let nameMaxWidth: CGFloat = 120
        public static let middleMinWidth: CGFloat = 64
        public static let middleTop: CGFloat = 22
        public static let middleGap: CGFloat = 6
        public static let mark = CGSize(width: 34, height: 22)
        public static let tagDot: CGFloat = 8
        public static let tagGap: CGFloat = 5
        public static let colorDot: CGFloat = 14
        public static let colorDotGap: CGFloat = 4
        public static let colorDotsTrailing: CGFloat = 10
        public static let plusIcon: CGFloat = 26
        public static let dashedGap = CGSize(width: 48, height: 4)
        /// 연결 상태 카드
        public static let statusPadding = EdgeInsets(top: 24, leading: 16, bottom: 20, trailing: 16)
        public static let statusAvatar: CGFloat = 56
        public static let statusAvatarFont: CGFloat = 20
        public static let statusMiddle: CGFloat = 72
        public static let statusMark = CGSize(width: 40, height: 28)
        public static let pillPadding = EdgeInsets(top: 4, leading: 12, bottom: 4, trailing: 12)
        public static let pillCheck: CGFloat = 14
        /// 연결 정보 화면의 [연결 해제] 높이 52·모서리 16, 혼자 사용 중 카드
        public static let unlinkHeight: CGFloat = 52
        public static let inviteCardMinHeight: CGFloat = 88
        public static let inviteCardPadding = EdgeInsets(top: 18, leading: 20, bottom: 18, trailing: 20)
        public static let inviteTile: CGFloat = 44
        public static let enterRowMinHeight: CGFloat = 64
    }

    /// design-system "우리 색상", `ColorSettings.dc.html`
    enum Colors {
        public static let previewPadding: CGFloat = 16
        public static let previewSpacing: CGFloat = 12
        public static let previewAvatar: CGFloat = 28
        public static let previewAvatarFont: CGFloat = 12
        public static let previewAvatarOverlap: CGFloat = -6
        public static let previewDot: CGFloat = 5
        public static let previewDotGap: CGFloat = 3
        public static let eventHeight: CGFloat = 40
        public static let eventTimeWidth: CGFloat = 38
        public static let eventSpacing: CGFloat = 6
        /// 일정 대상 알약 안쪽 2·6·2·8 (155행)
        public static let whoPadding = EdgeInsets(top: 2, leading: 6, bottom: 2, trailing: 8)
        public static let targetHeight: CGFloat = 112
        public static let soloTargetHeight: CGFloat = 64
        public static let targetCircle: CGFloat = 36
        public static let targetCircleFont: CGFloat = 14
        public static let swatch: CGFloat = 44
        public static let swatchRowGap: CGFloat = 14
        public static let swatchCheck: CGFloat = 20
        public static let ringInner: CGFloat = 3
        public static let ringOuter: CGFloat = 2
        public static let sectionSpacing: CGFloat = 22
        public static let pagePadding = EdgeInsets(top: 4, leading: 20, bottom: 28, trailing: 20)
    }
}

public extension DuriseoTextStyle {
    /// 프로필 이름 16 / 700, 연결 상태 이름 15 / 700
    static let profileName = DuriseoTextStyle(size: 16, lineHeight: 22, weight: 700, relativeTo: .body)
    static let statusName = DuriseoTextStyle(size: 15, lineHeight: 22, weight: 700, relativeTo: .subheadline)
    /// 태그 "나·상대" 12 / 600
    static let tag = DuriseoTextStyle(size: 12, lineHeight: 16, weight: 600, relativeTo: .caption)
    /// D+N 14 / 700
    static let dday = DuriseoTextStyle(size: 14, lineHeight: 20, weight: 700, relativeTo: .callout)
    /// 프로필 카드 버튼 14 / 600~700
    static let smallButton = DuriseoTextStyle(size: 14, lineHeight: 20, weight: 600, relativeTo: .callout)
    /// 연결 상태 알약 13 / 700
    static let pill = DuriseoTextStyle(size: 13, lineHeight: 18, weight: 700, relativeTo: .footnote)
    /// 혼자 사용 중 안내 14 / 1.6, 초대 카드 제목 17 / 700
    static let soloIntro = DuriseoTextStyle(size: 14, lineHeight: 22.4, weight: 400, relativeTo: .callout)
    static let inviteCardTitle = DuriseoTextStyle(size: 17, lineHeight: 24, weight: 700, relativeTo: .headline)
    /// 미리보기 요일 11, 날짜 14
    static let previewWeekday = DuriseoTextStyle(size: 11, lineHeight: 14, weight: 400, relativeTo: .caption2)
    static let previewDay = DuriseoTextStyle(size: 14, lineHeight: 18, weight: 500, relativeTo: .callout)
}

/// 캘린더 홈의 보드 값 (`Calendar.dc.html`, SCREENS SCR-CAL-01, design-system "하단 탭"·"스낵바")
public extension DuriseoTextStyle {
    /// 앱바 "우리 둘"·"나의 캘린더" 16 / 700
    static let calendarTitle = DuriseoTextStyle(size: 16, lineHeight: 22, weight: 700, relativeTo: .body)
    /// 앱바 "함께한 지 D+N"·"기념일" 12 / 600
    static let calendarLink = DuriseoTextStyle(size: 12, lineHeight: 16, weight: 600, relativeTo: .caption)
    /// 요일 행 12 / 600
    static let weekday = DuriseoTextStyle(size: 12, lineHeight: 16, weight: 600, relativeTo: .caption)
    /// 날짜 숫자 15 (접힘·펼침 같음, D-171). 굵기는 칸 상태로 바꾼다
    static let dayNumber = DuriseoTextStyle(size: 15, lineHeight: 20, weight: 500, relativeTo: .subheadline)
    /// 펼친 칸 막대·"+N" 10 / 16 / 600
    static let dayBar = DuriseoTextStyle(size: 10, lineHeight: 16, weight: 600, relativeTo: .caption2)
    /// 일정 카드 시간 13 / 600
    static let eventTime = DuriseoTextStyle(size: 13, lineHeight: 18, weight: 600, relativeTo: .footnote)
    /// 일정 카드 제목 15 / 600
    static let eventTitle = DuriseoTextStyle(size: 15, lineHeight: 22, weight: 600, relativeTo: .subheadline)
    /// 일정 카드 메모 13 / 1.5
    static let eventNote = DuriseoTextStyle(size: 13, lineHeight: 19.5, weight: 400, relativeTo: .footnote)
    /// 사람 태그·펼친 줄 시간·대상 12 / 600
    static let personTag = DuriseoTextStyle(size: 12, lineHeight: 16, weight: 600, relativeTo: .caption)
    /// 펼친 줄 제목 14 / 600
    static let eventRowTitle = DuriseoTextStyle(size: 14, lineHeight: 20, weight: 600, relativeTo: .callout)
    /// "+ 이 날에 추가하기" 14 / 600
    static let addOnDay = DuriseoTextStyle(size: 14, lineHeight: 20, weight: 600, relativeTo: .callout)
    /// "연도와 월" 휠의 가운데 값 22 / 700 (`Calendar.dc.html` 264행. iOS 기본 휠은 줄마다 같은 글자를 쓴다)
    static let wheelValue = DuriseoTextStyle(size: 22, lineHeight: 30, weight: 700, relativeTo: .title2)
}

public extension DuriseoBoard {
    enum CalendarHome {
        /// 앱바: 왼쪽 20, 오른쪽 8, 아바타 32·글자 13·겹침 8·흰 테두리 2, 제목 묶음 사이 12
        public static let appBarPadding = EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 8)
        public static let avatar: CGFloat = 32
        public static let avatarFont: CGFloat = 13
        public static let avatarOverlap: CGFloat = 8
        public static let avatarRing: CGFloat = 2
        public static let titleGap: CGFloat = 12
        public static let linkChevron: CGFloat = 14
        public static let linkGap: CGFloat = 2
        /// 월 제목 줄 56, 제목 뒤 6, 이전·다음 버튼 36·아이콘 20, 사이 2
        public static let monthRowHeight: CGFloat = 56
        public static let monthTitleTrailing: CGFloat = 6
        public static let monthButton: CGFloat = 36
        public static let monthIcon: CGFloat = 20
        public static let monthButtonGap: CGFloat = 2
        /// 요일 행 28, 달력 좌우 8
        public static let weekdayRowHeight: CGFloat = 28
        public static let gridPadding: CGFloat = 8
        /// 칸 높이 52 ↔ 88, 날짜 원 34 ↔ 26 (D-163), 위 4, 원과 점 사이 3 ↔ 4
        public static let cellCollapsed: CGFloat = 52
        public static let cellExpanded: CGFloat = 88
        public static let circleCollapsed: CGFloat = 34
        public static let circleExpanded: CGFloat = 26
        public static let cellTop: CGFloat = 4
        public static let cellGapCollapsed: CGFloat = 3
        public static let cellGapExpanded: CGFloat = 4
        /// 오늘 테두리 1.5
        public static let todayRing: CGFloat = 1.5
        /// 점 5, 사이 3, 줄 높이 6
        public static let dot: CGFloat = 5
        public static let dotGap: CGFloat = 3
        public static let dotRow: CGFloat = 6
        /// 펼친 칸 막대: 칸 좌우 2 안쪽(D-172), 높이 16, 모서리 4, 안쪽 3, 사이 2, 많으면 2개 + "+N"
        public static let barInset: CGFloat = 2
        public static let barHeight: CGFloat = 16
        public static let barRadius: CGFloat = 4
        public static let barPadding: CGFloat = 3
        public static let barGap: CGFloat = 2
        public static let maxBars = 2
        /// 손잡이 칸 24 (손잡이 36×4)
        public static let handleArea: CGFloat = 24
        /// 선택한 날 제목 줄: 좌우 20, 아래 10, 배지 안쪽 2·8, 사이 8
        public static let dayHeaderPadding = EdgeInsets(top: 0, leading: 20, bottom: 10, trailing: 20)
        public static let badgePadding = EdgeInsets(top: 2, leading: 8, bottom: 2, trailing: 8)
        /// 빈 안내: 위아래 16, 사이 4, 링크 안쪽 10
        public static let emptyPadding: CGFloat = 16
        public static let emptyGap: CGFloat = 4
        public static let addLinkPadding: CGFloat = 10
        /// 목록: 좌우 20, 카드 사이 8(펼친 줄 6), 바닥 여백 88(펼침 80)
        public static let listPadding: CGFloat = 20
        public static let cardGap: CGFloat = 8
        public static let rowGap: CGFloat = 6
        public static let listBottom: CGFloat = 88
        public static let listBottomExpanded: CGFloat = 80
        /// 일정 카드: 안쪽 14·16, 사이 14, 시간 칸 38(위 1), 글자 사이 3
        public static let cardPadding = EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16)
        public static let cardSpacing: CGFloat = 14
        public static let timeWidth: CGFloat = 38
        public static let timeTop: CGFloat = 1
        public static let cardTextGap: CGFloat = 3
        /// 사람 태그: 안쪽 3·7·3·9, 점 8, 사이 5, 테두리 1
        public static let tagPadding = EdgeInsets(top: 3, leading: 7, bottom: 3, trailing: 9)
        public static let tagDot: CGFloat = 8
        public static let tagGap: CGFloat = 5
        /// 펼친 줄: 높이 44, 안쪽 14, 사이 10, 모서리 12, 표시 8, 시간 칸 34
        public static let rowHeight: CGFloat = 44
        public static let rowPadding: CGFloat = 14
        public static let rowSpacing: CGFloat = 10
        public static let rowRadius: CGFloat = 12
        public static let rowMark: CGFloat = 8
        public static let rowTimeWidth: CGFloat = 34
        /// FAB 아이콘 26. 하단 탭 위 20(바닥에서 100), 스낵바가 있으면 탭 위 81(바닥에서 161). 스낵바는 탭 위 16(바닥에서 96)
        public static let fabIcon: CGFloat = 26
        public static let fabBottom: CGFloat = 20
        public static let fabBottomWithSnackbar: CGFloat = 81
        public static let fabTrailing: CGFloat = 20
        public static let snackbarBottom: CGFloat = 16
        /// "연도와 월" 시트: 휠 사이 8, 휠 높이 220(줄 44 × 5)
        public static let wheelGap: CGFloat = 8
        public static let wheelHeight: CGFloat = 220
        /// 끌어서 펼치기·접기: 이 속도(pt/초) 이상이면 그 방향으로 맞춘다. 옆으로 쓸어 달 바꾸기는 50pt 넘게 쓸거나 같은 속도로 튕기면
        public static let flingVelocity: CGFloat = 600
        public static let swipeDistance: CGFloat = 50
    }
}

/// 일정 상세·작성의 보드 값 (`EventDetail.dc.html`, `AddEvent.dc.html`, SCREENS SCR-CAL-02·03)
public extension DuriseoTextStyle {
    /// 일정 상세 제목 24 / 1.35 / 700, 자간 -0.01em (design-system "일정 상세 제목". 토큰에 없는 보드 값)
    static let eventDetailTitle = DuriseoTextStyle(size: 24, lineHeight: 32.4, weight: 700, letterSpacingEm: -0.01, relativeTo: .title2)
    /// 앱바 "수정"·"저장" 16 / 700
    static let appBarAction = DuriseoTextStyle(size: 16, lineHeight: 22, weight: 700, relativeTo: .body)
    /// 알림 칩 14 (고르면 600, 아니면 500)
    static let reminderChip = DuriseoTextStyle(size: 14, lineHeight: 20, weight: 500, relativeTo: .callout)
    /// 상세 메모 15 / 1.6
    static let eventMemo = DuriseoTextStyle(size: 15, lineHeight: 24, weight: 400, relativeTo: .body)
    /// 작성 화면 제목 칸 17
    static let titleInput = DuriseoTextStyle(size: 17, lineHeight: 24, weight: 400, relativeTo: .headline)
    /// 날짜·시간 칩 15 / 600
    static let dateChip = DuriseoTextStyle(size: 15, lineHeight: 22, weight: 600, relativeTo: .subheadline)
    /// 대상 칸 15 (고르면 700, 아니면 500)
    static let whoBox = DuriseoTextStyle(size: 15, lineHeight: 22, weight: 500, relativeTo: .subheadline)
    /// 작성 화면 행 글자 15
    static let formRow = DuriseoTextStyle(size: 15, lineHeight: 22, weight: 400, relativeTo: .subheadline)
}

public extension DuriseoBoard {
    enum EventDetail {
        /// 본문: 위 4, 좌우 20, 아래 28, 묶음 사이 20, 제목 묶음 사이 10
        public static let bodyPadding = EdgeInsets(top: 4, leading: 20, bottom: 28, trailing: 20)
        public static let sectionGap: CGFloat = 20
        public static let titleGap: CGFloat = 10
        /// 대상 알약: 안쪽 3·8·3·10, 점 8, 사이 5
        public static let whoPadding = EdgeInsets(top: 3, leading: 8, bottom: 3, trailing: 10)
        public static let whoDot: CGFloat = 8
        public static let whoGap: CGFloat = 5
        /// 정보 묶음: 모서리 16, 줄 최소 52(작성 줄 56), 안쪽 14·16(작성 줄 12·16), 사이 12, 아이콘 20(위 1), 이름 칸 52
        public static let infoRadius: CGFloat = 16
        public static let rowMinHeight: CGFloat = 52
        public static let authorRowMinHeight: CGFloat = 56
        public static let rowPadding = EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16)
        public static let authorRowPadding = EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16)
        public static let rowSpacing: CGFloat = 12
        public static let rowIcon: CGFloat = 20
        public static let labelWidth: CGFloat = 52
        /// 메모: 제목과 사이 8, 안쪽 14·16, 모서리 14
        public static let memoGap: CGFloat = 8
        public static let memoPadding = EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16)
        public static let memoRadius: CGFloat = 14
        /// 내 알림: 제목과 칩 사이 10, 제목 아이콘 16·사이 6, 칩 높이 40·좌우 14·사이 8
        public static let reminderGap: CGFloat = 10
        public static let reminderIcon: CGFloat = 16
        public static let reminderIconGap: CGFloat = 6
        public static let chipHeight: CGFloat = 40
        public static let chipPadding: CGFloat = 14
        public static let chipGap: CGFloat = 8
        /// 삭제 줄: 안쪽 12·20·32, 버튼 높이 52, 모서리 14
        public static let deleteBarPadding = EdgeInsets(top: 12, leading: 20, bottom: 32, trailing: 20)
        public static let deleteHeight: CGFloat = 52
        public static let deleteRadius: CGFloat = 14
        /// 앱바 글자 버튼: 높이 48, 좌우 14. 앱바 좌우 8
        public static let textButtonPadding: CGFloat = 14
        public static let appBarPadding: CGFloat = 8
        /// 탭이 없는 화면의 스낵바: 위에서 40 (사용자 결정 2026-11-06)
        public static let snackbarTop: CGFloat = 40
    }

    enum EventEdit {
        /// 본문: 위 8, 좌우 20, 아래 24, 묶음 사이 20, 이름과 칸 사이 8
        public static let bodyPadding = EdgeInsets(top: 8, leading: 20, bottom: 24, trailing: 20)
        public static let sectionGap: CGFloat = 20
        public static let labelGap: CGFloat = 8
        /// 제목 칸: 높이 52, 좌우 16, 모서리 14
        public static let inputHeight: CGFloat = 52
        public static let inputPadding: CGFloat = 16
        public static let inputRadius: CGFloat = 14
        /// 색상 변경 링크: 높이 36, 왼쪽 10, 아이콘 16, 사이 4
        public static let colorLinkHeight: CGFloat = 36
        public static let colorLinkLeading: CGFloat = 10
        public static let colorLinkIcon: CGFloat = 16
        public static let colorLinkGap: CGFloat = 4
        /// 대상 칸: 높이 48, 모서리 14, 사이 8(두 칸 사이도 8), 점 14, 체크 16, 고르면 테두리 2
        public static let whoHeight: CGFloat = 48
        public static let whoRadius: CGFloat = 14
        public static let whoGap: CGFloat = 6
        public static let whoColumnGap: CGFloat = 8
        public static let whoDot: CGFloat = 14
        public static let whoCheck: CGFloat = 16
        public static let whoSelectedBorder: CGFloat = 2
        /// 읽기 전용 대상: 높이 36, 좌우 12, 모서리 12, 점 10, 사이 6, 안내와 사이 10
        public static let readOnlyHeight: CGFloat = 36
        public static let readOnlyPadding: CGFloat = 12
        public static let readOnlyRadius: CGFloat = 12
        public static let readOnlyDot: CGFloat = 10
        public static let readOnlyGap: CGFloat = 6
        public static let readOnlyNoteGap: CGFloat = 10
        /// 일정 묶음: 모서리 16, 줄 56, 왼쪽 16·오른쪽 10(날짜 줄), 이름 아이콘 20·사이 12, 종료 이름 왼쪽 32
        public static let boxRadius: CGFloat = 16
        public static let rowHeight: CGFloat = 56
        public static let rowLeading: CGFloat = 16
        public static let dateRowTrailing: CGFloat = 10
        public static let rowIcon: CGFloat = 20
        public static let rowIconGap: CGFloat = 12
        public static let endLabelLeading: CGFloat = 32
        /// 날짜·시간 칩: 높이 36, 좌우 10, 모서리 10, 사이 6, 오류 테두리 1.5
        public static let chipHeight: CGFloat = 36
        public static let chipPadding: CGFloat = 10
        public static let chipRadius: CGFloat = 10
        public static let chipGap: CGFloat = 6
        public static let chipErrorBorder: CGFloat = 1.5
        /// 종료 오류 줄: 안쪽 0·16·12·48, 아이콘 16, 사이 6
        public static let errorPadding = EdgeInsets(top: 0, leading: 48, bottom: 12, trailing: 16)
        public static let errorIcon: CGFloat = 16
        public static let errorGap: CGFloat = 6
        /// 메모 칸: 안쪽 14·16, 두 줄 높이
        public static let memoPadding = EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16)
        public static let memoMinHeight: CGFloat = 76
        /// 알림 보내기 카드: 안쪽 14·16, 모서리 16, 사이 12, 글자 사이 2
        public static let notifyPadding = EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16)
        public static let notifyRadius: CGFloat = 16
        public static let notifyGap: CGFloat = 12
        public static let notifyTextGap: CGFloat = 2
        /// 알림 시트: 제목과 설명 사이 6, 칩 위 4·아래 8
        public static let sheetTitleGap: CGFloat = 6
        public static let sheetChipsPadding = EdgeInsets(top: 4, leading: 0, bottom: 8, trailing: 0)
        /// 두 번 누르기 간격 (D-173 "플랫폼 기본값": UIKit은 값을 내주지 않아 Android `ViewConfiguration` 기본 300ms와 맞춘다)
        public static let doubleTapInterval: TimeInterval = 0.3
    }
}

/// 캘린더 홈의 기념일 표시 (`Calendar.dc.html` 301~355행)
public extension DuriseoBoard.CalendarHome {
    /// 날짜 칸 고리 6, 선 1.5
    static let ring: CGFloat = 6
    static let ringWidth: CGFloat = 1.5
    /// 펼친 목록 줄의 기념일 표시 고리 선 2
    static let rowRingWidth: CGFloat = 2
    /// 기념일 카드의 D+N 알약 (사람 태그와 같은 안쪽, 점 없음)
    static let dayNumberTagPadding = EdgeInsets(top: 3, leading: 9, bottom: 3, trailing: 9)
}

/// 기념일 목록의 보드 값 (`Anniversaries.dc.html`, SCREENS SCR-ANNIV-01)
public extension DuriseoTextStyle {
    /// 함께한 날 카드 D+N 26 / 32 / 700
    static let togetherDay = DuriseoTextStyle(size: 26, lineHeight: 32, weight: 700, relativeTo: .title)
    /// 날짜 블록 월 11 / 600
    static let dateBlockMonth = DuriseoTextStyle(size: 11, lineHeight: 14, weight: 600, relativeTo: .caption2)
    /// 날짜 블록 일 18 / 22 / 700
    static let dateBlockDay = DuriseoTextStyle(size: 18, lineHeight: 22, weight: 700, relativeTo: .headline)
}

public extension DuriseoBoard {
    enum Anniversary {
        /// 본문: 위 4, 좌우 20, 아래 28, 묶음 사이 24
        public static let bodyPadding = EdgeInsets(top: 4, leading: 20, bottom: 28, trailing: 20)
        public static let sectionGap: CGFloat = 24
        /// 함께한 날 카드: 안쪽 22·20, 모서리 24, 사이 16, 겹친 원 56×38, 글자 사이 2
        public static let cardPadding = EdgeInsets(top: 22, leading: 20, bottom: 22, trailing: 20)
        public static let cardRadius: CGFloat = 24
        public static let cardGap: CGFloat = 16
        public static let marks = CGSize(width: 56, height: 38)
        public static let cardTextGap: CGFloat = 2
        /// 처음 만난 날 안내 카드: 안쪽 20, 사이 14, 글 사이 4, 버튼 높이 44·좌우 18·모서리 12
        public static let noticePadding: CGFloat = 20
        public static let noticeGap: CGFloat = 14
        public static let noticeTextGap: CGFloat = 4
        public static let actionHeight: CGFloat = 44
        public static let actionPadding: CGFloat = 18
        public static let actionRadius: CGFloat = 12
        /// 목록: 제목과 사이 6, 줄 안쪽 위아래 12, 사이 14, 날짜 블록 48×52·모서리 14, 글 사이 3, 점 7·사이 6
        public static let listGap: CGFloat = 6
        public static let rowPadding: CGFloat = 12
        public static let rowSpacing: CGFloat = 14
        public static let dateBlock = CGSize(width: 48, height: 52)
        public static let dateBlockRadius: CGFloat = 14
        public static let rowTextGap: CGFloat = 3
        public static let metaDot: CGFloat = 7
        public static let metaGap: CGFloat = 6
        /// D-N 배지: 안쪽 4·10
        public static let badgePadding = EdgeInsets(top: 4, leading: 10, bottom: 4, trailing: 10)
        /// 빈 화면: 위 72·아래 24, 사이 14, 원 72, 아이콘 32
        public static let emptyTop: CGFloat = 72
        public static let emptyBottom: CGFloat = 24
        public static let emptyGap: CGFloat = 14
        public static let emptyCircle: CGFloat = 72
        public static let emptyIcon: CGFloat = 32
        /// 지난 기념일 행 높이 52, 펼침 화살표 20, 항목 › 18
        public static let pastRowHeight: CGFloat = 52
        public static let pastChevron: CGFloat = 20
        public static let itemChevron: CGFloat = 18
    }
}

/// 직접 기념일 작성·수정의 보드 값 (`AnniversaryEdit.dc.html`, SCREENS SCR-ANNIV-02)
public extension DuriseoBoard {
    enum AnniversaryEdit {
        /// 본문: 위 8, 좌우 20, 아래 28, 묶음 사이 24
        public static let bodyPadding = EdgeInsets(top: 8, leading: 20, bottom: 28, trailing: 20)
        public static let sectionGap: CGFloat = 24
        /// 이름표와 입력 칸 사이 8, 입력 칸 높이 52, 좌우 16, 모서리 14
        public static let labelGap: CGFloat = 8
        public static let inputHeight: CGFloat = 52
        public static let inputPadding: CGFloat = 16
        public static let inputRadius: CGFloat = 14
        /// 날짜·매년 반복 상자: 모서리 16, 줄 높이 56, 좌우 16, 아이콘 20, 아이콘과 글 사이 12. 매년 반복 줄은 위아래 10
        public static let boxRadius: CGFloat = 16
        public static let rowHeight: CGFloat = 56
        public static let rowPadding: CGFloat = 16
        public static let yearlyVertical: CGFloat = 10
        public static let rowIcon: CGFloat = 20
        public static let rowIconGap: CGFloat = 12
        /// [기념일 삭제]: 높이 52, 모서리 16
        public static let deleteHeight: CGFloat = 52
        public static let deleteRadius: CGFloat = 16
    }
}

public extension DuriseoTextStyle {
    /// 핀 카드 제목 17 / 1.4 / 700 (`Memo.dc.html`)
    static let memoCardTitle = DuriseoTextStyle(size: 17, lineHeight: 23.8, weight: 700, relativeTo: .headline)
    /// 핀 카드 미리보기·빈 안내 14 / 1.6 (`Memo.dc.html`, `PinnedAll.dc.html`)
    static let memoPreview = DuriseoTextStyle(size: 14, lineHeight: 22.4, weight: 400, relativeTo: .subheadline)
    /// 고정 없음 상자 13 / 1.6
    static let memoNote = DuriseoTextStyle(size: 13, lineHeight: 20.8, weight: 400, relativeTo: .footnote)
}

/// 메모 목록·고정 메모 전체의 보드 값 (`Memo.dc.html`, `PinnedAll.dc.html`, SCREENS SCR-MEMO-01·02)
public extension DuriseoBoard {
    enum MemoList {
        /// 앱바: 높이 64, 왼쪽 20, 오른쪽 8, 제목 22 / 700
        public static let appBarPadding = EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 8)
        /// 본문: 위 4, 좌우 20, 아래 120(FAB에 가리지 않게), 묶음 사이 24
        public static let bodyPadding = EdgeInsets(top: 4, leading: 20, bottom: 120, trailing: 20)
        public static let sectionGap: CGFloat = 24
        /// 고정 영역: 줄 사이 10, 제목 핀 18과 사이 6
        public static let pinSectionGap: CGFloat = 10
        public static let headerIcon: CGFloat = 18
        public static let headerIconGap: CGFloat = 6
        /// 고정 없음 상자: 안쪽 16, 모서리 16, 점선 1
        public static let emptyPinsPadding: CGFloat = 16
        public static let emptyPinsRadius: CGFloat = 16
        public static let emptyPinsDash: [CGFloat] = [4, 3]
        /// 핀 카드: 안쪽 위 14·오른쪽 6·아래 16·왼쪽 16, 모서리 20, 줄 사이 6, 본문 오른쪽 10, 제목·미리보기 사이 4
        public static let cardPadding = EdgeInsets(top: 14, leading: 16, bottom: 16, trailing: 6)
        public static let cardRadius: CGFloat = 20
        public static let cardGap: CGFloat = 6
        public static let cardTextTrailing: CGFloat = 10
        public static let cardTextGap: CGFloat = 4
        /// 작성자 아바타 24 · 글자 11, 아바타와 글 사이 8
        public static let avatar: CGFloat = 24
        public static let avatarFont: CGFloat = 11
        public static let avatarGap: CGFloat = 8
        /// 핀·별 버튼 44, 아이콘 20
        public static let toggleButton: CGFloat = 44
        public static let toggleIcon: CGFloat = 20
        /// [고정 메모 전체 보기]: 높이 44, 모서리 14, 화살표 16, 사이 4
        public static let moreHeight: CGFloat = 44
        public static let moreRadius: CGFloat = 14
        public static let moreIcon: CGFloat = 16
        public static let moreGap: CGFloat = 4
        /// 전체 메모: 줄 사이 6. 칩 줄 위 6·아래 4, 칩 사이 8, 칩 높이 36·좌우 14, 별 14·사이 4
        public static let listGap: CGFloat = 6
        public static let chipRowPadding = EdgeInsets(top: 6, leading: 0, bottom: 4, trailing: 0)
        public static let chipGap: CGFloat = 8
        public static let chipHeight: CGFloat = 36
        public static let chipPadding: CGFloat = 14
        public static let chipIcon: CGFloat = 14
        public static let chipIconGap: CGFloat = 4
        /// 즐겨찾기 없음·고정 없음(전체 화면): 위아래 32
        public static let emptyVertical: CGFloat = 32
        /// 메모 행: 위아래 12, 글 줄 사이 3, 버튼과 사이 2, 작성자 점 7·사이 6
        public static let rowVertical: CGFloat = 12
        public static let rowTextGap: CGFloat = 3
        public static let rowGap: CGFloat = 2
        public static let dot: CGFloat = 7
        public static let metaGap: CGFloat = 6
        /// FAB·스낵바는 캘린더 홈과 같다 (D-126): FAB 오른쪽 20·탭 위 20, 스낵바가 있으면 81, 스낵바 탭 위 16
        public static let fabTrailing = CalendarHome.fabTrailing
        public static let fabIcon = CalendarHome.fabIcon
        public static let fabBottom = CalendarHome.fabBottom
        public static let fabBottomWithSnackbar = CalendarHome.fabBottomWithSnackbar
        public static let snackbarBottom = CalendarHome.snackbarBottom
        /// 고정 메모 전체: 앱바 좌우 8, 본문 위 4·좌우 20·아래 28, 카드 사이 10, 안내 아래 4
        public static let pinnedAppBarPadding: CGFloat = 8
        public static let pinnedBodyPadding = EdgeInsets(top: 4, leading: 20, bottom: 28, trailing: 20)
        public static let pinnedGap: CGFloat = 10
        public static let pinnedGuideBottom: CGFloat = 4
    }
}

public extension DuriseoTextStyle {
    /// 메모 상세 제목 24 / 1.35 / 700 / -0.01em (`MemoDetail.dc.html`)
    static let memoDetailTitle = DuriseoTextStyle(size: 24, lineHeight: 32.4, weight: 700, letterSpacingEm: -0.01, relativeTo: .title2)
    /// 메모 상세 본문 16 / 1.7
    static let memoDetailBody = DuriseoTextStyle(size: 16, lineHeight: 27.2, weight: 400, relativeTo: .body)
}

/// 메모 상세의 보드 값 (`MemoDetail.dc.html`, SCREENS SCR-MEMO-03). 앱바·삭제 줄은 일정 상세(`EventDetail`)와 같다
public extension DuriseoBoard {
    enum MemoDetail {
        /// 앱바 버튼: 폭 44·높이 48, [수정] 왼쪽 6·오른쪽 12
        public static let toggleWidth: CGFloat = 44
        public static let toggleHeight: CGFloat = 48
        public static let editPadding = EdgeInsets(top: 0, leading: 6, bottom: 0, trailing: 12)
        /// 본문: 위 4, 좌우 20, 아래 28, 묶음 사이 16, 제목과 작성자 줄 사이 10
        public static let bodyPadding = EdgeInsets(top: 4, leading: 20, bottom: 28, trailing: 20)
        public static let sectionGap: CGFloat = 16
        public static let titleGap: CGFloat = 10
        /// 작성자 줄: 점 7, 사이 6
        public static let dot: CGFloat = 7
        public static let metaGap: CGFloat = 6
        /// 본문 위 구분선과 사이 16
        public static let bodyTop: CGFloat = 16
    }
}

public extension DuriseoTextStyle {
    /// 알림 행 메타 "종류 · 시각" 12 / 600 (`Notifications.dc.html`)
    static let notificationMeta = DuriseoTextStyle(size: 12, lineHeight: 16, weight: 600, relativeTo: .caption)
    /// 알림 행 본문 14 / 1.5
    static let notificationBody = DuriseoTextStyle(size: 14, lineHeight: 21, weight: 400, relativeTo: .subheadline)
    /// 알림 없음 15 / 1.6
    static let notificationEmpty = DuriseoTextStyle(size: 15, lineHeight: 24, weight: 400, relativeTo: .body)
}

/// 알림 목록·안 읽음 점의 보드 값 (`Notifications.dc.html`, design-system "안 읽음 점"·"알림 행", SCREENS SCR-NOTI-01)
public extension DuriseoBoard {
    enum Notifications {
        /// 안 읽음 점: 지름 8, 알림 버튼 위에서는 위 11·오른쪽 12, `surface-0` 테두리 2
        public static let dot: CGFloat = 8
        public static let bellDotTop: CGFloat = 11
        public static let bellDotTrailing: CGFloat = 12
        public static let bellDotBorder: CGFloat = 2
        /// 안내 줄: 좌우 20, 아래 8
        public static let guidePadding = EdgeInsets(top: 0, leading: 20, bottom: 8, trailing: 20)
        /// 목록 아래 28
        public static let listBottom: CGFloat = 28
        /// 행: 위아래 14, 좌우 20, 사이 14, 아이콘 원 44·아이콘 22, 글 줄 사이 2, 점 칸 폭 8·위 8
        public static let rowPadding = EdgeInsets(top: 14, leading: 20, bottom: 14, trailing: 20)
        public static let rowGap: CGFloat = 14
        public static let iconCircle: CGFloat = 44
        public static let icon: CGFloat = 22
        public static let textGap: CGFloat = 2
        public static let dotTop: CGFloat = 8
        /// 빈 화면: 좌우 32, 아래 120, 사이 16, 원 72·아이콘 32
        public static let emptyPadding = EdgeInsets(top: 0, leading: 32, bottom: 120, trailing: 32)
        public static let emptyGap: CGFloat = 16
        public static let emptyCircle: CGFloat = 72
        public static let emptyIcon: CGFloat = 32
    }
}

public extension DuriseoBoard {
    /// SCR-SET-04 내 프로필 (`ProfileEdit.dc.html`), 전체 메뉴 연필 배지 (`Menu.dc.html` 41~46행)
    enum ProfileEdit {
        /// 앱바 좌우 8, [저장] 좌우 14
        public static let appBarPadding: CGFloat = 8
        public static let saveHorizontal: CGFloat = 14
        /// 본문 위 24·좌우 24, 묶음 사이 28
        public static let bodyPadding = EdgeInsets(top: 24, leading: 24, bottom: 24, trailing: 24)
        public static let sectionGap: CGFloat = 28
        /// 아바타 112(글자 40), 아바타와 [사진 변경] 사이 10, [사진 변경] 높이 40·좌우 12
        public static let avatar: CGFloat = 112
        public static let avatarFont: CGFloat = 40
        public static let avatarGap: CGFloat = 10
        public static let changeHeight: CGFloat = 40
        public static let changeHorizontal: CGFloat = 12
        /// 카메라 버튼 40 원, 오른쪽·아래 -2, 아이콘 20, 테두리 `line-200` 1
        public static let cameraButton: CGFloat = 40
        public static let cameraOffset: CGFloat = 2
        public static let cameraIcon: CGFloat = 20
        /// 이름: 이름표와 칸 사이 8, 칸 높이 52·좌우 16·모서리 14, 오류면 `danger-600` 2(1 + 1 링)
        public static let labelGap: CGFloat = 8
        public static let inputHeight: CGFloat = 52
        public static let inputPadding: CGFloat = 16
        public static let inputRadius: CGFloat = 14
        public static let inputErrorBorder: CGFloat = 2
        /// "상대에게 이렇게 보여요": 바깥 16·모서리 20·사이 12, 안쪽 카드 위아래 12·좌우 14·모서리 14·사이 12, 아바타 36(글자 14), 이름과 설명 사이 1
        public static let previewPadding: CGFloat = 16
        public static let previewRadius: CGFloat = 20
        public static let previewGap: CGFloat = 12
        public static let previewCardPadding = EdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14)
        public static let previewCardRadius: CGFloat = 14
        public static let previewAvatar: CGFloat = 36
        public static let previewAvatarFont: CGFloat = 14
        public static let previewTextGap: CGFloat = 1
        /// 로그인 계정 줄 위아래 4·좌우 2
        public static let accountPadding = EdgeInsets(top: 4, leading: 2, bottom: 4, trailing: 2)
        /// 사진 시트: 위 8·좌우 20·아래 28, 손잡이 아래 14, 제목 아래 6, 줄 높이 56·아이콘과 글 사이 14·아이콘 22, 기본 이미지 원 22(글자 10), [취소] 위 12·높이 48·모서리 14
        public static let sheetPadding = EdgeInsets(top: 8, leading: 20, bottom: 28, trailing: 20)
        public static let sheetTitleTop: CGFloat = 14
        public static let sheetTitleBottom: CGFloat = 6
        public static let sheetRowHeight: CGFloat = 56
        public static let sheetRowGap: CGFloat = 14
        public static let sheetIcon: CGFloat = 22
        public static let sheetAvatarFont: CGFloat = 10
        public static let sheetCancelTop: CGFloat = 12
        public static let sheetCancelHeight: CGFloat = 48
        public static let sheetCancelRadius: CGFloat = 14
        /// 전체 메뉴 아바타의 연필 배지: 28 원, 오른쪽·아래 -4, 바깥 링 `surface-100` 2, 아이콘 15
        public static let pencilBadge: CGFloat = 28
        public static let pencilOffset: CGFloat = 4
        public static let pencilRing: CGFloat = 2
        public static let pencilIcon: CGFloat = 15
        /// 프로필 카드 버튼 두 개 사이 8
        public static let cardButtonGap: CGFloat = 8
    }
}

public extension DuriseoTextStyle {
    /// 이름 도움말·오류 12 / 16 (`ProfileEdit.dc.html`)
    static let profileHelp = DuriseoTextStyle(size: 12, lineHeight: 16, weight: 400, relativeTo: .caption)
}

public extension DuriseoTextStyle {
    /// 오픈소스 라이선스 전문 13 / 1.6 (design-system "오픈소스 라이선스 목록")
    static let licenseBody = DuriseoTextStyle(size: 13, lineHeight: 20.8, weight: 400, relativeTo: .footnote)
}

public extension DuriseoBoard {
    /// SCR-APP-01·02 공지·업데이트 팝업 (design-system "공지·업데이트 팝업")
    /// 광고 카드·배너 (SCREENS 공통 "광고", 보드 `AdDemoMemo`·`AdDemoAnniversaries`·`AdDemoMenu`)
    enum Ads {
        /// 메모 목록 광고 행: 위아래 12, 아래 구분선 `line-100` (`AdDemoMemo.dc.html` 96행)
        public static let rowVertical: CGFloat = 12
        /// 메모 광고 카드 안쪽 12, 모서리 16, 간격 12 (97행)
        public static let rowPadding: CGFloat = 12
        public static let rowRadius: CGFloat = 16
        public static let rowGap: CGFloat = 12
        /// 아이콘 48, 모서리 12
        public static let rowIcon: CGFloat = 48
        public static let rowIconRadius: CGFloat = 12
        /// 글자 줄 사이 3, 배지와 광고주 사이 6
        public static let textGap: CGFloat = 3
        public static let badgeGap: CGFloat = 6
        /// 행동 버튼 높이 34, 좌우 12, 모서리 10, 위 12 (98행)
        public static let rowActionHeight: CGFloat = 34
        public static let actionHorizontal: CGFloat = 12
        public static let rowActionRadius: CGFloat = 10
        public static let rowActionTop: CGFloat = 12
        /// AdChoices 16, 메모 카드는 위·오른쪽 6, 기념일 카드는 10 (99행, `AdDemoAnniversaries.dc.html` 82행)
        public static let adChoices: CGFloat = 16
        public static let rowAdChoicesInset: CGFloat = 6
        public static let largeAdChoicesInset: CGFloat = 10
        /// "광고" 배지 위아래 1, 좌우 6, 모서리 4
        public static let badgeVertical: CGFloat = 1
        public static let badgeHorizontal: CGFloat = 6
        public static let badgeRadius: CGFloat = 4
        /// 기념일 광고 카드 안쪽 14, 모서리 20, 간격 10 (`AdDemoAnniversaries.dc.html` 77행)
        public static let largePadding: CGFloat = 14
        public static let largeRadius: CGFloat = 20
        public static let largeGap: CGFloat = 10
        /// 머리 아이콘 32, 모서리 8, 오른쪽 22 비움(AdChoices 자리) (78행)
        public static let largeIcon: CGFloat = 32
        public static let largeIconRadius: CGFloat = 8
        public static let largeHeaderTrailing: CGFloat = 22
        /// 이미지·영상 높이 180, 모서리 12 (79행)
        public static let mediaHeight: CGFloat = 180
        public static let mediaRadius: CGFloat = 12
        /// 행동 버튼 높이 44, 모서리 12 (81행)
        public static let largeActionHeight: CGFloat = 44
        public static let largeActionRadius: CGFloat = 12
    }

    enum AppPopup {
        /// 패널 최대 폭 320 (안쪽 280)
        public static let panelMaxWidth: CGFloat = 320
        /// 기본 이미지 112×112
        public static let presetSize: CGFloat = 112
    }
}
