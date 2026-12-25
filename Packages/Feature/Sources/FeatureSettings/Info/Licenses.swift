import CoreDesignSystem
import Foundation
import Observation
import SwiftUI

/// 라이선스 한 줄 (SCR-SET-05)
public struct LicenseEntry: Equatable, Sendable, Identifiable, Decodable {
    public let name: String
    public let license: String
    public let body: String

    public var id: String { name }

    public init(name: String, license: String, body: String) {
        self.name = name
        self.license = license
        self.body = body
    }
}

/// 앱에 넣어 둔 라이선스 목록 (`Resources/licenses.json`). 라이브러리는 이름순(대소문자 무시), 글꼴은 목록 끝 (D-152).
/// 라이브러리는 Swift Package로 연결하는 것과 그것이 끌어오는 것(GoogleSignIn → AppAuth·AppCheck·GTMAppAuth·GTMSessionFetcher·GoogleUtilities, 카카오 → Alamofire)이다
public enum LicenseCatalog {
    private struct File: Decodable {
        let libraries: [LicenseEntry]
        let fonts: [LicenseEntry]
    }

    public static func load(bundle: Bundle = .module) -> [LicenseEntry] {
        guard let url = bundle.url(forResource: "licenses", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(File.self, from: data) else { return [] }
        return ordered(libraries: file.libraries, fonts: file.fonts)
    }

    static func ordered(libraries: [LicenseEntry], fonts: [LicenseEntry]) -> [LicenseEntry] {
        libraries.sorted { $0.name.lowercased() < $1.name.lowercased() } + fonts
    }
}

public struct LicensesState: Equatable, Sendable {
    public var entries: [LicenseEntry]
    /// 펼친 행 (하나만, 다시 누르면 접힘)
    public var expanded: String?

    public init(entries: [LicenseEntry], expanded: String? = nil) {
        self.entries = entries
        self.expanded = expanded
    }
}

public enum LicensesIntent: Sendable {
    case toggle(String)
    case tapBack
}

@MainActor @Observable
public final class LicensesStore {
    public private(set) var state: LicensesState
    public let effects: AsyncStream<Void>
    private let continuation: AsyncStream<Void>.Continuation

    public init(entries: [LicenseEntry] = LicenseCatalog.load()) {
        state = LicensesState(entries: entries)
        (effects, continuation) = AsyncStream.makeStream()
    }

    deinit {
        continuation.finish()
    }

    public func send(_ intent: LicensesIntent) {
        switch intent {
        case .toggle(let id):
            state.expanded = state.expanded == id ? nil : id
        case .tapBack:
            continuation.yield(())
        }
    }
}

/// SCR-SET-05 오픈소스 라이선스 (`OpenSourceLicenses.dc.html`, design-system "오픈소스 라이선스 목록")
struct LicensesScreen: View {
    let state: LicensesState
    let send: (LicensesIntent) -> Void

    var body: some View {
        VStack(spacing: 0) {
            DuriseoAppBar(title: String(localized: "licenses.title", bundle: .module), style: .backCenteredTitle) { send(.tapBack) }
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(state.entries.enumerated()), id: \.element.id) { index, entry in
                        if index > 0 {
                            Rectangle().fill(DuriseoColor.line100).frame(height: 1)
                        }
                        row(entry, isOpen: state.expanded == entry.id)
                    }
                }
                .padding(EdgeInsets(top: DuriseoSpacing.space1, leading: DuriseoSpacing.space5, bottom: DuriseoBoard.Menu.accountBottomPadding, trailing: DuriseoSpacing.space5))
            }
        }
        .background(DuriseoColor.surface0.ignoresSafeArea())
    }

    private func row(_ entry: LicenseEntry, isOpen: Bool) -> some View {
        VStack(spacing: 0) {
            Button { send(.toggle(entry.id)) } label: {
                HStack(spacing: DuriseoBoard.Menu.licenseRowGap) {
                    Text(verbatim: entry.name)
                        .duriseoTextStyle(.menuRow)
                        .foregroundStyle(DuriseoColor.ink900)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer(minLength: 0)
                    HStack(spacing: DuriseoSpacing.space2) {
                        Text(verbatim: entry.license)
                            .duriseoTextStyle(.footnote)
                            .foregroundStyle(DuriseoColor.ink500)
                        (isOpen ? DuriseoIcon.chevronUp : DuriseoIcon.chevronDown).image
                            .resizable()
                            .frame(width: DuriseoBoard.Menu.chevron, height: DuriseoBoard.Menu.chevron)
                            .foregroundStyle(DuriseoColor.ink400)
                    }
                    .fixedSize()
                }
                .frame(height: DuriseoBoard.Menu.rowHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(String(localized: "licenses.row \(entry.name) \(entry.license)", bundle: .module)))
            .accessibilityValue(Text(isOpen ? "licenses.expanded" : "licenses.collapsed", bundle: .module))
            .accessibilityAddTraits(.isButton)
            if isOpen {
                Text(verbatim: entry.body)
                    .duriseoTextStyle(.licenseBody)
                    .foregroundStyle(DuriseoColor.ink600)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(DuriseoBoard.Menu.licenseBodyPadding)
                    .background(RoundedRectangle(cornerRadius: DuriseoRadius.sm, style: .continuous).fill(DuriseoColor.surface50))
                    .padding(.bottom, DuriseoBoard.Menu.licenseBodyBottom)
                    .textSelection(.enabled)
            }
        }
    }
}

/// SCR-SET-05를 Store와 잇는다
public struct LicensesView: View {
    @State private var store = LicensesStore()
    private let onBack: () -> Void

    public init(onBack: @escaping () -> Void) {
        self.onBack = onBack
    }

    public var body: some View {
        LicensesScreen(state: store.state, send: store.send)
            .toolbar(.hidden, for: .navigationBar)
            .task {
                for await _ in store.effects { onBack() }
            }
    }
}

#Preview("SCR-SET-05 목록") {
    LicensesScreen(state: LicensesState(entries: LicenseCatalog.load()), send: { _ in })
        .onAppear { DuriseoFonts.register() }
}

#Preview("SCR-SET-05 펼침") {
    LicensesScreen(state: LicensesState(entries: LicenseCatalog.load(), expanded: "IBM Plex Sans KR"), send: { _ in })
        .onAppear { DuriseoFonts.register() }
}
