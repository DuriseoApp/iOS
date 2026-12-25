# 모듈 계획

패키지 4개 안의 타깃이 Android의 모듈과 1:1이다 (PRD D-192). 타깃은 키트에서 모두 빈 채로 만들어 두었고, 내용은 작업 단위에서 채운다. 지금 있는 타깃은 각 `Packages/<패키지>/Package.swift`가 기준이다. 타깃을 만들거나 계획이 바뀌면 같은 PR에서 이 문서를 고친다. 단위 번호는 `docs/PLAN.md`.

## 1. 패키지와 타깃

SPM은 한 그래프 안에서 타깃 이름이 겹치면 안 돼서 `<레이어><이름>`으로 짓는다 (`Calendar` 같은 이름은 Foundation 타입과도 겹친다).

| 패키지 | 타깃 | Android 모듈 | 의존 | 채우는 단위 |
| --- | --- | --- | --- | --- |
| `Domain` | `Domain` | `domain` | Foundation만 | 1~ |
| `Core` | `CoreCommon` | `core:common` | Domain | 1~ |
| `Core` | `CoreDesignSystem` | `core:designsystem` | Domain | 1~ |
| `Core` | `CoreAds` | `core:ads` | CoreCommon, CoreDesignSystem, Google Mobile Ads | 10 |
| `Data` | `DataRemote` | `data:remote` | Domain, CoreCommon | 1~ |
| `Data` | `DataLocal` | `data:local` | Domain, CoreCommon | 1~ |
| `Data` | `DataRepository` | `data:repository` | Domain, CoreCommon, DataRemote, DataLocal | 1~ |
| `Feature` | `FeatureMain` | `feature:main` | Domain, CoreCommon, CoreDesignSystem, 모든 Feature 타깃 | 1~ |
| `Feature` | `FeatureAuth` | `feature:auth` | Domain, CoreCommon, CoreDesignSystem | 2 |
| `Feature` | `FeatureCouple` | `feature:couple` | 〃 | 3 |
| `Feature` | `FeatureCalendar` | `feature:calendar` | 〃 | 4 |
| `Feature` | `FeatureAnniversary` | `feature:anniversary` | 〃 + CoreAds | 5 |
| `Feature` | `FeatureMemo` | `feature:memo` | 〃 + CoreAds | 6 |
| `Feature` | `FeatureNotification` | `feature:notification` | 〃 | 7 |
| `Feature` | `FeatureSettings` | `feature:settings` | 〃 + CoreAds | 2·3·8 |
| `Feature` | `FeatureAppOps` | `feature:appops` | 〃 | 9 |
| 앱 타깃 `Duriseo` | (`App/`) | `app` | Domain, CoreCommon, CoreDesignSystem, DataRepository, FeatureMain | 1~ |

- Android의 `core:push`에 해당하는 타깃은 없다. iOS는 푸시가 없다 (D-191, Q-28).
- PRD D-192의 Feature 목록에는 `Notification`이 빠져 있지만, 알림 목록(FR-NOTI-05, SCR-NOTI-01)은 iOS에도 있어서 `FeatureNotification`을 둔다 (Docs 후속, `docs/PLAN.md`).
- 각 타깃에는 `<타깃>Tests` 테스트 타깃이 있다 (Swift Testing).

## 2. 화면 → 타깃

화면 내용은 `../Docs/docs/SCREENS.md`. 이 표는 어느 타깃에 두는지만 정한다.

| 화면 | 타깃 |
| --- | --- |
| SCR-START-01 | `FeatureAuth` |
| SCR-CAL-01, SCR-CAL-02, SCR-CAL-03 | `FeatureCalendar` |
| SCR-ANNIV-01, SCR-ANNIV-02 | `FeatureAnniversary` |
| SCR-MEMO-01, SCR-MEMO-02, SCR-MEMO-03, SCR-MEMO-04 | `FeatureMemo` |
| SCR-COUPLE-01, SCR-COUPLE-02, SCR-COUPLE-03, SCR-COUPLE-04 | `FeatureCouple` |
| SCR-NOTI-01 | `FeatureNotification` |
| SCR-APP-01, SCR-APP-02 | `FeatureAppOps` |
| SCR-SET-01, SCR-SET-03, SCR-SET-04, SCR-SET-05 | `FeatureSettings` (SCR-SET-02는 iOS에 없음, D-191) |

PRD에 화면이 추가되면 이 표에 먼저 넣고 타깃을 정한다.

## 3. 라이브러리 추가 계획

추가할 때 최신 안정 버전을 확인하고 그 타깃의 `Package.swift`에 넣는다(버전은 `from:`으로, `Package.resolved`는 커밋). 아래에 없는 라이브러리는 PR 본문에 이유를 적는다. 라이브러리를 줄이는 게 원칙이다 (D-192).

| 라이브러리 | 쓰는 타깃 | 단위 | 비고 |
| --- | --- | --- | --- |
| (없음, 표준 라이브러리) | 전체 | 1 (있음) | 네트워크 URLSession, JSON `Codable`, 온라인 확인 `NWPathMonitor`, 토큰 Keychain(`Security`, 단위 2), 로그 `OSLog` |
| 글꼴 IBM Plex Sans KR·Mono (라이브러리 아님, 파일) | `CoreDesignSystem` | 1 (있음) | SIL OFL 1.1, `Resources/Fonts`(라이선스 파일 함께), 약 10MB |
| GRDB.swift 7.12.x (`upToNextMinor`) | `DataLocal` | 1 (있음) | 기기 저장소 (단위 1 결정). `ValueObservation` → `AsyncStream` |
| GoogleSignIn-iOS 10.1.x (`upToNextMinor`) | `CoreCommon` | 2 (있음) | Google 로그인 (`serverClientID`로 서버가 검증하는 ID 토큰) |
| Kakao SDK 2.30.x (`kakao-ios-sdk`, KakaoSDKCommon·Auth·User, `upToNextMinor`) | `CoreCommon` | 2 (있음) | 카카오 로그인 (카카오톡 → 안 되면 카카오계정) |
| Firebase (FirebaseCore, FirebaseRemoteConfig, 13.3.x) | `DataRemote` | 9-2 (추가함) | 공지·업데이트 규칙 (D-176, D-177). Firebase iOS 앱 등록과 `GoogleService-Info.plist`(커밋 안 함)는 사람이 (`docs/SETUP.md`). 파일이 없으면 쓰지 않는다 |
| Google Mobile Ads 13.13.x (`swift-package-manager-google-mobile-ads`, `upToNextMinor`, UMP 함께 들어옴) | `CoreAds` | 10 (추가함) | AdMob 네이티브 2곳·적응형 배너 1곳. ATT 요청·UMP 동의 팝업 없음 (D-187, D-193). 광고를 끈 빌드는 초기화하지 않는다 |
