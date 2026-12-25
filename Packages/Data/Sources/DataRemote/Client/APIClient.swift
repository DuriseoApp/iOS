import CoreCommon
import Domain
import Foundation
import OSLog

/// 서버 호출 (API.md 1장·1.1). 성공 본문은 봉투 없이 리소스 그대로이고, 오류는 `DataError`로 바꿔 던진다.
/// `auth`가 있으면 인증 경로에 access 토큰을 붙이고 401을 처리한다(API.md 1장): `TOKEN_EXPIRED`면 갱신 뒤 한 번 다시 보내고,
/// `SESSION_REPLACED`·`SESSION_INVALID`면 갱신 없이 세션을 끝낸다.
public final class APIClient: Sendable {
    private let config: APIClientConfig
    private let session: URLSession
    private let auth: AuthContext?
    private let forceUpdates: (any ForceUpdateSignals)?
    private let log: @Sendable (String) -> Void

    public init(
        config: APIClientConfig,
        session: URLSession = .shared,
        auth: AuthContext? = nil,
        forceUpdates: (any ForceUpdateSignals)? = nil,
        log: @escaping @Sendable (String) -> Void = { DuriseoLog.network.debug("\($0, privacy: .public)") }
    ) {
        self.config = config
        self.session = session
        self.auth = auth
        self.forceUpdates = forceUpdates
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

    /// 본문을 바이트 그대로 받는 요청 (프로필 사진 `image/jpeg`)
    public func data(_ request: APIRequest) async throws(DataError) -> Data {
        try await perform(request)
    }

    /// 본문이 없거나 읽지 않는 요청 (204 등)
    public func send(_ request: APIRequest) async throws(DataError) {
        _ = try await perform(request)
    }

    private func perform(_ request: APIRequest) async throws(DataError) -> Data {
        let usedToken = request.requiresAuth ? auth?.tokenStorage.current()?.accessToken : nil
        var (data, http) = try await execute(request, accessToken: usedToken)

        if http.statusCode == 401, let auth, let usedToken {
            switch ApiErrorParser.parse(data).error.knownCode {
            case .tokenExpired:
                // 갱신은 TokenRefresher가 한 번만 한다. 실패(세션 끊김, 오프라인)는 그 오류를 그대로 던진다
                let fresh = try await auth.refresher.freshAccessToken(replacing: usedToken)
                (data, http) = try await execute(request, accessToken: fresh)
                if http.statusCode == 401 {
                    await endSessionIfNeeded(ApiErrorParser.parse(data).error, auth: auth)
                }
            case .sessionReplaced, .sessionInvalid:
                await endSessionIfNeeded(ApiErrorParser.parse(data).error, auth: auth)
            default:
                break
            }
        }

        if (200..<300).contains(http.statusCode) {
            return data
        }
        let parsed = ApiErrorParser.parse(data)
        // 426: 어느 요청이든 강제 업데이트 팝업을 띄운다. 토큰·기기 데이터는 지우지 않는다 (API.md 4.9 7단계, D-180)
        if http.statusCode == 426, parsed.error.knownCode == .appVersionUnsupported {
            let signal: ForceUpdateSignal
            if case .forceUpdate(let value) = parsed.error.details {
                signal = value
            } else {
                signal = .fromDetails(ruleId: nil, title: nil, body: nil, image: nil, imageAlt: nil)
            }
            forceUpdates?.received(signal)
        }
        if config.logsFullTraffic {
            log("오류 \(http.statusCode) code=\(parsed.error.code) traceId=\(parsed.error.traceId ?? "-") message=\(parsed.message ?? "-")")
        }
        throw DataError.api(parsed.error)
    }

    private func endSessionIfNeeded(_ error: ApiError, auth: AuthContext) async {
        switch error.knownCode {
        case .sessionReplaced: await auth.sessionEnding.endSession(.replaced)
        case .sessionInvalid: await auth.sessionEnding.endSession(.invalid)
        default: break
        }
    }

    /// 한 번 보내고 응답을 그대로 돌려준다 (상태 코드 판단은 부르는 쪽)
    private func execute(_ request: APIRequest, accessToken: String?) async throws(DataError) -> (Data, HTTPURLResponse) {
        guard var urlRequest = makeURLRequest(request) else {
            log("서버 주소가 없어 요청하지 않아요: \(request.method.rawValue) \(request.path)")
            throw DataError.api(.internalError())
        }
        if let accessToken {
            urlRequest.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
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
        return (data, http)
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
        // 사진 올리기(multipart)는 본문 대신 크기만 남긴다
        let isMultipart = request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/") == true
        let body = request.httpBody.map { isMultipart ? "<\($0.count) bytes multipart>" : String(decoding: $0, as: UTF8.self) } ?? ""
        log("\(line) \(request.url?.query ?? "") [\(headers)] \(body)")
    }

    private func logResponse(_ response: HTTPURLResponse, data: Data, for request: URLRequest) {
        let line = "← \(response.statusCode) \(request.httpMethod ?? "") \(request.url?.path ?? "")"
        guard config.logsFullTraffic else {
            log(line)
            return
        }
        // 사진 같은 바이너리 본문은 크기만 남긴다
        let contentType = response.value(forHTTPHeaderField: "Content-Type") ?? ""
        if contentType.hasPrefix("image/") {
            log("\(line) <\(data.count) bytes \(contentType)>")
        } else {
            log("\(line) \(String(decoding: data, as: UTF8.self))")
        }
    }
}
