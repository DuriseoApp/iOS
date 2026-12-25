import Domain
import Foundation

/// 오류 본문 `{code, message, details, traceId}`를 읽는다 (API.md 1.1).
/// JSON이 아니거나 `code`가 없으면 `INTERNAL_ERROR` (SCREENS 공통 "공통 오류": 프록시 HTML, 빈 본문 등).
enum ApiErrorParser {
    struct Parsed {
        let error: ApiError
        /// 로그용. 화면에 쓰지 않는다
        let message: String?
    }

    private struct Body: Decodable {
        let code: String
        let message: String?
        let details: JSONValue?
        let traceId: String?
    }

    static func parse(_ data: Data) -> Parsed {
        guard let body = try? JSONDecoder().decode(Body.self, from: data) else {
            return Parsed(error: .internalError(), message: nil)
        }
        let details = parseDetails(code: body.code, details: body.details)
        return Parsed(error: ApiError(code: body.code, details: details, traceId: body.traceId), message: body.message)
    }

    /// 표(API.md 1.1)에 정한 코드만 읽는다. 모양이 약속과 다르면 nil (앱이 죽지 않게)
    static func parseDetails(code: String, details: JSONValue?) -> ErrorDetails? {
        guard case .object(let object) = details else { return nil }
        switch ErrorCode(rawValue: code) {
        case .validationFailed, .dateOutOfRange:
            guard case .array(let items) = object["fields"] else { return nil }
            let fields = items.compactMap { item -> FieldError? in
                guard case .object(let field) = item,
                      case .string(let name) = field["field"],
                      case .string(let reason) = field["reason"] else { return nil }
                return FieldError(field: name, rawReason: reason)
            }
            return .fields(fields)
        case .inviteReissueTooSoon, .inviteRateLimited:
            guard case .number(let seconds) = object["retryAfterSeconds"], seconds.rounded() == seconds else { return nil }
            return .retryAfter(seconds: Int(seconds))
        case .appVersionUnsupported:
            func text(_ key: String) -> String? {
                if case .string(let value) = object[key] { return value }
                return nil
            }
            return .forceUpdate(.fromDetails(ruleId: text("ruleId"), title: text("title"), body: text("body"), image: text("image"), imageAlt: text("imageAlt")))
        default:
            return nil
        }
    }
}

/// 모양을 모르는 JSON 값 (`details`처럼 코드마다 모양이 다른 필드)
enum JSONValue: Decodable, Equatable, Sendable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case object([String: JSONValue])
    case array([JSONValue])
    case null

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else {
            self = .object(try container.decode([String: JSONValue].self))
        }
    }
}
