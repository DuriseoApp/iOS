# 단위 2: 인증

> 브랜치: `feat/2-auth` · PR: #4 · 상태: PR 완료 (머지 대기)
> 기준: PRD v0.24 (Docs `780fa99`) 6.1(FR-AUTH-01~06·08·10), 6.7(FR-SET-01), D-51·D-86·D-88·D-154·D-188·D-191, Q-25·Q-28 / SCREENS.md SCR-START-01(57행~), SCR-SET-01(421행~), 공통 표 / API.md 1장(인증·401 처리), 3.1(`AuthTokens`·`Me`), 4.1~4.3·4.6·4.7, 5장
> Android 단위 2(`../Android/docs/progress/archive/unit-2.md`)와 같은 범위다. 그때의 확인 필요 16건은 Docs v0.8 이후에 모두 반영됐거나 리드 결정으로 정해졌다. iOS는 그 결정을 그대로 따르고, iOS에만 있는 것을 아래 "결정"에 적는다.
> 서버: Server 단위 1(계정)은 개발 서버에 배포돼 있다. 단위 테스트는 가짜 `URLProtocol`.

단위 2는 로그인 상태를 만들고 지키는 단위다. 시작 화면, 게스트 시작, Google·카카오 로그인, 게스트 연동과 기존 계정 로그인, Keychain 토큰·자동 갱신·세션 끊김, 로그아웃, 탈퇴, 내 정보 캐시(첫 GRDB 테이블), 시간대 갱신, 최근 로그인 수단, 전체 메뉴의 계정 부분.

**이 단위에서 하지 않는 것**

| ID | 이유 | 단위 |
| --- | --- | --- |
| FR-AUTH-02 AC1 "SCR-COUPLE-01 표시", `importPending` → SCR-COUPLE-04 | 커플 화면은 단위 3. 분기 결과는 만들고 단위 3 전까지 캘린더로 (Android 결정 2) | 3 |
| FR-AUTH-03 AC4, FR-AUTH-04 AC2, FR-AUTH-05 AC3 | SCR-COUPLE-01 안의 진입 | 3 |
| FR-AUTH-07 | 프로필 수정 SCR-SET-04 | 8 |
| `PUT /me/devices` | iOS는 푸시가 없어 부르지 않음 (D-191) | — |
| SCR-SET-01의 프로필 카드·우리 색상·연결 정보·정보·앱 정보 카드·광고 | 각 단위 (Android 결정 4: 계정 부분만) | 3·8·9·10 |
| FR-AUTH-09 | 앱 밖 웹 페이지 | 출시 |

## 결정 (iOS에만 있는 것, 범위 확인 때 승인)

1. **재설치하면 Keychain을 비운다.** iOS Keychain은 앱을 지워도 남아서, 그대로 두면 재설치 뒤 이전 게스트로 자동 로그인된다(FR-AUTH-01 AC3, D-02와 어긋남). `UserDefaults`(앱을 지우면 같이 지워짐)에 "설치 표시"가 없으면 첫 실행으로 보고 Keychain 토큰을 지운다.
2. **Keychain 항목은 이 기기에서만**: `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`. 백업·기기 이전으로 옮겨지지 않는다(D-02, Android 결정 3 백업 끄기와 같은 뜻).
3. **로그인 상태의 기준**은 Keychain에 토큰이 있는지다. `Me` 캐시는 표시용 (Android 결정 2).
4. **자동 갱신**: `actor TokenRefresher`가 갱신을 한 번만 한다(동시 요청은 같은 갱신을 기다림). 401 본문 `code`가 `TOKEN_EXPIRED`일 때만 갱신, `SESSION_REPLACED`·`SESSION_INVALID`는 갱신 없이 세션 종료 (API 1장). 원래 요청은 새 토큰으로 한 번만 다시 보낸다.
5. **소셜 SDK**: Google은 GoogleSignIn-iOS(`GIDConfiguration(clientID: iOS 클라이언트 ID, serverClientID: 서버 클라이언트 ID)`, ID 토큰), 카카오는 Kakao SDK(카카오톡 있으면 톡, 없으면 계정 로그인, 액세스 토큰). SDK 호출은 화면(View)이 `CoreCommon`의 래퍼를 부르고 Store는 결과만 받는다 (ARCHITECTURE 1장). 로그아웃·탈퇴·세션 끊김 때 두 SDK 로그아웃, 실패는 무시 (Android 확인 필요 11 결정).
6. **새 설정값** `DURISEO_GOOGLE_REVERSED_CLIENT_ID`: Google 로그인 콜백 URL 스킴(`com.googleusercontent.apps.…`). xcconfig에서 클라이언트 ID를 뒤집을 수 없어 따로 둔다. 카카오 URL 스킴 `kakao$(DURISEO_KAKAO_NATIVE_APP_KEY)`와 `LSApplicationQueriesSchemes`(`kakaokompassauth`, `kakaolink`)는 `project.yml`에 넣는다.
7. **최근 로그인 수단**(FR-AUTH-10, Q-25)은 `UserDefaults`(기기 단위). 로그아웃·세션 끊김으로 지우지 않고 탈퇴로 지운다. 앱을 지우면 함께 없어진다.
8. **전체 메뉴 진입**: 캘린더 앱바는 단위 4라, 캘린더 탭 자리표시 위에 임시 [전체 메뉴] 버튼(단위 4에서 앱바 버튼으로 바꿈, Android 결정 3과 같음).
9. 로그인 3종·연동·로그아웃·탈퇴는 쓰기라 `runOnlineWrite`. `GET /me`·시간대 `PATCH /me`는 조용히 실패 (Android 결정 4).

## 범위

### A. 기능·수용 기준

(S) = Store + 가짜 리포지토리, (R) = 리포지토리 + 가짜 `URLProtocol` + 메모리 DB, (C) = `APIClient` + 가짜 `URLProtocol`

| ID | 내용 | 테스트 |
| --- | --- | --- |
| FR-AUTH-01 AC1 | [게스트로 시작하기] → `POST /auth/guest` → Keychain 저장 → `GET /me` → 캘린더 | (S) `FR-AUTH-01 AC1 게스트로 시작하면 캘린더로 간다` · (R) `FR-AUTH-01 AC1 게스트 시작 응답의 토큰을 저장하고 내 정보를 저장소에 넣는다` |
| FR-AUTH-01 AC2 | 토큰이 있으면 시작 화면 없이 캘린더, 내 정보는 뒤에서 다시 읽음 | (S, FeatureMain) `FR-AUTH-01 AC2 저장된 토큰이 있으면 시작 화면 없이 캘린더로 간다` |
| FR-AUTH-01 AC3 | 토큰 없음·재설치(결정 1) → SCR-START-01 | `FR-AUTH-01 AC3 저장된 토큰이 없으면 시작 화면을 보여 준다` · `FR-AUTH-01 AC3 처음 실행이면 남아 있던 Keychain 토큰을 지운다` |
| FR-AUTH-02 AC1·AC2 | `isNewUser`로 갈 곳 고르기(단위 3 전까지 캘린더), 기존 회원은 `GET /me` 뒤 캘린더 | `FR-AUTH-02 AC1 isNewUser가 true면 커플 연결로 갈 곳을 고른다`, `FR-AUTH-02 AC2 기존 회원은 로그인 뒤 내 정보를 다시 읽는다` |
| FR-AUTH-02 AC3 | 401 `SESSION_REPLACED` → 로컬 삭제 → 시작 화면 + 스낵바 "다른 기기에서 로그인해서 로그아웃됐어요"(위에서 40) | (C) `FR-AUTH-02 AC3 요청이 401 SESSION_REPLACED면 세션을 끝낸다` · (S) `…시작 화면에 다른 기기 로그인 안내를 보여 준다` |
| FR-AUTH-02 Google·카카오·취소 | `POST /auth/social {provider, token}`, 취소면 요청 없이 그대로(안내 없음) | (C) `FR-AUTH-02 소셜 로그인은 provider와 token을 보낸다` · (S) `FR-AUTH-02 소셜 로그인을 취소하면 요청하지 않는다` |
| FR-AUTH-03 AC1~AC3 | 계정 · 게스트 → `POST /auth/link` 204 → `GET /me`. 409 `SOCIAL_ALREADY_USED` → 다이얼로그 ① → ② → `POST /auth/switch` → 게스트 데이터 삭제·새 토큰 → 그 계정 상태 | (S) `FR-AUTH-03 AC1 연동이 끝나면 내 정보를 다시 읽는다`, `…AC2 SOCIAL_ALREADY_USED면 이미 가입된 계정 다이얼로그를 보여 준다`, `…AC3 삭제하고 로그인하면 같은 토큰으로 switch한다`, `…AC3 취소하면 게스트로 남는다` |
| FR-AUTH-04 AC1 | 게스트 전체 메뉴 맨 위 배너 + [로그인해서 기록 지키기] | (S) `FR-AUTH-04 AC1 게스트는 전체 메뉴 맨 위에 안내 배너가 보인다` |
| FR-AUTH-05 AC1·AC2·AC4 | 회원 로그아웃 확인 → `POST /auth/logout` 204 → 로컬 삭제 → 시작 화면. 게스트는 로그아웃 없음. 오프라인·서버 오류면 로그인 유지 | (S) `FR-AUTH-05 AC1 …`, `…AC2 게스트에게는 로그아웃이 보이지 않는다`, `…AC4 서버 오류면 로그인 상태를 유지한다` |
| FR-AUTH-06 AC1·AC2·AC5 | 탈퇴 확인(개인/커플 문구) → `DELETE /me` 204 → 로컬 삭제·최근 수단 지움 → 시작 화면 | (S) `FR-AUTH-06 AC1 …`, `…AC2 커플 공간이면 상대 이름이 들어간 탈퇴 문구를 쓴다`, `…AC5 …` |
| FR-AUTH-08 AC1·AC2 | 동의 문구 + 이용약관·개인정보처리방침 링크(D-154 주소, Safari) | `FR-AUTH-08 AC2 링크 주소는 D-154의 Notion 주소다` |
| FR-AUTH-10 AC1~AC4 | 최근 사용 배지, 다른 수단 확인 다이얼로그 | (S) `FR-AUTH-10 AC2 기억한 수단에 최근 사용 배지가 보인다`, `…AC3 다른 수단을 누르면 확인 다이얼로그를 띄운다`, `…AC4 같은 수단은 바로 로그인한다`, (R) `Q-25 탈퇴하면 최근 수단을 지우고 로그아웃은 지우지 않는다` |
| FR-SET-01 AC1·AC2·AC3 (계정 부분) | 계정 행 값(로그인 수단/"게스트 · 로그인하기"), 로그아웃은 회원만, 탈퇴는 계정 화면 안, **iOS는 알림 설정 행 없음** | (S) `FR-SET-01 AC1 계정 행은 회원이면 로그인 수단을 게스트면 로그인하기를 보여 준다`, `FR-SET-01 AC3 iOS 전체 메뉴에는 알림 설정 행이 없다` |
| NFR-SEC-01 | 토큰은 Keychain(결정 2), 로그에 토큰 없음(Release), `AuthTokens` 설명 문자열 가림 | `NFR-SEC-01 AuthTokens 설명에 토큰 값이 없다`, `…토큰은 Keychain에만 저장한다` |
| NFR-OFF-02 | 결정 9 | `NFR-OFF-02 오프라인이면 게스트 시작 요청을 보내지 않고 안내한다` 등 |
| NFR-TIME-01 | 앱 실행·로그인 직후 기기 시간대(`TimeZone.current.identifier`)가 `Me.timeZone`과 다르면 `PATCH /me {timeZone}` | (R) `NFR-TIME-01 기기 시간대가 다르면 PATCH me로 맞춘다`, `…같으면 보내지 않는다` |

### B. 화면과 상태

| 화면 | 상태 | 이미지 | Preview |
| --- | --- | --- | --- |
| SCR-START-01 (`FeatureAuth`) | 기본 / 최근 사용 배지 / 다른 수단 다이얼로그 / 다른 기기 로그인 스낵바 / 요청 중(버튼 비활성) | `SCR-START-01.png`, `--last-used`, `--other-method-dialog`, `--session-replaced` | `시작`, `시작 최근 사용`, `시작 다른 수단 확인`, `시작 다른 기기 로그인`, `시작 요청 중` |
| SCR-SET-01 전체 메뉴 계정 부분 (`FeatureSettings`) | 게스트 배너 / 회원(로그아웃) / 로그아웃 다이얼로그 | `SCR-SET-01--guest.png`, `SCR-SET-01.png`, `--logout-dialog` | `전체 메뉴 게스트`, `전체 메뉴 회원`, `전체 메뉴 로그아웃 확인` |
| SCR-SET-01 계정 화면 | 게스트 / 이미 가입된 계정 ① / 그 계정으로 로그인 ② / 회원(Google·카카오) / 탈퇴 확인(커플·개인) | `--account-guest`, `--account-guest-existing`, `--account-guest-existing-confirm`, `--account-member`, `--withdraw-dialog` | `계정 게스트`, `계정 이미 가입`, `계정 로그인 확인`, `계정 회원 Google`, `계정 회원 카카오`, `계정 탈퇴 커플`, `계정 탈퇴 개인` |

공용 컴포넌트(`CoreDesignSystem`, design-system "컴포넌트"): 버튼(채움·아웃라인·면·파괴적·브랜드), 다이얼로그(폭 최대 320, 모서리 24, `shadow-dialog`), 앱바(64), 목록 행·섹션, 배너, 아바타, 시작 로고(`design/logo/duriseo-mark-start.svg`). 문구는 SCREENS.md 그대로, Android `strings.xml`과 같은 글자.

### C. API

| API | 요청 → 성공 | 오류 → 앱 동작 | 인증 |
| --- | --- | --- | --- |
| `POST /auth/guest` | 201 `AuthTokens` | 공통 오류 | 없음 |
| `POST /auth/social` | `{provider, token}` → 200 `AuthTokens` | `SOCIAL_TOKEN_INVALID`·`INTERNAL_ERROR` → 공통 오류 | 없음 |
| `POST /auth/link` | `{provider, token}` → 204 | `SOCIAL_ALREADY_USED` → 다이얼로그 ①, `GUEST_ONLY` → 공통 오류 + `GET /me`, 그 밖 공통 오류 | 있음 |
| `POST /auth/switch` | `{provider, token}` → 200 `AuthTokens` | 공통 오류(게스트 그대로) | 있음 |
| `POST /auth/refresh` | `{refreshToken}` → 200 `AuthTokens` | `SESSION_REPLACED` → 세션 종료(안내), `SESSION_INVALID` → 세션 종료(안내 없음), 네트워크 → `.offline`(토큰 유지) | 없음 |
| `POST /auth/logout` | 204 | `SESSION_*` → 세션 종료, 그 밖 공통 오류(로그인 유지) | 있음 |
| `GET /me` | 200 `Me`(`createdAt` 포함) | 조용히 | 있음 |
| `PATCH /me` | `{timeZone}`만 → 200 `Me` | 로그만 | 있음 |
| `DELETE /me` | 204 | `SESSION_*` → 세션 종료, 그 밖 공통 오류 | 있음 |

`SESSION_REPLACED`·`SESSION_INVALID`는 화면 스낵바를 띄우지 않는다(세션 종료 흐름이 처리). `Me`의 모르는 enum 값은 공통 오류로 본다.

### D. 저장

- Keychain `KeychainTokenStorage`(`DataLocal`, 결정 1·2), `Domain`에 `AuthTokens`·`TokenStorage` 프로토콜·`SessionEndReason`.
- GRDB 첫 마이그레이션 `v1-me`: 테이블 `me` 한 행 (Android `MeEntity`와 같은 열 + `created_at`).
- `UserDefaults`: 설치 표시(결정 1), 최근 로그인 수단(결정 7).
- 세션 정리 함수 하나(토큰·DB·사용자 설정·소셜 SDK)를 로그아웃·탈퇴·switch·세션 끊김이 함께 쓴다.

## 읽을 곳

| 묶음 | 문서·파일 | 위치 |
| --- | --- | --- |
| 기능 | `../Docs/docs/PRD.md` | 6.1 FR-AUTH(`### 6.1`~`### 6.2`), 6.7 FR-SET-01, D-51·D-86·D-88·D-154·D-188·D-191, Q-25 |
| 시작 화면 | `../Docs/docs/SCREENS.md` 57~90행, `design/source/Main*.dc.html`, `design/logo/duriseo-mark-start.svg` | 이미지 `SCR-START-01*.png` |
| 전체 메뉴·계정 | `../Docs/docs/SCREENS.md` 421~476행, `design/source/Menu*.dc.html`, `Account*.dc.html` | 이미지 `SCR-SET-01*.png` (계정 관련만) |
| 공통 | SCREENS 공통 표(20~50행): 다이얼로그, 요청 중, 소셜 로그인 취소, 공통 오류 | design-system "컴포넌트" |
| API | `../Docs/docs/API.md` 1장(인증·401), 3.1, 4.1~4.3·4.6·4.7, 5장 | |
| Android 참고 | `../Android/docs/progress/archive/unit-2.md`, `feature/auth`, `feature/settings`, `data/remote/.../auth/` | 동작만 맞춤 |
| 코드 | `Packages/Data/Sources/DataRemote/Client/APIClient.swift`(인증·갱신 추가), `DataLocal/DuriseoDatabase.swift`(마이그레이션), `FeatureMain`(시작 분기), `App/AppContainer.swift`, `project.yml`(URL 스킴), `Config/*.xcconfig` | |

## 서버 연동

| API | 개발 서버 | 확인 |
| --- | --- | --- |
| 인증 9개 | 배포됨 (Server 단위 1) | 단위 테스트는 가짜 `URLProtocol`. 맥에서 게스트 시작은 바로, Google·카카오는 콘솔 등록(사람) 뒤 |

## 라이브러리 (MODULES.md 3장)

| 라이브러리 | 타깃 | 비고 |
| --- | --- | --- |
| GoogleSignIn-iOS (`https://github.com/google/GoogleSignIn-iOS`) | `CoreCommon` | 최신 안정판을 CI로 확인 |
| Kakao SDK (`https://github.com/kakao/kakao-ios-sdk`, KakaoSDKAuth·KakaoSDKUser) | `CoreCommon` | 최신 안정판을 CI로 확인 |

## 사람이 할 일 (기기 로그인 확인 전, 한 단계씩 안내)

1. Google Cloud: iOS OAuth 클라이언트(번들 ID `com.duriseo.ios`) 만들기 → `Secrets.xcconfig`에 iOS 클라이언트 ID·뒤집은 ID, 서버(웹) 클라이언트 ID
2. 카카오 Developers: 플랫폼 › iOS에 번들 ID `com.duriseo.ios` 등록 → 네이티브 앱 키(Android와 같음)

## 다음 단계용 메모

- 토큰: `Domain/Auth/AuthTokens.swift`(프로토콜들), `DataLocal/Auth/KeychainTokenStorage.swift`, 갱신 `DataRemote/Auth/TokenRefresher.swift`, 401 처리 `APIClient.perform`. 새 API는 `APIRequest(requiresAuth:)` 기본값 true로 만들면 토큰이 붙는다.
- 세션 정리 한 곳: `DataRepository/Auth/SessionManager.swift`(`clearLocalData`는 GRDB의 모든 테이블을 비운다. 새 테이블은 따로 지울 필요 없음).
- 내 정보: GRDB `me` 테이블(JSON 한 행), `MeRepository.observeMe()`. 단위 3 프로필 카드·연결 정보가 이걸 구독한다.
- 공용 UI: `CoreDesignSystem`의 `DuriseoButtonStyle`·`DuriseoDialog`·`DuriseoLoadingOverlay`·`duriseoOverlays(...)`(위에서 40 스낵바)·`DuriseoAppBar`·`DuriseoGuestBanner`·`SnackbarMessage`+`snackbarAutoDismiss`. 보드 값은 `DuriseoBoard`·`DuriseoTextStyle` 보드 스타일에 모았다.
- 효과 구독: AsyncStream은 구독이 취소되면 끝나므로 NavigationStack 안의 화면은 효과 `.task`를 바깥(스택)에 둔다 (`SettingsView` 참고).
- 시작 분기: `FeatureMain/RootStore.swift`. 로그인 뒤 `LoginDestination.coupleConnect`는 단위 3에서 SCR-COUPLE-01로 보낸다(지금은 캘린더).
- 전체 메뉴는 `fullScreenCover`로 띄운다. 단위 4에서 캘린더 앱바 버튼이 생기면 `MainView`의 임시 버튼을 지운다.

## 리뷰 기록

| 회차 | Critical | Major | 비고 |
| --- | --- | --- | --- |

## 남은 일

- 맥에서 확인(CI로 못 봄): 게스트 시작 → 캘린더, 앱 재실행 시 바로 캘린더, 전체 메뉴 → 계정 → 로그아웃·탈퇴, 재설치 후 시작 화면. Google·카카오 로그인은 콘솔 등록과 `Secrets.xcconfig` 값(새 키 `DURISEO_GOOGLE_REVERSED_CLIENT_ID` 포함) 뒤.
- 화면 모양은 디자인 이미지와 아직 비교하지 않았다 (사용자가 디자인은 나중에 한 번에 보기로 함).
- `SCR-SET-01--update-unknown.png` 등 iOS 상태 이미지(`prd-v0.24` 요청서)는 단위 2에서 쓰지 않았다(전체 메뉴의 앱 정보 카드는 단위 8).
