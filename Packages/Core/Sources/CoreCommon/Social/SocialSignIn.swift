import Domain
import Foundation
import GoogleSignIn
@preconcurrency import KakaoSDKAuth
@preconcurrency import KakaoSDKCommon
@preconcurrency import KakaoSDKUser
import UIKit

/// 소셜 SDK 로그인 결과 실패 (SCREENS 공통 "소셜 로그인 취소")
public enum SocialSignInError: Error, Equatable, Sendable {
    /// 사용자가 닫음. 안내 없이 그대로 둔다
    case cancelled
    /// SDK 오류·설정값 없음. 공통 오류로 안내한다
    case failed
}

/// 소셜 SDK에서 서버에 보낼 토큰을 받는다 (단위 2 결정 5). 화면(View)이 부르고 Store는 결과만 받는다.
@MainActor
public protocol SocialSignIn: Sendable {
    /// Google은 ID 토큰, 카카오는 액세스 토큰 (API 4.1 `token`)
    func token(for provider: SocialProvider) async throws(SocialSignInError) -> String
}

/// 실제 SDK 연결
@MainActor
public final class LiveSocialSignIn: SocialSignIn {
    private let config: AppConfig

    public init(config: AppConfig) {
        self.config = config
    }

    /// 앱 시작 때 한 번. 설정값이 없는 SDK는 건너뛴다 (CI 빌드)
    public func configure() {
        if !config.kakaoNativeAppKey.isEmpty {
            KakaoSDK.initSDK(appKey: config.kakaoNativeAppKey)
        }
        if !config.googleClientID.isEmpty {
            GIDSignIn.sharedInstance.configuration = GIDConfiguration(
                clientID: config.googleClientID,
                serverClientID: config.googleServerClientID.isEmpty ? nil : config.googleServerClientID
            )
        }
    }

    /// 로그인 뒤 돌아온 URL을 해당 SDK에 넘긴다. 처리했으면 true
    @discardableResult
    public func handle(_ url: URL) -> Bool {
        if !config.kakaoNativeAppKey.isEmpty, AuthApi.isKakaoTalkLoginUrl(url) {
            return AuthController.handleOpenUrl(url: url)
        }
        return GIDSignIn.sharedInstance.handle(url)
    }

    public func token(for provider: SocialProvider) async throws(SocialSignInError) -> String {
        switch provider {
        case .google: try await googleIDToken()
        case .kakao: try await kakaoAccessToken()
        }
    }

    private func googleIDToken() async throws(SocialSignInError) -> String {
        guard !config.googleClientID.isEmpty, let presenter = Self.topViewController() else {
            throw .failed
        }
        let result: Result<String, SocialSignInError> = await withCheckedContinuation { continuation in
            GIDSignIn.sharedInstance.signIn(withPresenting: presenter) { result, error in
                if let error = error as NSError? {
                    let cancelled = error.domain == kGIDSignInErrorDomain && error.code == GIDSignInError.Code.canceled.rawValue
                    continuation.resume(returning: .failure(cancelled ? .cancelled : .failed))
                } else if let token = result?.user.idToken?.tokenString {
                    continuation.resume(returning: .success(token))
                } else {
                    continuation.resume(returning: .failure(.failed))
                }
            }
        }
        return try result.get()
    }

    /// 카카오톡이 있으면 톡으로, 없거나 톡 로그인이 안 되면 카카오계정으로 (단위 2 결정 5)
    private func kakaoAccessToken() async throws(SocialSignInError) -> String {
        guard !config.kakaoNativeAppKey.isEmpty else { throw .failed }
        let talk = await kakaoLogin(withTalk: true)
        switch talk {
        case .success(let token):
            return token
        case .failure(.cancelled):
            throw .cancelled
        case .failure(.failed):
            return try await kakaoLogin(withTalk: false).get()
        }
    }

    private func kakaoLogin(withTalk: Bool) async -> Result<String, SocialSignInError> {
        await withCheckedContinuation { continuation in
            let completion: (OAuthToken?, Error?) -> Void = { token, error in
                if let error {
                    if let sdkError = error as? SdkError, case .ClientFailed(reason: .Cancelled, _) = sdkError {
                        continuation.resume(returning: .failure(.cancelled))
                    } else {
                        continuation.resume(returning: .failure(.failed))
                    }
                } else if let token {
                    continuation.resume(returning: .success(token.accessToken))
                } else {
                    continuation.resume(returning: .failure(.failed))
                }
            }
            if withTalk {
                UserApi.shared.loginWithKakaoTalk(completion: completion)
            } else {
                UserApi.shared.loginWithKakaoAccount(loginHint: nil, completion: completion)
            }
        }
    }

    private static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive } ?? UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        var top = scene?.keyWindow?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}

/// 로그아웃·탈퇴·세션 끊김 때 두 SDK의 로그인 상태를 지운다. 실패는 무시한다 (단위 2 결정 5)
public struct LiveSocialSessionClearing: SocialSessionClearing {
    private let kakaoEnabled: Bool

    public init(config: AppConfig) {
        kakaoEnabled = !config.kakaoNativeAppKey.isEmpty
    }

    public func clearSocialSessions() async {
        await MainActor.run { GIDSignIn.sharedInstance.signOut() }
        guard kakaoEnabled else { return }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            Task { @MainActor in
                // 카카오 토큰이 없으면 오류로 끝난다. 그래도 계속한다
                UserApi.shared.logout { _ in continuation.resume() }
            }
        }
    }
}
