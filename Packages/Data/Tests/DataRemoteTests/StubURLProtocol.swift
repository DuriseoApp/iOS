import Foundation
import os

/// 가짜 서버 (CONVENTIONS "테스트"). 테스트마다 다른 호스트를 쓰므로 테스트가 동시에 돌아도 섞이지 않는다.
final class StubURLProtocol: URLProtocol {
    enum Reply: Sendable {
        case response(status: Int, body: Data)
        case failure(URLError.Code)
    }

    private static let replies = OSAllocatedUnfairLock(initialState: [String: Reply]())
    private static let recorded = OSAllocatedUnfairLock(initialState: [String: [URLRequest]]())

    /// 새 호스트를 만들고 그 호스트의 응답을 정한다
    static func register(_ reply: Reply) -> String {
        let host = "stub-\(UUID().uuidString.lowercased()).test"
        replies.withLock { $0[host] = reply }
        return host
    }

    static func requests(host: String) -> [URLRequest] {
        recorded.withLock { $0[host] ?? [] }
    }

    static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        var request = self.request
        if request.httpBody == nil, let stream = request.httpBodyStream {
            request.httpBody = Self.readAll(stream)
        }
        let copy = request
        let host = copy.url?.host ?? ""
        Self.recorded.withLock { $0[host, default: []].append(copy) }

        switch Self.replies.withLock({ $0[host] }) {
        case .response(let status, let body):
            let response = HTTPURLResponse(url: copy.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: body)
            client?.urlProtocolDidFinishLoading(self)
        case .failure(let code):
            client?.urlProtocol(self, didFailWithError: URLError(code))
        case nil:
            client?.urlProtocol(self, didFailWithError: URLError(.cannotFindHost))
        }
    }

    override func stopLoading() {}

    private static func readAll(_ stream: InputStream) -> Data {
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count <= 0 { break }
            data.append(buffer, count: count)
        }
        return data
    }
}

/// 로그를 모으는 곳 (NFR-SEC-01 테스트)
final class LogCollector: Sendable {
    private let lines = OSAllocatedUnfairLock(initialState: [String]())

    var all: [String] { lines.withLock { $0 } }

    var sink: @Sendable (String) -> Void {
        { [lines] line in lines.withLock { $0.append(line) } }
    }
}
