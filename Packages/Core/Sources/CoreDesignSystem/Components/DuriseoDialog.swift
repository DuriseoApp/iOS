import SwiftUI

/// 확인 다이얼로그 한 개의 내용 (design-system "다이얼로그"). 버튼은 [취소]와 확인 두 개다.
public struct DuriseoDialogContent: Equatable, Sendable {
    public enum ConfirmRole: Sendable {
        /// `brand-500` 채움
        case normal
        /// `danger-700` 채움 (탈퇴하기, 로그아웃, 삭제하고 로그인)
        case destructive
    }

    public let title: String
    public let message: String
    public let confirmTitle: String
    public let role: ConfirmRole
    /// 본문 아래 상자에 보이는 값 (메일 앱 없음 다이얼로그의 주소, D-150)
    public let detail: String?
    /// 왼쪽 버튼 문구. 없으면 "취소"
    public let cancelTitle: String?

    public init(title: String, message: String, confirmTitle: String, role: ConfirmRole, detail: String? = nil, cancelTitle: String? = nil) {
        self.title = title
        self.message = message
        self.confirmTitle = confirmTitle
        self.role = role
        self.detail = detail
        self.cancelTitle = cancelTitle
    }
}

/// 다이얼로그를 화면 위에 띄운다. 뒤 막·[취소]는 `onCancel`, 확인은 `onConfirm`
public struct DuriseoDialog: View {
    private let content: DuriseoDialogContent
    private let onCancel: () -> Void
    private let onConfirm: () -> Void

    public init(_ content: DuriseoDialogContent, onCancel: @escaping () -> Void, onConfirm: @escaping () -> Void) {
        self.content = content
        self.onCancel = onCancel
        self.onConfirm = onConfirm
    }

    public var body: some View {
        ZStack {
            DuriseoColor.scrim
                .ignoresSafeArea()
                .onTapGesture(perform: onCancel)
                .accessibilityLabel(Text("nav.close", bundle: .module))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { onCancel() }

            VStack(alignment: .leading, spacing: DuriseoSpacing.space2) {
                Text(content.title)
                    .duriseoTextStyle(.titleMedium)
                    .foregroundStyle(DuriseoColor.ink900)
                    .fixedSize(horizontal: false, vertical: true)
                Text(content.message)
                    .duriseoTextStyle(.bodyMedium)
                    .foregroundStyle(DuriseoColor.ink600)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail = content.detail {
                    // 주소 상자: 위 4, 안쪽 12·16, 모서리 12, `surface-100`, 15 / 24 / 600 (`Menu.dc.html` 202행)
                    Text(verbatim: detail)
                        .duriseoTextStyle(DuriseoTextStyle.bodyMedium.with(weight: 600))
                        .foregroundStyle(DuriseoColor.ink900)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(EdgeInsets(top: DuriseoSpacing.space3, leading: DuriseoSpacing.space4, bottom: DuriseoSpacing.space3, trailing: DuriseoSpacing.space4))
                        .background(RoundedRectangle(cornerRadius: DuriseoRadius.sm, style: .continuous).fill(DuriseoColor.surface100))
                        .padding(.top, DuriseoSpacing.space1)
                }
                HStack(spacing: DuriseoSpacing.space2) {
                    Button(action: onCancel) {
                        if let cancelTitle = content.cancelTitle {
                            Text(verbatim: cancelTitle)
                        } else {
                            Text("action.cancel", bundle: .module)
                        }
                    }
                        .buttonStyle(.duriseo(.outline))
                    Button(action: onConfirm) { Text(content.confirmTitle) }
                        .buttonStyle(.duriseo(content.role == .destructive ? .destructive : .brand))
                }
                .padding(.top, DuriseoSpacing.space4)
            }
            .padding(EdgeInsets(top: DuriseoSpacing.space6, leading: DuriseoSpacing.space5, bottom: DuriseoSpacing.space5, trailing: DuriseoSpacing.space5))
            .frame(maxWidth: Metrics.maxWidth, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: DuriseoRadius.xxl, style: .continuous)
                    .fill(DuriseoColor.surface0)
            )
            .duriseoShadow(.dialog)
            .padding(DuriseoSpacing.space6)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
        }
    }

    private enum Metrics {
        static let maxWidth: CGFloat = 320
    }
}

/// 요청 중 덮개 (design-system "로딩 표시", D-115). 덮는 동안 아래 화면은 눌리지 않는다
public struct DuriseoLoadingOverlay: View {
    public init() {}

    public var body: some View {
        ZStack {
            DuriseoColor.scrim.ignoresSafeArea()
            ProgressView()
                .progressViewStyle(.circular)
                .controlSize(.large)
                .tint(DuriseoColor.brand500)
                .frame(width: Metrics.panel, height: Metrics.panel)
                .background(
                    RoundedRectangle(cornerRadius: DuriseoRadius.lg, style: .continuous)
                        .fill(DuriseoColor.surface0)
                )
                .duriseoShadow(.dialog)
        }
        .contentShape(Rectangle())
        .onTapGesture {}
    }

    private enum Metrics {
        /// 원형 표시 44 + 좌우 20
        static let panel: CGFloat = 84
    }
}

public extension View {
    /// 다이얼로그·요청 중 덮개·위에서 40 스낵바를 한 번에 붙인다 (탭 없는 화면, D-126)
    func duriseoOverlays(dialog: DuriseoDialogContent?, isLoading: Bool, snackbar: String?, onDialogCancel: @escaping () -> Void, onDialogConfirm: @escaping () -> Void) -> some View {
        overlay(alignment: .top) {
            if let snackbar {
                DuriseoSnackbar(message: snackbar)
                    .padding(.top, 40)
                    .transition(.opacity)
                    .id(snackbar)
            }
        }
        .overlay {
            if let dialog {
                DuriseoDialog(dialog, onCancel: onDialogCancel, onConfirm: onDialogConfirm)
            }
        }
        .overlay {
            if isLoading {
                DuriseoLoadingOverlay()
            }
        }
    }
}
