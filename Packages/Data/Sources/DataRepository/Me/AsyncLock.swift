/// 한 번에 하나씩 도는 비동기 자물쇠. 내 정보 저장(해제 감지 → 저장 → 확인한 공간 ID)이 섞이지 않게 한다 (Android `MeWriteLock`).
/// 재진입하지 않으므로 자물쇠 안에서는 자물쇠를 다시 잡는 함수를 부르지 않는다
actor AsyncLock {
    private var locked = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    private func lock() async {
        guard locked else {
            locked = true
            return
        }
        await withCheckedContinuation { waiters.append($0) }
    }

    private func unlock() {
        if waiters.isEmpty {
            locked = false
        } else {
            waiters.removeFirst().resume()
        }
    }

    nonisolated func run<T: Sendable>(_ body: @Sendable () async -> T) async -> T {
        await lock()
        let result = await body()
        await unlock()
        return result
    }
}
