import Domain
import SwiftUI
import Testing
import UIKit
@testable import CoreDesignSystem

@Suite("디자인 토큰 (tokens.json, design-system)")
struct TokenTests {
    @Test("tokens 색 값은 tokens.json과 같다")
    func colorValues() {
        #expect(TokenColors.brand500 == TokenColor(hex: 0x6d4ae0))
        #expect(TokenColors.ink900 == TokenColor(red: 0x1c, green: 0x1a, blue: 0x22))
        #expect(TokenColors.onBrand == TokenColor(hex: 0xffffff))
        #expect(TokenColors.scrim == TokenColor(red: 28, green: 26, blue: 34, opacity: 0.48))
    }

    @Test("FR-CAL-04 우리 색상 팔레트는 tokens 순서대로 12색이다")
    func pickPalette() {
        #expect(PickPalette.colors.map(\.key) == [
            "pick-orange", "pick-rose", "pick-amber", "pick-mustard", "pick-green", "pick-teal",
            "pick-blue", "pick-purple", "pick-magenta", "pick-brown", "pick-gray", "pick-ink",
        ])
        #expect(PickPalette.color(for: "pick-blue")?.token == TokenColor(hex: 0x2f6fdb))
        #expect(PickPalette.color(for: "pick-unknown") == nil)
    }

    @Test("FR-CAL-04 팔레트 색 이름은 tokens의 label이다")
    func pickLabels() {
        #expect(PickPalette.color(for: "pick-orange")?.label == "주황")
        #expect(PickPalette.color(for: "pick-ink")?.label == "먹색")
    }

    @Test("FR-CAL-04 사람 색 기본값은 person-me, person-partner, person-together다")
    func personDefaults() {
        #expect(PersonColors.default.me == TokenColor(hex: 0xe0612f))
        #expect(PersonColors.default.partner == TokenColor(hex: 0x2f6fdb))
        #expect(PersonColors.default.together == TokenColor(hex: 0x6d4ae0))
    }

    @Test("FR-CAL-04 아바타 글자색은 배경 상대휘도가 0.2보다 크면 ink-900이다")
    func darkTextOnLight() throws {
        let amber = try #require(PickPalette.color(for: "pick-amber"))
        #expect(onPersonColor(amber.token) == DuriseoColor.ink900)
    }

    @Test("FR-CAL-04 아바타 글자색은 배경 상대휘도가 0.2 이하면 흰색이다", arguments: ["pick-blue", "pick-ink"])
    func whiteTextOnDark(key: String) throws {
        let pick = try #require(PickPalette.color(for: key))
        #expect(onPersonColor(pick.token) == DuriseoColor.onBrand)
    }

    @Test("tokens 자간은 em에 글자 크기를 곱한다")
    func tracking() {
        #expect(abs(DuriseoTextStyle.headline.tracking - (-0.26)) < 0.0001)
        #expect(DuriseoTextStyle.bodySmall.tracking == 0)
    }

    @Test("tokens 글꼴 파일 5개를 등록하면 이름으로 찾을 수 있다")
    func fontsRegister() {
        DuriseoFonts.register()
        for style in [DuriseoTextStyle.bodyLarge, .caption, .label, .titleMedium, .codeMedium] {
            #expect(UIFont(name: style.fontName, size: style.size) != nil, "\(style.fontName)")
        }
    }

    @Test("D-30 탭 아이콘은 디자인 시스템에 있다", arguments: [DuriseoIcon.tabCalendar, .tabMemo])
    func tabIcons(icon: DuriseoIcon) {
        #expect(UIImage(named: icon.rawValue, in: DesignSystemResources.bundle, with: nil) != nil)
    }
}

@Suite("오류 문구 (SCREENS 공통)")
struct ErrorMessageTests {
    @Test("NFR-OFF-02 offline 오류는 인터넷 연결이 필요해요다")
    func offline() {
        #expect(DataError.offline.message == "인터넷 연결이 필요해요")
    }

    @Test("SCREENS 공통 모르는 코드와 INTERNAL_ERROR는 공통 오류 문구다", arguments: ["INTERNAL_ERROR", "SOMETHING_NEW"])
    func common(code: String) {
        #expect(DataError.api(ApiError(code: code)).message == "문제가 생겼어요. 잠시 후 다시 시도해 주세요")
    }

    @Test("FR-AUTH-02 AC3 세션이 끊긴 오류는 화면 스낵바를 띄우지 않는다", arguments: ["SESSION_REPLACED", "SESSION_INVALID"])
    func sessionErrorsHaveNoSnackbar(code: String) {
        #expect(DataError.api(ApiError(code: code)).snackbarMessage == nil)
        #expect(DataError.offline.snackbarMessage == "인터넷 연결이 필요해요")
    }

    @Test("단위 2 시작 화면 아이콘과 로고는 디자인 시스템에 있다", arguments: [DuriseoIcon.person, .info, .chevronRight, .back, .close, .check, .menu])
    func authIcons(icon: DuriseoIcon) {
        #expect(UIImage(named: icon.rawValue, in: DesignSystemResources.bundle, with: nil) != nil)
    }

    @Test("단위 2 시작 화면 로고 파일이 있다")
    func startLogo() {
        #expect(UIImage(named: "StartLogo", in: DesignSystemResources.bundle, with: nil) != nil)
    }
}

@Suite("작성일 표기 (NFR-TIME-02, D-129)")
struct RelativeDateTextTests {
    private let seoul = TimeZone(identifier: "Asia/Seoul")!
    /// 서울 2026-10-12 15:00
    private let now = Date(timeIntervalSince1970: 1_791_784_800)

    @Test("오늘은 오전 오후 시각")
    func today() {
        #expect(DuriseoDateText.relative(now.addingTimeInterval(-(5 * 3600 + 48 * 60)), now: now, timeZone: seoul) == "오늘 오전 9:12")
        #expect(DuriseoDateText.relative(now.addingTimeInterval(-15 * 3600), now: now, timeZone: seoul) == "오늘 오전 12:00")
        #expect(DuriseoDateText.relative(now, now: now, timeZone: seoul) == "오늘 오후 3:00")
    }

    @Test("어제")
    func yesterday() {
        #expect(DuriseoDateText.relative(now.addingTimeInterval(-24 * 3600), now: now, timeZone: seoul) == "어제")
    }

    @Test("올해는 M월 d일")
    func thisYear() {
        #expect(DuriseoDateText.relative(now.addingTimeInterval(-4 * 86_400), now: now, timeZone: seoul) == "10월 8일")
    }

    @Test("다른 해는 yyyy년 M월 d일")
    func otherYear() {
        #expect(DuriseoDateText.relative(now.addingTimeInterval(-300 * 86_400), now: now, timeZone: seoul) == "2025년 12월 16일")
    }
}
