// 데이터 계층이 화면에 돌려주는 오류 (docs/ARCHITECTURE.md 3장).
// 리포지토리와 클라이언트는 `throws(DataError)`로 이 타입만 던진다 (단위 1 결정 2).

/// 데이터 계층의 오류. 서버 `message`는 담지 않는다. 화면에 쓰지 않고 로그용이기 때문이다 (API.md 1.1).
public enum DataError: Error, Equatable, Sendable {
    /// 서버가 오류 객체 `{code, message, details, traceId}`로 답한 경우 (API.md 1.1).
    case api(ApiError)
    /// 연결 없음, 시간 초과 같은 네트워크 오류 (NFR-OFF-02).
    case offline
}

/// 서버 오류 객체에서 앱이 쓰는 부분 (API.md 1.1).
public struct ApiError: Equatable, Sendable {
    /// 서버가 보낸 오류 코드 문자열 그대로
    public let code: String
    /// 코드별 추가 정보. 없거나 모양이 약속과 다르면 nil
    public let details: ErrorDetails?
    /// 서버 로그를 찾는 값. Debug 로그에만 남긴다
    public let traceId: String?

    public init(code: String, details: ErrorDetails? = nil, traceId: String? = nil) {
        self.code = code
        self.details = details
        self.traceId = traceId
    }

    /// `code`를 `ErrorCode`로 해석한 값. 모르는 코드면 nil (공통 오류로 처리한다).
    public var knownCode: ErrorCode? { ErrorCode(rawValue: code) }

    /// 서버 오류, JSON이 아닌 오류 본문, 모양이 맞지 않는 성공 본문, 서버 주소가 없는 빌드 (SCREENS 공통 "공통 오류")
    public static func internalError(traceId: String? = nil) -> ApiError {
        ApiError(code: ErrorCode.internalError.rawValue, traceId: traceId)
    }
}

/// 코드별 `details` (API.md 1.1 표). 표에 정한 코드만 읽는다.
public enum ErrorDetails: Equatable, Sendable {
    /// `VALIDATION_FAILED`, `DATE_OUT_OF_RANGE`: 틀린 필드 목록
    case fields([FieldError])
    /// `INVITE_REISSUE_TOO_SOON`, `INVITE_RATE_LIMITED`: 다시 할 수 있을 때까지 남은 초
    case retryAfter(seconds: Int)
    /// `APP_VERSION_UNSUPPORTED` (426): 맞은 강제 업데이트 규칙의 값 (API.md 1.1, D-180)
    case forceUpdate(ForceUpdateSignal)
}

/// `details.fields`의 한 항목. `rawReason`은 서버 문자열 그대로(`REQUIRED`, `TOO_LONG`, `INVALID` 등).
public struct FieldError: Equatable, Sendable {
    public let field: String
    public let rawReason: String

    public init(field: String, rawReason: String) {
        self.field = field
        self.rawReason = rawReason
    }
}
