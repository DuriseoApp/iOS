import CoreCommon
import Domain
import Foundation
import OSLog

/// 서버 호출 (API.md 1장·1.1). 성공 본문은 봉투 없이 리소스 그대로이고, 오류는 `DataError`로 바꿔 던진다.
/// 인증(토큰, 갱신)은 단위 2에서 붙인다.
public final class APIClient: Sendable {
    private let config: APIClientConfig
    private let session: URLSession
    private let log: @Sendable (String) -> Void

    public init(
        config: APIClientConfig,
        session: URLSession = .shared,
        log: @escaping @Sendable (String) -> Void = { DuriseoLog.network.debug("\($0, privacy: .public)") }
    ) {
        self.config = config
        self.session = session
        self.log = log
    }

    /// 본문을 `Response`로 읽는 요청 (200·201). 본문 모양이 맞지 않으면 `INTERNAL_ERROR`
    public func send<Response: Decodable & Sendable>(_ request: APIRequest, as type: Response.Type = Response.self) async throws(DataError) -> Response {
        let data = try await perform(request)
        do {
            return try APIJSON.makeDecoder().decode(Response.self, from: data)
        } catch {
            log("응답 본문을 읽지 못했어요: \(request.method.rawValue) \(request.path) \(error)")
            throw DataError.api(.internalError())
        }
    }

    /// 본문이 없거나 읽지 않는 요청 (204 등)
    public func send(_ request: APIRequest) async throws(DataError) {
        _ = try await perform(request)
    }

    private func perform(_ request: APIRequest) async throws(DataError) -> Data {
        guard let urlRequest = makeURLRequest(request) else {
            log("서버 주소가 없어 요청하지 않아요: \(request.method.rawValue) \(request.path)")
            throw DataError.api(.internalError())
        }
        logRequest(urlRequest)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: urlRequest)
        } catch {
            // 연결 없음, 시간 초과, 그 밖의 네트워크 오류 (NFR-OFF-02, ARCHITECTURE 3장)
            log("네트워크 오류: \(request.method.rawValue) \(request.path) \(error.localizedDescription)")
            throw DataError.offline
        }
        guard let http = response as? HTTPURLResponse else {
            throw DataError.api(.internalError())
        }
        logResponse(http, data: data, for: urlRequest)

        if (200..<300).contains(http.statusCode) {
            return data
        }
        let parsed = ApiErrorParser.parse(data)
        if config.logsFullTraffic {
            log("오류 \(http.statusCode) code=\(parsed.error.code) traceId=\(parsed.error.traceId ?? "-") message=\(parsed.message ?? "-")")
        }
        throw DataError.api(parsed.error)
    }

    /// `https://<host>/api/v1<path>?<query>`. 호스트가 비어 있으면 nil
    func makeURLRequest(_ request: APIRequest) -> URLRequest? {
        let host = config.host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !host.isEmpty else { return nil }
        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        components.path = "/api/v1" + request.path
        if !request.query.isEmpty {
            components.queryItems = request.query
        }
        guard let url = components.url else { return nil }

        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = request.method.rawValue
        urlRequest.httpBody = request.body
        urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")
        for (name, value) in request.headers {
            urlRequest.setValue(value, forHTTPHeaderField: name)
        }
        // 모든 요청에 공통 헤더 4개 (API.md 1장, D-182, D-194)
        urlRequest.setValue(CommonHeader.platformValue, forHTTPHeaderField: CommonHeader.platform)
        urlRequest.setValue(config.appVersion, forHTTPHeaderField: CommonHeader.appVersion)
        urlRequest.setValue(config.appBuild, forHTTPHeaderField: CommonHeader.appBuild)
        urlRequest.setValue(String(config.osMajorVersion), forHTTPHeaderField: CommonHeader.osVersion)
        return urlRequest
    }

    private func logRequest(_ request: URLRequest) {
        let line = "→ \(request.httpMethod ?? "") \(request.url?.path ?? "")"
        guard config.logsFullTraffic else {
            log(line)
            return
        }
        let headers = (request.allHTTPHeaderFields ?? [:]).sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)" }.joined(separator: ", ")
        let body = request.httpBody.map { String(decoding: $0, as: UTF8.self) } ?? ""
        log("\(line) \(request.url?.query ?? "") [\(headers)] \(body)")
    }

    private func logResponse(_ response: HTTPURLResponse, data: Data, for request: URLRequest) {
        let line = "← \(response.statusCode) \(request.httpMethod ?? "") \(request.url?.path ?? "")"
        guard config.logsFullTraffic else {
            log(line)
            return
        }
        log("\(line) \(String(decoding: data, as: UTF8.self))")
    }
}
