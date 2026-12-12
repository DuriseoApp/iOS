# 둘이서 iOS

혼자서도, 커플이 함께도 쓰는 일정·메모 앱 "둘이서"의 iOS 앱이에요. 기획 문서는 [DuriseoApp/Docs](https://github.com/DuriseoApp/Docs), Android 앱은 [DuriseoApp/Android](https://github.com/DuriseoApp/Android)에 있어요.

- Swift 6, SwiftUI, 최소 iOS 17
- Swift Package Manager 로컬 패키지 4개(`Domain`, `Core`, `Data`, `Feature`), 프로젝트는 XcodeGen
- 빌드 3종: `Debug`(개발 서버 + 테스트 광고), `NoAdsDebug`(광고 없음), `Release`(운영 서버 + 실제 광고)

## 시작하기 (맥)

```bash
brew install xcodegen
cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig   # 값 채우기 (docs/SETUP.md)
xcodegen generate
open Duriseo.xcodeproj
```

자세한 설정은 [docs/SETUP.md](docs/SETUP.md), 구조는 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), 진행 상황은 [docs/PLAN.md](docs/PLAN.md)에 있어요.
