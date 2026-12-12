import Domain
import os
import Testing
@testable import DataRepository

private struct FakeNetworkMonitor: NetworkMonitor {
    let isOnlineNow: Bool

    func onlineUpdates() -> AsyncStream<Bool> {
        AsyncStream { continuation in
            continuation.yield(isOnlineNow)
            continuation.finish()
        }
    }
}

@Suite("온라인 쓰기 (NFR-OFF-02, D-28)")
struct OnlineWriteTests {
    @Test("NFR-OFF-02 오프라인이면 쓰기 요청을 보내지 않고 offline을 돌려준다")
    func offline() async {
        let calls = OSAllocatedUnfairLock(initialState: 0)
        await #expect(throws: DataError.offline) {
            try await runOnlineWrite(FakeNetworkMonitor(isOnlineNow: false)) { () async throws(DataError) -> Int in
                calls.withLock { $0 += 1 }
                return 1
            }
        }
        #expect(calls.withLock { $0 } == 0)
    }

    @Test("NFR-OFF-02 온라인이면 쓰기를 실행하고 결과를 돌려준다")
    func online() async throws {
        let value = try await runOnlineWrite(FakeNetworkMonitor(isOnlineNow: true)) { () async throws(DataError) -> Int in 7 }
        #expect(value == 7)
    }

    @Test("NFR-OFF-02 쓰기 중 오류는 그대로 돌려준다")
    func passesErrors() async {
        await #expect(throws: DataError.api(ApiError(code: "NOT_AUTHOR"))) {
            try await runOnlineWrite(FakeNetworkMonitor(isOnlineNow: true)) { () async throws(DataError) -> Int in
                throw DataError.api(ApiError(code: "NOT_AUTHOR"))
            }
        }
    }
}
