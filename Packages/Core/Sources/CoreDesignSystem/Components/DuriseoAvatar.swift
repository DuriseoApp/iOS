import SwiftUI

/// 사람 색 원 아바타 (design-system "사람 호칭": 나·너·둘). 글자색은 배경 휘도로 고른다 (SCREENS 공통 "아바타 글자색").
/// 프로필 사진은 단위 8에서 더한다
public struct DuriseoAvatar: View {
    private let letter: String
    private let color: TokenColor
    private let size: CGFloat
    private let fontSize: CGFloat

    public init(letter: String, color: TokenColor, size: CGFloat, fontSize: CGFloat) {
        self.letter = letter
        self.color = color
        self.size = size
        self.fontSize = fontSize
    }

    public var body: some View {
        Text(letter)
            .duriseoTextStyle(DuriseoTextStyle(size: fontSize, lineHeight: fontSize * 1.2, weight: 700, relativeTo: .body))
            .foregroundStyle(onPersonColor(color))
            .frame(width: size, height: size)
            .background(Circle().fill(color.color))
            .accessibilityHidden(true)
    }
}

/// 상대가 아직 없을 때의 점선 원 (`Menu.dc.html` "아직 없음", `ConnectionInfo.dc.html`)
public struct DuriseoEmptyAvatar: View {
    private let size: CGFloat

    public init(size: CGFloat) {
        self.size = size
    }

    public var body: some View {
        DuriseoIcon.plus.image
            .resizable()
            .frame(width: DuriseoBoard.Profile.plusIcon, height: DuriseoBoard.Profile.plusIcon)
            .foregroundStyle(DuriseoColor.ink400)
            .frame(width: size, height: size)
            .overlay(Circle().strokeBorder(DuriseoColor.ink300, style: StrokeStyle(lineWidth: 2, dash: [6, 4])))
            .accessibilityHidden(true)
    }
}

/// 사람 색 점 (색 점 14, 태그 점 8, 미리보기 점 5)
public struct DuriseoColorDot: View {
    private let color: TokenColor
    private let size: CGFloat

    public init(_ color: TokenColor, size: CGFloat) {
        self.color = color
        self.size = size
    }

    public var body: some View {
        Circle().fill(color.color).frame(width: size, height: size)
    }
}

/// 두 사람 사이 점선 (`Menu.dc.html` 혼자 상태 48×4)
public struct DuriseoDashedGap: View {
    public init() {}

    public var body: some View {
        Canvas { context, size in
            var line = Path()
            line.move(to: CGPoint(x: 2, y: size.height / 2))
            line.addLine(to: CGPoint(x: size.width - 2, y: size.height / 2))
            context.stroke(line, with: .color(DuriseoColor.ink300), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [2, 8]))
        }
        .frame(width: DuriseoBoard.Profile.dashedGap.width, height: DuriseoBoard.Profile.dashedGap.height)
        .accessibilityHidden(true)
    }
}
