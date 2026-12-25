import CoreAds
import CoreDesignSystem
import Domain
import SwiftUI

/// SCR-MEMO-01 메모 목록 (`Memo.dc.html`). 하단 탭이 있는 탭 루트라 스낵바는 탭 위 16(바닥 96), 스낵바가 있으면 FAB은 탭 위 81(바닥 161) (D-126)
struct MemoListScreen: View {
    let state: MemoListState
    let send: (MemoListIntent) -> Void
    var refresh: () async -> Void = {}
    /// 광고 자리 (FR-AD-01). 화면에 있는 동안 받은 광고를 바꾸지 않으려고 화면이 들고 있다
    @State private var ads = NativeAdSlots(placement: .memoList)

    private typealias Board = DuriseoBoard.MemoList

    var body: some View {
        VStack(spacing: 0) {
            appBar
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Board.sectionGap) {
                    pinSection
                    listSection
                }
                .padding(Board.bodyPadding)
            }
            .refreshable { await refresh() }
        }
        .background(DuriseoColor.surface0.ignoresSafeArea(edges: .top))
        .overlay(alignment: .bottomTrailing) { fab }
        .overlay(alignment: .bottom) {
            if let snackbar = state.snackbar {
                DuriseoSnackbar(message: snackbar.text)
                    .padding(.bottom, Board.snackbarBottom)
                    .transition(.opacity)
                    .id(snackbar.id)
            }
        }
        .snackbarAutoDismiss(state.snackbar) { send(.snackbarDismissed) }
    }

    // MARK: 앱바

    private var appBar: some View {
        HStack {
            Text("memo.title", bundle: .module)
                .duriseoTextStyle(.titleLarge)
                .foregroundStyle(DuriseoColor.ink900)
                .accessibilityAddTraits(.isHeader)
            Spacer()
        }
        .padding(Board.appBarPadding)
        .frame(height: DuriseoSize.appBar)
    }

    // MARK: 고정된 핀

    private var pinSection: some View {
        VStack(alignment: .leading, spacing: Board.pinSectionGap) {
            HStack {
                HStack(spacing: Board.headerIconGap) {
                    DuriseoIcon.pinFill.image
                        .resizable()
                        .frame(width: Board.headerIcon, height: Board.headerIcon)
                        .foregroundStyle(DuriseoColor.brand700)
                        .accessibilityHidden(true)
                    Text("memo.pins.title", bundle: .module)
                        .duriseoTextStyle(.titleSmall)
                        .foregroundStyle(DuriseoColor.ink900)
                }
                .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("memo.count \(String(state.pinned.count))", bundle: .module)
                    .duriseoTextStyle(.footnote)
                    .foregroundStyle(DuriseoColor.ink500)
            }
            .accessibilityElement(children: .combine)
            if state.pinned.isEmpty {
                Text("memo.pins.empty", bundle: .module)
                    .duriseoTextStyle(.memoNote)
                    .foregroundStyle(DuriseoColor.ink600)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Board.emptyPinsPadding)
                    .overlay(
                        RoundedRectangle(cornerRadius: Board.emptyPinsRadius, style: .continuous)
                            .strokeBorder(DuriseoColor.line300, style: StrokeStyle(lineWidth: 1, dash: Board.emptyPinsDash))
                    )
            }
            ForEach(state.visiblePins) { memo in
                MemoPinCard(
                    memo: memo,
                    author: state.author(of: memo),
                    authorName: state.authorName(of: memo),
                    authorPhoto: state.authorPhoto(of: memo),
                    dateText: state.dateText(of: memo),
                    onTap: { send(.tapMemo(memo)) },
                    onTogglePin: { send(.togglePin(memo)) },
                    onToggleFavorite: { send(.toggleFavorite(memo)) }
                )
            }
            if state.showsMorePins {
                Button { send(.tapMorePins) } label: {
                    HStack(spacing: Board.moreGap) {
                        Text("memo.pins.more \(String(state.pinned.count))", bundle: .module)
                            .duriseoTextStyle(.smallButton)
                        DuriseoIcon.chevronRight.image
                            .resizable()
                            .frame(width: Board.moreIcon, height: Board.moreIcon)
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(DuriseoColor.ink900)
                    .frame(maxWidth: .infinity)
                    .frame(height: Board.moreHeight)
                    .background(RoundedRectangle(cornerRadius: Board.moreRadius, style: .continuous).fill(DuriseoColor.surface0))
                    .overlay(RoundedRectangle(cornerRadius: Board.moreRadius, style: .continuous).strokeBorder(DuriseoColor.line200, lineWidth: 1))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: 전체 메모

    private var listSection: some View {
        VStack(alignment: .leading, spacing: Board.listGap) {
            HStack {
                Text("memo.all.title", bundle: .module)
                    .duriseoTextStyle(.titleSmall)
                    .foregroundStyle(DuriseoColor.ink900)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("memo.count \(String(state.page.totalCount))", bundle: .module)
                    .duriseoTextStyle(.footnote)
                    .foregroundStyle(DuriseoColor.ink500)
            }
            .accessibilityElement(children: .combine)
            chips
            if state.showsFavoritesEmpty {
                Text("memo.favorites.empty", bundle: .module)
                    .duriseoTextStyle(.memoPreview)
                    .foregroundStyle(DuriseoColor.ink600)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Board.emptyVertical)
            }
            LazyVStack(spacing: 0) {
                ForEach(Array(state.page.items.enumerated()), id: \.element.id) { index, memo in
                    MemoRow(
                        memo: memo,
                        author: state.author(of: memo),
                        authorName: state.authorName(of: memo),
                        dateText: state.dateText(of: memo),
                        onTap: { send(.tapMemo(memo)) },
                        onTogglePin: { send(.togglePin(memo)) },
                        onToggleFavorite: { send(.toggleFavorite(memo)) }
                    )
                    .onAppear {
                        if index == state.page.items.count - 1 { send(.reachedEnd) }
                    }
                    // 메모 5개마다 그 뒤에 한 줄 광고 (FR-AD-01, D-185). 광고는 개수·정렬·5개 세기에 들어가지 않는다
                    if let slot = AdInterleave.slot(afterMemoAt: index) {
                        NativeAdRow(slots: ads, slot: slot)
                    }
                }
            }
        }
    }

    /// 보기 칩 [최신순 | 오래된순 | ★ 즐겨찾기 N]. 고른 칩은 `ink-900` 채움 (SCREENS SCR-MEMO-01)
    private var chips: some View {
        HStack(spacing: Board.chipGap) {
            chip(.newest) { Text("memo.view.newest", bundle: .module) }
            chip(.oldest) { Text("memo.view.oldest", bundle: .module) }
            chip(.favorites) {
                HStack(spacing: Board.chipIconGap) {
                    DuriseoIcon.starFill.image
                        .resizable()
                        .frame(width: Board.chipIcon, height: Board.chipIcon)
                        .accessibilityHidden(true)
                    Text("memo.view.favorites \(String(state.page.favoriteCount))", bundle: .module)
                }
            }
        }
        .padding(Board.chipRowPadding)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("memo.view.group", bundle: .module))
    }

    private func chip(_ view: MemoView, @ViewBuilder label: () -> some View) -> some View {
        let isOn = state.view == view
        return Button { send(.selectView(view)) } label: {
            label()
                .duriseoTextStyle(DuriseoTextStyle.chip.with(weight: isOn ? 600 : 500))
                .foregroundStyle(isOn ? DuriseoColor.onBrand : DuriseoColor.ink600)
                .padding(.horizontal, Board.chipPadding)
                .frame(height: Board.chipHeight)
                .background(Capsule().fill(isOn ? DuriseoColor.ink900 : DuriseoColor.surface0))
                .overlay(Capsule().strokeBorder(isOn ? Color.clear : DuriseoColor.line200, lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    // MARK: FAB

    private var fab: some View {
        Button { send(.tapAdd) } label: {
            DuriseoIcon.plus.image
                .resizable()
                .frame(width: Board.fabIcon, height: Board.fabIcon)
                .foregroundStyle(DuriseoColor.onBrand)
                .frame(width: DuriseoSize.fab, height: DuriseoSize.fab)
                .background(RoundedRectangle(cornerRadius: DuriseoRadius.fab, style: .continuous).fill(DuriseoColor.brand500))
                .duriseoShadow(.fab)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("memo.fab", bundle: .module))
        .padding(.trailing, Board.fabTrailing)
        .padding(.bottom, state.snackbar == nil ? Board.fabBottom : Board.fabBottomWithSnackbar)
        .animation(.easeOut(duration: 0.2), value: state.snackbar == nil)
    }
}

// MARK: - Preview

enum MemoSample {
    static let seoul = TimeZone(identifier: "Asia/Seoul")!
    /// 서울 2026-10-12 15:00
    static let now = Date(timeIntervalSince1970: 1_791_784_800)

    static func me(couple: Bool = true) -> Me {
        Me(
            id: "me", accountType: .member, nickname: "주코", timeZone: "Asia/Seoul", providers: [.google], hasProfileImage: false, profileImageVersion: nil,
            createdAt: Date(timeIntervalSince1970: 0),
            space: MeSpace(
                id: couple ? "c1" : "p1", type: couple ? .couple : .personal, myColor: "pick-orange",
                partner: couple ? MePartner(id: "partner", nickname: "민지", color: "pick-blue", hasProfileImage: false, profileImageVersion: nil) : nil,
                togetherColor: couple ? "pick-purple" : nil, startDate: nil, linkedAt: nil, importPending: false, importCounts: nil
            )
        )
    }

    static func memo(_ id: String, _ title: String?, _ body: String?, by author: String = "partner", hoursAgo: Double, pinned: Bool = false, favorite: Bool = false) -> Memo {
        let created = now.addingTimeInterval(-hoursAgo * 3600)
        return Memo(id: id, title: title, body: body, authorId: author, isPinned: pinned, pinnedAt: pinned ? created : nil, isFavorite: favorite, createdAt: created, updatedAt: created)
    }

    static let pinned: [Memo] = [
        memo("p1", "장보기", "우유, 계란, 두부, 대파, 사과", hoursAgo: 6.3, pinned: true),
        memo("p2", "여행 숙소 후보 정리했어", "세 곳 골라놨는데 주말 전까지 하나 골라줘!", hoursAgo: 5.8, pinned: true),
        memo("p3", "주말 집안일 분담", "토요일 장보기는 내가, 일요일 청소는 같이 하기", by: "me", hoursAgo: 4 * 24, pinned: true),
        memo("p4", "이번 달 데이트 통장 정리", "이번 달은 여행 때문에 조금 더 넣기로 했어요.", by: "me", hoursAgo: 11 * 24, pinned: true, favorite: true),
    ]

    static let list: [Memo] = [
        memo("m1", "선물 아이디어", "향수 같이 시향해보기, 지난번에 본 머플러", by: "me", hoursAgo: 20, favorite: true),
        memo("m2", "여행 준비물", "충전기, 여권 사본, 접이식 우산", hoursAgo: 3 * 24),
        memo("m3", nil, "부모님 생신 선물 같이 고르기\n생신 전 주말에 같이 보러 가자", hoursAgo: 7 * 24, favorite: true),
        memo("m4", "보고 싶은 영화", "[영화 제목] 외 2편", by: "me", hoursAgo: 10 * 24),
        memo("m5", "와이파이 비밀번호 바뀜", "공유기 뒷면 스티커에 새로 적어뒀어요", by: "me", hoursAgo: 380 * 24),
    ]

    static func state(view: MemoView = .newest, pinned: [Memo] = pinned, list: [Memo] = list, snackbar: Bool = false) -> MemoListState {
        var state = MemoListState(now: now, timeZone: seoul)
        state.me = me()
        state.view = view
        state.pinned = pinned
        state.page = MemoPage(items: list, totalCount: list.count, favoriteCount: 2, hasMore: false)
        state.loaded = true
        if snackbar { state.snackbar = SnackbarMessage(DataError.offline.message) }
        return state
    }
}

struct MemoPreviewColors: ViewModifier {
    func body(content: Content) -> some View {
        content
            .environment(\.personColors, PersonColors(myKey: "pick-orange", partnerKey: "pick-blue", togetherKey: "pick-purple"))
            .onAppear { DuriseoFonts.register() }
    }
}

#Preview("메모 목록") { MemoListScreen(state: MemoSample.state()) { _ in }.modifier(MemoPreviewColors()) }
#Preview("메모 고정 3개") { MemoListScreen(state: MemoSample.state(pinned: Array(MemoSample.pinned.prefix(3)))) { _ in }.modifier(MemoPreviewColors()) }
#Preview("메모 고정 없음") { MemoListScreen(state: MemoSample.state(pinned: [])) { _ in }.modifier(MemoPreviewColors()) }
#Preview("메모 즐겨찾기 없음") { MemoListScreen(state: MemoSample.state(view: .favorites, list: [])) { _ in }.modifier(MemoPreviewColors()) }
#Preview("메모 스낵바") { MemoListScreen(state: MemoSample.state(snackbar: true)) { _ in }.modifier(MemoPreviewColors()) }
