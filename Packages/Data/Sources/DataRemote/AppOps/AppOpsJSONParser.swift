import Domain
import Foundation

/// 서버 응답 `{"items":[…]}`와 Remote Config 값(같은 모양의 JSON 문자열)을 **같은 코드로** 읽는다 (D-176, D-177, API.md 3.7).
///
/// Remote Config 값은 서버가 검사하지 않으므로 항목마다 따로 읽고, 읽을 수 없는 항목은 건너뛴다(Android `AppOpsJsonParser`와 같음):
/// - 모르는 필드는 무시한다.
/// - 공지: `id`(1~50자 `[a-z0-9_-]`)·`closable`(boolean)이 없거나 틀림, `platform`·일시 형식이 틀림.
/// - 규칙: `id`·`mode`·`platform`·`build`가 없거나 모르는 값이 틀림 (`build.op`별 필수값, 음수, `RANGE`의 `min` > `max`, `IN`이 비어 있음).
/// - D-183: `title`·`body`·`imageAlt`·`linkText`가 빈 문자열, 제목 없이 본문만 있음, 제목이 없는데 `https://` 이미지나 `imageAlt`가 없음.
/// - 건너뛰지 않고 고치는 것: `linkUrl`이 `https://`가 아니면 링크 버튼 없음, `image`가 `preset:` 4종·`https://`가 아니면 이미지 없음.
///
/// 최상위가 JSON이 아니거나 `items`가 배열이 아니면 빈 목록이다. 던지지 않는다
public enum AppOpsJSONParser {
    public static func notices(_ data: Data?) -> [AppNotice] {
        items(data).compactMap(notice)
    }

    public static func rules(_ data: Data?) -> [AppUpdateRule] {
        items(data).compactMap(rule)
    }

    private static func items(_ data: Data?) -> [Any] {
        guard let data, !data.isEmpty,
              let root = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) as? [String: Any],
              let items = root["items"] as? [Any] else { return [] }
        return items
    }

    // MARK: 항목

    private static func notice(_ element: Any) -> AppNotice? {
        guard let object = element as? [String: Any],
              let id = id(object),
              let closable = bool(object["closable"]),
              let text = text(object),
              case .value(let platformRaw) = optionalString(object["platform"]),
              case .value(let startsAt) = date(object["startsAt"]),
              case .value(let endsAt) = date(object["endsAt"]),
              case .value(let linkText) = optionalNonEmptyString(object["linkText"]) else { return nil }
        var platform: AppPlatform?
        if let platformRaw {
            guard let parsed = AppPlatform(rawValue: platformRaw) else { return nil }
            platform = parsed
        }
        let linkURL = object["linkUrl"] as? String
        let link = linkText.flatMap { text in linkURL.flatMap { AppOpsText.isHTTPS($0) ? PopupLink(text: text, url: $0) : nil } }
        return AppNotice(id: id, closable: closable, title: text.title, body: text.body, image: text.image, imageAlt: text.imageAlt, link: link, platform: platform, startsAt: startsAt, endsAt: endsAt)
    }

    private static func rule(_ element: Any) -> AppUpdateRule? {
        guard let object = element as? [String: Any],
              let id = id(object),
              let mode = (object["mode"] as? String).flatMap(UpdateMode.init(rawValue:)),
              let platform = (object["platform"] as? String).flatMap(AppPlatform.init(rawValue:)),
              let build = build(object["build"]),
              let text = text(object) else { return nil }
        var os: OsCondition?
        if let raw = object["osVersion"], !(raw is NSNull) {
            guard let parsed = osCondition(raw) else { return nil }
            os = parsed
        }
        // 규칙에 image가 없으면(null·생략) 앱은 preset:update를 쓴다 (FR-APP-02 AC7). 모르는 값은 이미지 없음 그대로다
        let rawImage = object["image"]
        let image: PopupImage = (rawImage == nil || rawImage is NSNull) ? .preset(.update) : text.image
        return AppUpdateRule(id: id, mode: mode, platform: platform, build: build, os: os, title: text.title, body: text.body, image: image, imageAlt: text.imageAlt)
    }

    private static func build(_ element: Any?) -> BuildCondition? {
        guard let object = element as? [String: Any], let op = object["op"] as? String else { return nil }
        switch op {
        case "EQ": return nonNegative(object["value"]).map(BuildCondition.eq)
        case "LTE": return nonNegative(object["value"]).map(BuildCondition.lte)
        case "GTE": return nonNegative(object["value"]).map(BuildCondition.gte)
        case "RANGE":
            guard let min = nonNegative(object["min"]), let max = nonNegative(object["max"]), min <= max else { return nil }
            return .range(min: min, max: max)
        case "IN":
            guard let array = object["values"] as? [Any], !array.isEmpty else { return nil }
            var values = Set<Int>()
            for item in array {
                guard let value = nonNegative(item) else { return nil }
                values.insert(value)
            }
            return .among(values)
        default:
            return nil
        }
    }

    private static func osCondition(_ element: Any) -> OsCondition? {
        guard let object = element as? [String: Any] else { return nil }
        func bound(_ key: String) -> Int?? {
            guard let raw = object[key], !(raw is NSNull) else { return .some(nil) }
            guard let value = nonNegative(raw) else { return nil }
            return .some(value)
        }
        guard let min = bound("min"), let max = bound("max") else { return nil }
        if min == nil, max == nil { return nil }
        if let min, let max, min > max { return nil }
        return OsCondition(min: min, max: max)
    }

    // MARK: 제목·본문·이미지 조합 (D-183)

    private struct Text {
        let title: String?
        let body: String?
        let image: PopupImage
        let imageAlt: String?
    }

    private static func text(_ object: [String: Any]) -> Text? {
        guard case .value(let title) = optionalNonEmptyString(object["title"]),
              case .value(let body) = optionalNonEmptyString(object["body"]),
              case .value(let imageAlt) = optionalNonEmptyString(object["imageAlt"]) else { return nil }
        let image = PopupImage.parse(object["image"] as? String)
        if title == nil {
            // 이미지만 넣은 팝업: 본문만 있고 제목 없음은 안 되고, https 이미지와 imageAlt가 있어야 한다
            guard body == nil, image.isWeb, imageAlt != nil else { return nil }
        }
        return Text(title: title, body: body, image: image, imageAlt: imageAlt)
    }

    // MARK: 낱개

    private enum Field<T> {
        case value(T?)
        case invalid
    }

    private static func id(_ object: [String: Any]) -> String? {
        guard let id = object["id"] as? String, (1...50).contains(id.count),
              id.unicodeScalars.allSatisfy({ ("a"..."z").contains($0) || ("0"..."9").contains($0) || $0 == "_" || $0 == "-" }) else { return nil }
        return id
    }

    /// JSON의 true/false만 (숫자 1·0은 아니다)
    private static func bool(_ value: Any?) -> Bool? {
        guard let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else { return nil }
        return number.boolValue
    }

    private static func nonNegative(_ value: Any?) -> Int? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
        let double = number.doubleValue
        guard double >= 0, double.rounded() == double, double <= Double(Int32.max) else { return nil }
        return Int(double)
    }

    private static func optionalString(_ value: Any?) -> Field<String> {
        if value == nil || value is NSNull { return .value(nil) }
        if let string = value as? String { return .value(string) }
        return .invalid
    }

    /// 빈 문자열은 null로 보지 않고 읽을 수 없는 값이다 (API.md 3.7)
    private static func optionalNonEmptyString(_ value: Any?) -> Field<String> {
        switch optionalString(value) {
        case .value(let string?) where string.isEmpty: return .invalid
        case let other: return other
        }
    }

    /// `YYYY-MM-DDTHH:MM:SSZ`. 형식이 틀리면 읽을 수 없음
    private static func date(_ value: Any?) -> Field<Date> {
        switch optionalString(value) {
        case .invalid: return .invalid
        case .value(nil): return .value(nil)
        case .value(let string?):
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime]
            guard let date = formatter.date(from: string) else { return .invalid }
            return .value(date)
        }
    }
}
