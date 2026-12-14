import Foundation

/// Store의 효과를 화면이 살아 있는 동안 받는다. `.task`로 구독하면 위에 다른 화면이 쌓일 때 구독이 끊기고(AsyncStream이 끝남) 돌아와도 다시 받을 수 없어서,
/// 화면과 같은 수명의 객체가 한 번만 구독한다
@MainActor
public final class EffectRelay<Effect: Sendable> {
    public var handler: ((Effect) -> Void)?
    private var task: Task<Void, Never>?

    public init(_ stream: AsyncStream<Effect>) {
        task = Task { [weak self] in
            for await effect in stream {
                self?.handler?(effect)
            }
        }
    }

    deinit {
        task?.cancel()
    }
}

@MainActor
public final class StoreHolder<Store, Effect: Sendable> {
    public let store: Store
    public let relay: EffectRelay<Effect>

    public init(_ store: Store, effects: AsyncStream<Effect>) {
        self.store = store
        relay = EffectRelay(effects)
    }
}
