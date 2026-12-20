import Foundation
import Testing
@testable import Domain

private func memo(title: String?, body: String?) -> Memo {
    Memo(id: "m", title: title, body: body, authorId: "me", isPinned: false, pinnedAt: nil, isFavorite: false, createdAt: .distantPast, updatedAt: .distantPast)
}

@Suite("메모 표시 규칙 (D-131)")
struct MemoRulesTests {
    @Test("D-131 제목이 있으면 제목을 그대로 쓰고 미리보기는 본문")
    func titleFirst() {
        let m = memo(title: "장보기", body: "\n우유, 계란\n")
        #expect(MemoRules.displayTitle(of: m) == "장보기")
        #expect(MemoRules.preview(of: m) == "우유, 계란")
    }

    @Test("D-131 제목이 없으면 본문 첫 비지 않은 줄을 제목으로, 나머지를 미리보기로")
    func previewTitle() {
        let m = memo(title: nil, body: "  \n\n  첫 줄  \n둘째 줄\n셋째 줄")
        #expect(MemoRules.displayTitle(of: m) == "첫 줄")
        #expect(MemoRules.preview(of: m) == "둘째 줄\n셋째 줄")
    }

    @Test("D-131 50글자를 넘으면 49글자 뒤에 줄임표")
    func longFirstLine() {
        let line = String(repeating: "가", count: 51)
        let title = MemoRules.firstLine(of: line)
        #expect(title.unicodeScalars.count == 50)
        #expect(title.hasSuffix("…"))
        #expect(MemoRules.firstLine(of: String(repeating: "가", count: 50)) == String(repeating: "가", count: 50))
    }

    @Test("제목도 본문도 없으면 빈 문자열")
    func empty() {
        #expect(MemoRules.displayTitle(of: memo(title: nil, body: nil)) == "")
        #expect(MemoRules.preview(of: memo(title: nil, body: nil)) == "")
    }

    @Test("API Memo 디코딩")
    func decode() throws {
        let json = #"{"id":"m1","title":null,"body":"우유","authorId":"u1","isPinned":true,"pinnedAt":"2026-10-12T00:00:00Z","isFavorite":false,"createdAt":"2026-10-11T00:00:00Z","updatedAt":"2026-10-11T00:00:00Z"}"#
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let m = try decoder.decode(Memo.self, from: Data(json.utf8))
        #expect(m.title == nil)
        #expect(m.isPinned)
        #expect(m.pinnedAt != nil)
    }
}

@Suite("메모 쓰기 규칙 (D-132, D-133)")
struct MemoWriteRulesTests {
    @Test("D-132 제목은 앞뒤 공백을 지우고 본문은 그대로 두되 공백뿐이면 빈 값")
    func normalize() {
        #expect(MemoRules.normalizeTitle("  장보기 ") == "장보기")
        #expect(MemoRules.normalizeTitle("   ") == nil)
        #expect(MemoRules.normalizeBody("  우유\n\n") == "  우유\n\n")
        #expect(MemoRules.normalizeBody(" \n \n") == nil)
    }

    @Test("FR-MEMO-02 AC2 제목과 본문이 모두 비면 저장할 수 없다")
    func canSave() {
        #expect(!MemoRules.canSave(title: " ", body: "\n "))
        #expect(MemoRules.canSave(title: "", body: "우유"))
        #expect(MemoRules.canSave(title: "장보기", body: ""))
    }

    @Test("D-133 제목 50자 본문 5000자에서 더 입력되지 않는다")
    func maxLength() {
        #expect(MemoRules.limit(String(repeating: "가", count: 60), max: MemoRules.titleMax).unicodeScalars.count == 50)
        #expect(MemoRules.limit(String(repeating: "a", count: 5001), max: MemoRules.bodyMax).count == 5000)
    }

    @Test("FR-MEMO-03 AC4 바꾼 것이 없으면 비어 있다")
    func emptyPatch() {
        #expect(MemoPatch().isEmpty)
        #expect(!MemoPatch(body: .some(nil)).isEmpty)
    }
}
