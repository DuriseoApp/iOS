import Domain
import SwiftUI
import UIKit

/// 사람 색 원 아바타 (design-system "사람 호칭": 나·너·둘). 글자색은 배경 휘도로 고른다 (SCREENS 공통 "아바타 글자색").
/// 프로필 사진(`photo`)이 있으면 받아서 원을 사진 가운데 기준으로 채운다(D-149). 받기 전이나 받지 못하면 글자 아바타다 (FR-AUTH-07 AC4).
/// `preview`는 저장 전에 고른 사진(SCR-SET-04)으로, 있으면 그것을 먼저 그린다. `label`이 없으면 화면 낭독기가 읽지 않는다
public struct DuriseoAvatar: View {
    private let letter: String
    private let color: TokenColor
    private let size: CGFloat
    private let fontSize: CGFloat
    private let photo: ProfilePhotoKey?
    private let preview: UIImage?
    private let label: Text?
    @Environment(\.profilePhotos) private var photos
    @State private var loaded: UIImage?
    @State private var loading: Task<Void, Never>?

    public init(letter: String, color: TokenColor, size: CGFloat, fontSize: CGFloat, photo: ProfilePhotoKey? = nil, preview: UIImage? = nil, label: Text? = nil) {
        self.letter = letter
        self.color = color
        self.size = size
        self.fontSize = fontSize
        self.photo = photo
        self.preview = preview
        self.label = label
        _loaded = State(initialValue: photo.flatMap { ProfileImageCache.shared.image(for: $0) })
    }

    public var body: some View {
        ZStack {
            Text(letter)
                .duriseoTextStyle(DuriseoTextStyle(size: fontSize, lineHeight: fontSize * 1.2, weight: 700, relativeTo: .body))
                .foregroundStyle(onPersonColor(color))
                .frame(width: size, height: size)
                .background(Circle().fill(color.color))
            if let image = preview ?? (photo == nil ? nil : loaded) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(Circle())
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityHidden(label == nil)
        .accessibilityLabel(label ?? Text(verbatim: ""))
        .accessibilityAddTraits(.isImage)
        // `.task(id:)`는 쓰지 않는다 (Xcode 26 SDK의 iOS 17 Release 링크 문제, SnackbarAutoDismiss 참고)
        .onAppear { load(photo) }
        .onChange(of: photo) { _, key in load(key) }
        .onDisappear { loading?.cancel() }
    }

    private func load(_ key: ProfilePhotoKey?) {
        loading?.cancel()
        guard let key else {
            loaded = nil
            return
        }
        if let cached = ProfileImageCache.shared.image(for: key) {
            loaded = cached
            return
        }
        let photos = self.photos
        loading = Task { @MainActor in
            let data = await photos.load(key)
            guard !Task.isCancelled else { return }
            guard let data, let image = UIImage(data: data) else {
                loaded = nil
                return
            }
            ProfileImageCache.shared.set(image, for: key)
            loaded = image
        }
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
