import CoreDesignSystem
import Domain
import Observation
import SwiftUI
import UIKit

/// 팝업을 **모든 화면 위**(로그인 전 화면, 전체 메뉴처럼 덮는 화면, 시트 포함)에 띄우려고 앱 창 위에 따로 창을 하나 둔다 (D-178).
/// 팝업이 없으면 창을 숨겨 아래 화면이 그대로 눌린다
@MainActor
public final class AppPopupPresenter {
    public let store: AppPopupStore
    private let images: any PopupImageLoading
    private var window: UIWindow?
    private var effectsTask: Task<Void, Never>?

    public init(store: AppPopupStore, images: any PopupImageLoading) {
        self.store = store
        self.images = images
    }

    /// 앱 화면이 처음 보일 때 부른다. 창을 만들고 실행 확인을 시작한다
    public func start() {
        if window == nil, let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first {
            let window = UIWindow(windowScene: scene)
            window.windowLevel = .alert + 1
            window.backgroundColor = .clear
            let host = UIHostingController(rootView: AppPopupHost(store: store, images: images))
            host.view.backgroundColor = .clear
            window.rootViewController = host
            window.isHidden = true
            self.window = window
            observe()
        }
        if effectsTask == nil {
            let effects = store.effects
            effectsTask = Task { [weak self] in
                for await effect in effects {
                    guard case .open(let url, let isLink) = effect else { continue }
                    UIApplication.shared.open(url) { opened in
                        if !opened, isLink {
                            Task { @MainActor in self?.store.send(.linkOpenFailed) }
                        }
                    }
                }
            }
        }
        store.send(.launched)
    }

    /// 앱으로 돌아올 때 (백그라운드 → 활성)
    public func returned() {
        store.send(.returned)
    }

    private func observe() {
        withObservationTracking {
            let wasHidden = window?.isHidden ?? true
            window?.isHidden = store.popup == nil
            // 열리면 화면 낭독기가 팝업으로 옮겨 제목과 본문을 읽는다 (SCR-APP-01 접근성)
            if wasHidden, store.popup != nil { UIAccessibility.post(notification: .screenChanged, argument: nil) }
        } onChange: { [weak self] in
            Task { @MainActor in self?.observe() }
        }
    }
}

/// 창 안의 SwiftUI. 팝업이 바뀌면 부드럽게 바꾼다
struct AppPopupHost: View {
    let store: AppPopupStore
    let images: any PopupImageLoading

    var body: some View {
        ZStack {
            if let popup = store.popup {
                AppPopupView(popup: popup, webImage: webImage(popup), send: store.send)
                    .transition(.opacity)
                    .id(popup.identity)
            }
        }
        .animation(.easeOut(duration: 0.15), value: store.popup?.identity)
    }

    private func webImage(_ popup: AppPopup) -> UIImage? {
        guard case .web(let url) = popup.image, let data = images.cached(url) else { return nil }
        return UIImage(data: data)
    }
}

// MARK: - Preview

private enum PopupPreviewData {
    static func notice(closable: Bool, link: Bool = false, image: PopupImage = .preset(.maintenance), longBody: Bool = false) -> AppPopup {
        AppPopup(kind: closable ? .infoNotice : .blockNotice, id: "n1", title: "서비스 점검 중이에요",
                 body: longBody ? String(repeating: "더 나은 서비스를 위해 점검하고 있어요.\n", count: 30) : "오전 2시부터 4시까지 점검해요.\n점검 중에는 앱을 쓸 수 없어요.",
                 image: image, imageAlt: nil, link: link ? PopupLink(text: "자세히 보기", url: "https://example.com") : nil)
    }

    static func update(_ kind: PopupKind, defaultCopy: Bool = false) -> AppPopup {
        AppPopup(kind: kind, id: "r1", title: defaultCopy ? nil : "새 버전이 나왔어요", body: defaultCopy ? nil : "더 안정적인 버전으로 업데이트해 주세요.", image: .preset(.update), imageAlt: nil, link: nil)
    }
}

#Preview("SCR-APP-01 앱을 막는 공지 iOS") {
    AppPopupView(popup: PopupPreviewData.notice(closable: false), webImage: nil) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("SCR-APP-01 앱을 막는 공지 링크") {
    AppPopupView(popup: PopupPreviewData.notice(closable: false, link: true, image: .preset(.error)), webImage: nil) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("SCR-APP-01 알리는 공지") {
    AppPopupView(popup: PopupPreviewData.notice(closable: true, image: .preset(.notice)), webImage: nil) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("SCR-APP-01 알리는 공지 이미지 없음") {
    AppPopupView(popup: PopupPreviewData.notice(closable: true, link: true, image: .none), webImage: nil) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("SCR-APP-01 본문이 길 때") {
    AppPopupView(popup: PopupPreviewData.notice(closable: true, longBody: true), webImage: nil) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("SCR-APP-02 강제 iOS") {
    AppPopupView(popup: PopupPreviewData.update(.forceUpdate), webImage: nil) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("SCR-APP-02 강제 기본 문구") {
    AppPopupView(popup: PopupPreviewData.update(.forceUpdate, defaultCopy: true), webImage: nil) { _ in }.onAppear { DuriseoFonts.register() }
}

#Preview("SCR-APP-02 권장") {
    AppPopupView(popup: PopupPreviewData.update(.recommendUpdate), webImage: nil) { _ in }.onAppear { DuriseoFonts.register() }
}
