import CoreDesignSystem
import SwiftUI

/// 제목 없는 앱바 (뒤로 가기만, 높이 64, 보드 header `padding: 0 8px`)
struct BackOnlyBar: View {
    let showsBack: Bool
    let action: () -> Void

    var body: some View {
        HStack {
            if showsBack {
                Button(action: action) {
                    DuriseoIcon.back.image
                        .resizable()
                        .frame(width: DuriseoSize.icon, height: DuriseoSize.icon)
                        .foregroundStyle(DuriseoColor.ink900)
                        .frame(width: DuriseoBoard.iconButton, height: DuriseoBoard.iconButton)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("nav.back", bundle: .module))
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, DuriseoSpacing.space2)
        .frame(height: DuriseoSize.appBar)
    }
}

/// 화면 제목 + 설명 (보드 h1 26 / 700, p 15 / 1.6 `ink-600`, 사이 8)
struct PageHeading: View {
    let title: LocalizedStringKey
    let message: LocalizedStringKey

    init(_ title: LocalizedStringKey, message: LocalizedStringKey) {
        self.title = title
        self.message = message
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DuriseoSpacing.space2) {
            Text(title, bundle: .module)
                .duriseoTextStyle(.pageTitle)
                .foregroundStyle(DuriseoColor.ink900)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(message, bundle: .module)
                .duriseoTextStyle(.pageBody)
                .foregroundStyle(DuriseoColor.ink600)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 바닥에 붙는 큰 버튼 줄 (보드 `padding: 16px 24px 32px`)
struct BottomBar<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(DuriseoBoard.Couple.bottomBarPadding)
            .background(DuriseoColor.surface0)
    }
}
