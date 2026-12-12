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
}
