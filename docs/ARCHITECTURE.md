# 구조

화면·기능 내용은 Docs(PRD·SCREENS·API)를 본다. 이 문서는 iOS에서 어떻게 나누고 흘려보내는지만 적는다. Android(`../Android/docs/ARCHITECTURE.md`)와 같은 구조를 Swift로 옮긴 것이고(PRD D-192), 다른 점은 표로 적는다. 지금 있는 타깃은 각 패키지의 `Package.swift`가 기준이고, 계획은 `docs/MODULES.md`에 있다.

## 1. 레이어와 의존 방향

```
App ──> FeatureMain ──> Feature<기능> ──> Domain <── DataRepository ──> DataRemote
                              │                                  └──> DataLocal
                              ├──> CoreDesignSystem ──> Domain
                              ├──> CoreCommon ──> Domain
                              └──> CoreAds ──> CoreCommon, CoreDesignSystem   (메모·기념일·설정만)
```

| 레이어 (패키지 › 타깃) | 하는 일 | 알면 안 되는 것 |
| --- | --- | --- |
| `App` (앱 타깃) | `@main` 앱, `AppContainer`(의존성 조립), 빌드별 설정값(`Info.plist` → `AppConfig`) 주입. Data 구현을 만들어 Domain 프로토콜로 Feature에 넘긴다 | 화면 로직 |
| `Feature › FeatureMain` | 맨 바깥 화면, 시작 화면 분기, 하단 탭(캘린더·메모, D-30), 모든 feature 화면을 잇는 내비게이션 | 기능 화면 내부 |
| `Feature › Feature<기능>` | SwiftUI 화면, Store(MVI), 기능 안 내비게이션 | `Data*` 타깃, URLSession, 저장소 |
| `Domain › Domain` | 모델, 리포지토리 프로토콜, 여러 리포지토리를 묶는 유스케이스, **결과·오류 타입**(`DataError`, `ErrorCode`), `NetworkMonitor` 프로토콜, `LocalDate`. **Foundation만** 쓴다 | SwiftUI, UIKit, `Data*` |
| `Data › DataRepository` | Domain 프로토콜 구현. 서버 호출과 기기 저장을 묶음 | 화면 |
| `Data › DataRemote` | URLSession 클라이언트, DTO(`Codable`), 응답·오류 변환 (API.md 1.1), 공통 요청 헤더, 토큰 갱신 | 기기 저장소 |
| `Data › DataLocal` | 오프라인 보기용 기기 저장소, 설정값 저장(`UserDefaults`), Keychain 토큰 저장 | URLSession |
| `Core › CoreDesignSystem` | 토큰(색·글꼴·간격·모서리), 공용 컴포넌트, `PersonColors`, 오류 → 문구 | 기능 로직 |
| `Core › CoreCommon` | 로거, 앱 설정(`AppConfig`), 시계(`AppClock`), 소셜 로그인 SDK 래퍼(Google·카카오) 같은 공용 도구 | 기능 로직, `Data*` |
| `Core › CoreAds` | Google Mobile Ads를 쓰는 유일한 곳 (단위 10) | 기능 로직 |

- 의존성 주입은 라이브러리 없이 **생성자 주입**이다(D-192). `App`의 `AppContainer`가 앱 시작 때 구현을 한 번 만들고, 각 feature는 필요한 Domain 프로토콜만 담은 `<기능>Dependencies` 값을 받는다. Android의 Hilt 모듈 자리다.
- feature끼리 서로 의존하지 않는다. 다른 기능 화면으로 갈 때는 `FeatureMain`의 내비게이션이 연결한다.
- 유스케이스는 리포지토리 하나를 그대로 부르는 것이면 만들지 않는다. Store가 리포지토리 프로토콜을 직접 쓴다.
- 소셜 로그인 SDK는 화면(창)이 필요해서 Store가 부르지 않는다. Store는 Effect로 요청만 내보내고, 화면이 `CoreCommon`의 래퍼를 불러 결과를 Intent로 돌려준다 (Android와 같음).

## 2. 데이터 흐름

**읽기: 화면은 기기 저장소만 본다** (NFR-OFF-01, D-28)

```
View ← Store ← Repository.observeX(): AsyncStream  ← 기기 저장소
                 Repository.refreshX() ─── API ──> 기기 저장소에 저장 (한 번에)
```

- 기기 저장소는 **GRDB**다(단위 1 결정). `DataLocal`의 `DuriseoDatabase`(앱 지원 폴더 `duriseo.sqlite`, 테스트는 메모리 DB)가 `DatabaseMigrator`로 스키마를 관리하고, 리포지토리는 GRDB `ValueObservation`을 Domain에 `AsyncStream`으로 내보낸다. 화면은 저장소 종류를 모른다. Android의 Room `Flow` 자리다.
- 다시 불러오는 때: 화면에 들어갈 때, 월을 넘길 때(캘린더), 당겨서 새로고침(NFR-SYNC-02), **앱으로 돌아올 때**(iOS는 동기화 데이터 메시지가 없어서, Q-27 기본값: 보이는 화면의 데이터와 안 읽은 알림 개수).
- 범위로 불러오는 목록(일정 `GET /events`)은 응답을 받으면 그 범위에 걸친 행을 지우고 새로 넣는다(한 번에). 서버에서 지워진 행이 남지 않는다.
- 공간이 바뀌면(연결, 가져오기 결정, 다른 커플 공간으로 `GET /me`) 일정·기념일 캐시를 비운다. 해제·로그아웃·탈퇴는 기기 데이터를 모두 비운다. 다른 공간의 일정이 잠깐이라도 보이면 안 되기 때문이다.
- 오프라인이면 refresh는 조용히 실패하고 화면은 마지막으로 저장한 데이터를 보여 준다.

**쓰기: 온라인에서만** (NFR-OFF-02, D-28)

```
Store → Repository.create/update/delete → (오프라인이면 즉시 offline 오류) → API → 성공 응답을 기기 저장소에 반영 → 흐름으로 화면 갱신
```

- 낙관적 갱신을 하지 않는다. 서버가 성공해야 기기 저장소를 바꾼다.
- 리포지토리는 쓰기를 `runOnlineWrite { … }`(`DataRepository`)로 감싸 오프라인이면 API를 부르지 않고 `.offline`을 돌려준다.
- 동시 수정은 마지막 저장이 이긴다 (NFR-SYNC-03). 앱에서 따로 막지 않는다.

**푸시 없음** (D-191): iOS는 FCM 토큰 등록(`PUT /me/devices`), 동기화 데이터 메시지, 알림 권한, 푸시를 눌렀을 때 처리가 없다. 알림 목록(SCR-NOTI-01)은 서버에서 불러온다. Apple 로그인·푸시는 출시 전에 다시 정한다(Q-28).

## 3. 오류

- 결과·오류 타입은 `Domain`에 있다. 호출은 **타입 있는 throws `throws(DataError)`**로 오류를 던진다(단위 1 결정). 읽기 흐름은 `AsyncStream`이다.
- `DataError`는 `.api(ApiError)` / `.offline`이다. 서버 오류는 API.md 1.1의 오류 객체 `{code, message, details, traceId}`이고 `DataRemote`가 `ApiError(code, details, traceId)`로 바꾼다. `code`는 서버 문자열 그대로 두고 `ErrorCode`(API.md 5장)로 해석하며, 모르는 값은 `nil`이다.
- JSON이 아닌 오류 본문과 모양이 맞지 않는 성공 본문은 `code = "INTERNAL_ERROR"`로 본다. 서버 주소가 비어 있는 빌드(CI)에서 요청하면 같은 `INTERNAL_ERROR`로 실패한다.
- 네트워크 오류(연결 없음, 시간 초과, 그 밖의 `URLError`)는 `.offline`으로 따로 구분한다.
- 화면 문구는 `code`로 정한다. `message`는 로그용이라 화면에 쓰지 않는다. `.offline`은 "인터넷 연결이 필요해요", 그 밖은 공통 오류 문구이고 스낵바로 보여 준다. `traceId`는 Debug 로그에만 남긴다.
- 화면에 보이는 문구는 SCREENS.md에 있는 것만 쓴다. 없으면 멈추고 보고한다.

## 4. 인증

- 서버가 발급한 access(JWT)·refresh 토큰을 쓴다. 기기에는 **Keychain**에 저장한다 (NFR-SEC-01, D-192). Android의 Tink 암호화 저장 자리다.
- access가 만료되면 토큰 갱신을 **한 번만** 부르고(동시 요청은 기다림, `actor`로 직렬화) 원래 요청을 다시 보낸다. Android의 OkHttp `Authenticator` 자리다.
- refresh가 세션 끊김 오류로 실패하면 기기 데이터를 지우고 시작 화면으로 보낸다. 오류 코드별 안내(다른 기기 로그인 등)는 API.md·SCREENS.md를 따른다.
- **Release 빌드는 토큰을 로그에 남기지 않는다.** Debug 빌드는 요청·응답 전체(토큰 포함)를 로그에 남겨도 된다.
- 사용자 시간대(`users.time_zone`)는 앱 실행 때 서버에 갱신한다 (ERD 1장).
- 로그인은 Google·카카오·게스트다(D-191). Google은 서버가 검증하는 같은 서버 클라이언트 ID로 ID 토큰을 받는다(Google Sign-In의 `serverClientID`).
- 단위 2 구현: `APIRequest.requiresAuth`인 요청에 access 토큰을 붙이고, 401 본문 `code`가 `TOKEN_EXPIRED`면 `actor TokenRefresher`가 토큰 없는 클라이언트로 `POST /auth/refresh`를 한 번만 불러 저장한 뒤 원래 요청을 한 번 다시 보낸다. `SESSION_REPLACED`·`SESSION_INVALID`(요청이든 갱신이든)는 `SessionManager.endSession`이 토큰 → GRDB 전체 → 소셜 SDK 순으로 지우고 이벤트를 한 번만 보낸다. `FeatureMain`의 `RootStore`가 그 이벤트로 시작 화면을 띄운다.
- Keychain 항목은 `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`이고, `UserDefaults`에 설치 표시가 없으면(재설치) 남은 Keychain 토큰을 지운다. 최근 로그인 수단은 `UserDefaults`에 두고 탈퇴에서만 지운다(Q-25).

## 5. 권한과 화면

- 권한의 최종 판단은 서버다 (NFR-SEC-02). 앱은 PRD 7장 권한 매트릭스대로 수정·삭제 메뉴를 보이거나 숨길 뿐이다.
- 서버가 404를 주면 "없어진 항목"으로 처리하고 기기 저장소에서도 지운다.

## 6. 빌드 3종과 설정값

| 빌드 구성 | 서버 | 광고 | 번들 ID |
| --- | --- | --- | --- |
| `Debug` | 개발 서버 | Google 공개 테스트 광고 (코드에 둔 테스트 ID) | `com.duriseo.ios` |
| `NoAdsDebug` | 개발 서버 | 없음: SDK 초기화·광고 요청·광고 자리 모두 없음 (FR-AD-04) | `com.duriseo.ios` |
| `Release` | 운영 서버 | 실제 광고 (Secrets의 AdMob ID). 값이 하나라도 비면 광고를 끔 | `com.duriseo.ios` |

- 구성은 `project.yml`의 `configs`, 값은 `Config/<구성>.xcconfig`다. 스킴은 `Duriseo`(실행 Debug)와 `Duriseo-NoAds`(실행 NoAdsDebug) 두 개다.
- 비공개 값은 `Config/Secrets.xcconfig`(커밋 안 됨)에 넣고 `Config/Base.xcconfig`가 읽는다. 앱에 넘길 값은 `project.yml`의 `info.properties`에 `$(키)`로 넣어 `Info.plist`에 들어가고, `CoreCommon`의 `AppConfig`가 `Bundle.main`에서 읽는다(단위 1). 값이 없으면 빌드는 되지만 그 기능은 동작하지 않는다 (CI 빌드용). 키 이름은 `docs/SETUP.md`.
- 패키지 타깃은 xcconfig를 읽지 못한다. 빌드 구성에 따라 달라지는 값은 모두 `AppConfig`로 받아 생성자로 넘긴다 (`#if DEBUG`는 앱 타깃에서만 믿는다).

## 7. 시간

- 일시는 `Date`, 날짜만 있는 값(종일 일정, 기념일, 처음 만난 날)은 `Domain`의 `LocalDate`(연·월·일, 시간대 없음)로 다룬다 (NFR-TIME-01). Swift에는 Android의 `LocalDate`가 없어서 직접 둔다(단위 1).
- 날짜 선택은 1950-01-01 ~ 2050-12-31만 허용한다. 처음 만난 날은 오늘까지 (FR-CAL-01 AC6, D-74).
- 현재 시각은 주입받은 `AppClock`으로 얻는다 (테스트에서 고정하려고). Swift 표준의 `Clock`(경과 시간용)과 이름이 겹치지 않게 한다.

## 8. Android와 다른 점 요약

| 주제 | Android | iOS |
| --- | --- | --- |
| UI | Jetpack Compose | SwiftUI |
| 화면 상태 | ViewModel + `StateFlow` + Channel | `@Observable @MainActor` Store + `Effect`(`AsyncStream`) |
| 결과 | `DataResult<T>` | `throws(DataError)` |
| 글꼴 | Google Downloadable Fonts | 앱에 넣음(`CoreDesignSystem/Resources/Fonts`, `DuriseoFonts.register()`) |
| DI | Hilt | 생성자 주입 + `AppContainer` |
| 모듈 | Gradle 모듈 | SPM 로컬 패키지 4개 안의 타깃 |
| 기기 저장소 | Room | GRDB |
| 토큰 저장 | Tink 암호화 | Keychain |
| 네트워크 | Retrofit + OkHttp | URLSession + `async/await` + `Codable` |
| 푸시·동기화 | FCM | 없음 (D-191), 앱으로 돌아올 때 다시 불러옴 (Q-27) |
| 업데이트 | Play 인앱 업데이트 | 없음. 앱 정보 카드는 버전만, [업데이트]는 App Store (Q-26) |
| 빌드 | `debug`·`noAdsDebug`·`release` | `Debug`·`NoAdsDebug`·`Release` |
| 설정값 | `local.properties` → `BuildConfig` | `Secrets.xcconfig` → `Info.plist` → `AppConfig` |
