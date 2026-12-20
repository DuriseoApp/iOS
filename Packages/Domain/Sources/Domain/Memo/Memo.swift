import Foundation

/// 메모 (API.md 3.4 `Memo`). 닉네임은 없고 `authorId`로 나·상대를 가린다 (D-57)
public struct Memo: Codable, Equatable, Sendable, Identifiable {
    public let id: String
    /// 앞뒤 공백을 지운 값. 없으면 nil
    public let title: String?
    /// 본문 전체. 공백·줄바꿈뿐이었으면 nil
    public let body: String?
    public let authorId: String
    public let isPinned: Bool
    public let pinnedAt: Date?
    /// 요청자 기준 즐겨찾기 (R-06)
    public let isFavorite: Bool
    public let createdAt: Date
    public let updatedAt: Date

    public init(id: String, title: String?, body: String?, authorId: String, isPinned: Bool, pinnedAt: Date?, isFavorite: Bool, createdAt: Date, updatedAt: Date) {
        self.id = id
        self.title = title
        self.body = body
        self.authorId = authorId
        self.isPinned = isPinned
        self.pinnedAt = pinnedAt
        self.isFavorite = isFavorite
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

/// 메모 목록 보기 (`GET /memos?view=`, FR-MEMO-01 AC2)
public enum MemoView: String, CaseIterable, Codable, Sendable {
    case newest
    case oldest
    case favorites
}

/// 한 보기의 기기 저장 목록. 고정 메모는 들어 있지 않다 (D-130)
public struct MemoPage: Equatable, Sendable {
    public let items: [Memo]
    /// 이 보기의 전체 개수 (고정 제외, "전체 메모 N개")
    public let totalCount: Int
    /// 고정되지 않은 내 즐겨찾기 개수 ("★ 즐겨찾기 N")
    public let favoriteCount: Int
    public let hasMore: Bool

    public init(items: [Memo], totalCount: Int, favoriteCount: Int, hasMore: Bool) {
        self.items = items
        self.totalCount = totalCount
        self.favoriteCount = favoriteCount
        self.hasMore = hasMore
    }

    public static let empty = MemoPage(items: [], totalCount: 0, favoriteCount: 0, hasMore: false)
}

/// 메모. 화면은 기기 저장소 값(`observe…`)만 구독하고 서버 값은 `refresh…`·`loadMore`가 넣는다.
/// 응답 순서를 그대로 저장하고 다시 정렬하지 않는다 (API.md 3.4 "앱 동작").
/// 고정·즐겨찾기는 온라인에서만 한다(아니면 `DataError.offline`). 성공하면 그 보기의 첫 페이지와 고정 메모를 다시 받는다.
/// 404 `NOT_FOUND`면 기기의 그 메모를 지우고 오류를 던진다 (D-121)
public protocol MemoRepository: Sendable {
    func observe(_ view: MemoView) -> AsyncStream<MemoPage>
    /// 첫 페이지부터 다시 받아 바꿔 넣는다
    func refresh(_ view: MemoView) async throws(DataError)
    /// 저장된 다음 커서로 이어 받는다. 더 없으면 아무것도 하지 않는다
    func loadMore(_ view: MemoView) async throws(DataError)
    /// 고정 메모 전체, 최근 고정순 (`GET /memos/pinned`)
    func observePinned() -> AsyncStream<[Memo]>
    func refreshPinned() async throws(DataError)
    /// `PUT`(true)·`DELETE`(false) `/memos/{id}/pin`. 성공하면 `view`의 첫 페이지와 고정 메모를 다시 받는다
    func setPinned(id: String, _ pinned: Bool, refreshing view: MemoView) async throws(DataError)
    /// `PUT`(true)·`DELETE`(false) `/memos/{id}/favorite`. 성공하면 `view`의 첫 페이지와 고정 메모를 다시 받는다
    func setFavorite(id: String, _ favorite: Bool, refreshing view: MemoView) async throws(DataError)
}

/// 메모 표시 규칙
public enum MemoRules {
    /// 목록 고정 영역에 보이는 개수. 넘으면 "고정 메모 전체 보기" (FR-MEMO-05 AC2·AC3)
    public static let visiblePins = 3
    /// 본문 첫 줄 최대 길이 (D-131, D-82 기준 코드 포인트)
    public static let firstLineMax = 50

    /// 목록·카드 제목: 제목이 있으면 그대로, 없으면 본문 첫 줄 (D-131)
    public static func displayTitle(of memo: Memo) -> String {
        if let title = memo.title, !title.isEmpty { return title }
        return firstLine(of: memo.body)
    }

    /// 본문에서 앞뒤 공백을 지운 뒤 첫 번째 비어 있지 않은 줄. 50글자를 넘으면 49글자 뒤에 "…" (D-131)
    public static func firstLine(of body: String?) -> String {
        guard let body else { return "" }
        let line = body.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty } ?? ""
        let scalars = line.unicodeScalars
        guard scalars.count > firstLineMax else { return line }
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars.prefix(firstLineMax - 1))
        return String(view) + "…"
    }

    /// 목록 미리보기: 제목이 있으면 본문, 없으면 제목으로 쓴 첫 줄 다음부터의 본문
    public static func preview(of memo: Memo) -> String {
        guard let body = memo.body else { return "" }
        if let title = memo.title, !title.isEmpty { return body.trimmingCharacters(in: .whitespacesAndNewlines) }
        let lines = body.trimmingCharacters(in: .whitespacesAndNewlines).split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        guard let index = lines.firstIndex(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) else { return "" }
        return lines.dropFirst(index + 1).joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
