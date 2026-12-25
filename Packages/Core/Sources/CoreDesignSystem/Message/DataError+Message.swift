import Domain
import Foundation

public extension DataError {
    /// 스낵바 문구 (SCREENS 공통 "오프라인 안내"·"공통 오류"). 서버 `message`는 쓰지 않는다 (API.md 1.1).
    /// 코드별 문구(다른 기기 로그인, 초대코드 오류 등)는 그 화면이 `knownCode`로 먼저 고르고, 남은 것만 이 문구를 쓴다.
    var message: String {
        switch self {
        case .offline:
            String(localized: "error.offline", bundle: .module)
        case .api:
            String(localized: "error.common", bundle: .module)
        }
    }

    /// 화면이 띄울 스낵바 문구. 세션이 끊긴 오류(`SESSION_REPLACED`·`SESSION_INVALID`)는 세션 종료 흐름이
    /// 시작 화면으로 보내므로 nil이다 (단위 2 "API" 표, SCREENS SCR-SET-01 "로그아웃·탈퇴 실패")
    var snackbarMessage: String? {
        // 세션 끊김은 시작 화면으로, 426은 강제 업데이트 팝업으로 알린다 (공통 오류 스낵바 없음, SCR-APP-02)
        if case .api(let error) = self, error.knownCode == .sessionReplaced || error.knownCode == .sessionInvalid || error.knownCode == .appVersionUnsupported {
            return nil
        }
        return message
    }
}
