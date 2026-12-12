import Testing
@testable import Domain

@Suite("오류 타입 (API.md 5장, ARCHITECTURE 3장)")
struct ErrorCodeTests {
    @Test("API 5장 ErrorCode는 앱이 받는 27개다")
    func count() {
        #expect(ErrorCode.allCases.count == 27)
    }

    @Test("API 5장 ErrorCode 원문은 서버 문자열과 같다")
    func rawValues() {
        #expect(ErrorCode.validationFailed.rawValue == "VALIDATION_FAILED")
        #expect(ErrorCode.sessionReplaced.rawValue == "SESSION_REPLACED")
        #expect(ErrorCode.inviteReissueTooSoon.rawValue == "INVITE_REISSUE_TOO_SOON")
        #expect(ErrorCode.appVersionUnsupported.rawValue == "APP_VERSION_UNSUPPORTED")
        #expect(ErrorCode.internalError.rawValue == "INTERNAL_ERROR")
    }

    @Test("API 5장 아는 코드는 knownCode로 해석한다")
    func knownCode() {
        #expect(ApiError(code: "NOT_FOUND").knownCode == .notFound)
    }

    @Test("API 5장 모르는 코드는 knownCode가 nil이다")
    func unknownCode() {
        #expect(ApiError(code: "SOMETHING_NEW").knownCode == nil)
    }
}
