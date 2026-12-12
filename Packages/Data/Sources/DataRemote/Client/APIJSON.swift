import Foundation

/// API JSON 규칙 (API.md 1장): 필드는 camelCase, 일시는 ISO 8601 UTC 초 단위 `YYYY-MM-DDTHH:MM:SSZ`, 날짜는 `YYYY-MM-DD`(`LocalDate`가 직접 읽고 쓴다).
/// 요청은 `...Z`만 보내고, 응답에 소수 초가 와도 읽는다.
enum APIJSON {
    static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let text = try container.decode(String.self)
            if let date = try? Date(text, strategy: .iso8601) { return date }
            if let date = try? Date(text, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "ISO 8601 UTC 일시가 아니에요: \(text)")
        }
        return decoder
    }

    static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(formatDate(date))
        }
        return encoder
    }

    /// `2026-10-17T06:30:00Z` (UTC, 초 단위)
    static func formatDate(_ date: Date) -> String {
        date.formatted(.iso8601)
    }
}
