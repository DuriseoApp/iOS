import Domain
import Foundation
import Testing
@testable import DataRemote

private func json(_ text: String) -> Data { Data(text.utf8) }

private func client(_ host: String, forceUpdates: (any ForceUpdateSignals)? = nil) -> APIClient {
    APIClient(config: APIClientConfig(host: host, appVersion: "1.0.0", appBuild: "10", osMajorVersion: 17, logsFullTraffic: false), session: StubURLProtocol.makeSession(), forceUpdates: forceUpdates, log: { _ in })
}

@Suite("공지·규칙 읽기 (API.md 3.7, D-176, D-177, D-183)")
struct AppOpsJSONParserTests {
    @Test("FR-APP-01 AC3 공지 값을 읽고 링크는 글자와 https 주소가 둘 다 있을 때만")
    func notices() {
        let data = json(#"""
        {"items":[
          {"id":"maint-1","closable":false,"title":"점검","body":"본문","image":"preset:maintenance","imageAlt":null,"linkText":"보기","linkUrl":"https://a.com","platform":"IOS","startsAt":"2026-12-01T00:00:00Z","endsAt":null,"extra":1},
          {"id":"n2","closable":true,"title":"안내","body":null,"image":"ftp://x","imageAlt":null,"linkText":"보기","linkUrl":"http://a.com","platform":null,"startsAt":null,"endsAt":null}
        ]}
        """#)
        let notices = AppOpsJSONParser.notices(data)
        #expect(notices.count == 2)
        #expect(notices[0].closable == false && notices[0].image == .preset(.maintenance) && notices[0].link == PopupLink(text: "보기", url: "https://a.com") && notices[0].platform == .ios)
        #expect(notices[0].startsAt == Date(timeIntervalSince1970: 1_796_083_200))
        #expect(notices[1].image == .none && notices[1].link == nil)
    }

    @Test("D-183 읽을 수 없는 항목은 건너뛴다")
    func skips() {
        let data = json(#"""
        {"items":[
          {"id":"Bad ID","closable":true,"title":"a"},
          {"id":"a","closable":"true","title":"a"},
          {"id":"b","closable":true,"title":""},
          {"id":"c","closable":true,"title":null,"body":"본문만","image":"https://x.com/a.png","imageAlt":"대체"},
          {"id":"d","closable":true,"title":null,"image":"preset:notice","imageAlt":"대체"},
          {"id":"e","closable":true,"title":null,"image":"https://x.com/a.png","imageAlt":"대체"},
          {"id":"f","closable":true,"title":"a","platform":"WEB"},
          {"id":"g","closable":true,"title":"a","startsAt":"2026-12-01"}
        ]}
        """#)
        #expect(AppOpsJSONParser.notices(data).map(\.id) == ["e"])
        #expect(AppOpsJSONParser.notices(json("not json")).isEmpty)
        #expect(AppOpsJSONParser.notices(json(#"{"items":{}}"#)).isEmpty)
    }

    @Test("FR-APP-02 AC1 AC7 규칙: 빌드 조건, OS 조건, 이미지가 없으면 preset:update")
    func rules() {
        let data = json(#"""
        {"items":[
          {"id":"r1","mode":"FORCE","platform":"IOS","build":{"op":"RANGE","value":null,"min":5,"max":9,"values":null},"osVersion":{"min":16,"max":null},"title":"t","body":null,"image":null,"imageAlt":null},
          {"id":"r2","mode":"RECOMMEND","platform":"ANDROID","build":{"op":"IN","values":[1,2]},"osVersion":null,"title":"t","image":"preset:nope"},
          {"id":"r3","mode":"FORCE","platform":"IOS","build":{"op":"RANGE","min":9,"max":5},"title":"t"},
          {"id":"r4","mode":"FORCE","platform":"IOS","build":{"op":"IN","values":[]},"title":"t"},
          {"id":"r5","mode":"FORCE","platform":"IOS","build":{"op":"EQ","value":-1},"title":"t"},
          {"id":"r6","mode":"MAYBE","platform":"IOS","build":{"op":"EQ","value":1},"title":"t"},
          {"id":"r7","mode":"FORCE","platform":"IOS","build":{"op":"EQ","value":1},"osVersion":{"min":null,"max":null},"title":"t"}
        ]}
        """#)
        let rules = AppOpsJSONParser.rules(data)
        #expect(rules.map(\.id) == ["r1", "r2"])
        #expect(rules[0].build == .range(min: 5, max: 9) && rules[0].os == OsCondition(min: 16, max: nil) && rules[0].image == .preset(.update))
        #expect(rules[1].build == .among([1, 2]) && rules[1].image == .none)
    }
}

@Suite("운영 공개 조회와 426 (API.md 3.7, R-20, 4.9)")
struct AppOpsAPITests {
    @Test("FR-APP-01 공개 조회는 토큰 없이 공통 헤더만 붙인다")
    func publicRequest() async throws {
        let host = StubURLProtocol.register(.response(status: 200, body: json(#"{"items":[]}"#)))
        _ = try await AppOpsAPI(client: client(host)).notices()
        let request = try #require(StubURLProtocol.requests(host: host).first)
        #expect(request.url?.path == "/api/v1/app-notices")
        #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
        #expect(request.value(forHTTPHeaderField: "X-Platform") == "IOS")
    }

    @Test("FR-APP-02 AC6 426이면 details로 강제 업데이트 신호를 보낸다")
    func forceUpdate() async {
        let host = StubURLProtocol.register(.response(status: 426, body: json(#"{"code":"APP_VERSION_UNSUPPORTED","message":"x","details":{"ruleId":"r1","title":"필요","body":null,"image":null,"imageAlt":null},"traceId":"t"}"#)))
        let box = ForceUpdateSignalBox()
        do throws(DataError) {
            _ = try await AppOpsAPI(client: client(host, forceUpdates: box)).rules()
            Issue.record("오류가 나야 해요")
        } catch {
            guard case .api(let api) = error else { Issue.record("api 오류가 아님"); return }
            #expect(api.knownCode == .appVersionUnsupported)
        }
        #expect(box.current == ForceUpdateSignal(ruleId: "r1", title: "필요", body: nil, image: .preset(.update), imageAlt: nil))
    }

    @Test("D-190 ② 426 신호는 늦게 구독해도 마지막 것을 받는다")
    func boxReplays() async {
        let box = ForceUpdateSignalBox()
        let signal = ForceUpdateSignal.fromDetails(ruleId: "r", title: "t", body: nil, image: nil, imageAlt: nil)
        box.received(signal)
        var iterator = box.updates().makeAsyncIterator()
        #expect(await iterator.next() == signal)
        box.clear()
        #expect(box.current == nil)
    }
}
