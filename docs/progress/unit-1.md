# 단위 1: 기반

> 브랜치: `feat/1-foundation` · PR: https://github.com/DuriseoApp/iOS/pull/3 · 상태: PR 완료
> 기준: PRD v0.24 (Docs `780fa99`), SCREENS.md 공통 표(캔버스 버전 53), design-system.md "하단 탭"·"스낵바"·"사람 색 규칙", tokens.json(`$meta.updated` 2026-10-18), API.md 1장·1.1·5장
> Android 단위 1(`../Android/docs/progress/archive/unit-1.md`)과 같은 범위를 Swift로 옮긴다. Android 단위 1 때의 "확인 필요" 12건은 그 뒤 Docs에 모두 반영돼 이번에는 문서 빈 곳이 없다.

단위 1은 기반만 만든다. 인증 화면(단위 2)과 기능 화면(SCR-CAL·MEMO 등)은 만들지 않는다. 캘린더·메모 탭 내용은 문구 없는 빈 자리표시 화면이다 (문서에 없는 문구를 만들지 않기 위해).

## 결정 (사용자, 2026-12-12)

1. 기기 저장소: **GRDB** (`DataLocal`). Room처럼 값 흐름 구독(`ValueObservation` → `AsyncStream`)과 마이그레이션을 다룬다. 단위 1은 DB 파일·마이그레이터 틀까지, 테이블은 첫 엔티티 단위에서
2. 결과 타입: **타입 있는 throws** `throws(DataError)` (Swift 6). 읽기 흐름은 `AsyncStream`
3. 글꼴: **앱에 넣기** (IBM Plex Sans KR 4굵기 + Mono, 약 10MB). IBM 배포본 woff2를 TTF 형식으로만 바꿈. 라이선스 `OFL-*.txt`를 함께 둠

## 범위

### A. Domain 기초

| ID | 내용 | 테스트 |
| --- | --- | --- |
| ARCH 3장 | `DataError`(`.api(ApiError)` / `.offline`), `ApiError(code, details, traceId)` + `knownCode`, `ErrorCode` 27개(API.md 5장에서 앱이 받는 것, `ADMIN_KEY_INVALID`·`WEBHOOK_UNAUTHORIZED` 제외), `ErrorDetails`(`.fields([FieldError])` / `.retryAfter(seconds)`) | `API 5장 모르는 코드는 knownCode가 nil이다`, `API 5장 ErrorCode 원문은 서버 문자열과 같다` |
| NFR-OFF-02 | `NetworkMonitor` 프로토콜 (`isOnline: AsyncStream<Bool>`, `isOnlineNow: Bool`) | — |
| NFR-TIME-01 | `LocalDate`(연·월·일, `Comparable`, `YYYY-MM-DD` 문자열 변환, 1950~2050 범위 상수) | `NFR-TIME-01 LocalDate는 YYYY-MM-DD를 읽고 쓴다`, `…잘못된 날짜(2월 30일)는 읽지 않는다` |
| ARCH 7장 | `AppClock` 프로토콜(`now: Date`) | — |

### B. 디자인 토큰 → SwiftUI (`/sync-tokens`, `CoreDesignSystem/Theme/`)

| 토큰 묶음 | 개수 | 반영 |
| --- | --- | --- |
| `color.*` | 30 | `DuriseoColor`: 이름 camelCase (`brand500`, `ink900`, `scrim` 등), hex 그대로 |
| `person-*`, `pick` | 3 + 12 | `PersonColors(me, partner, together)` + `EnvironmentValues.personColors`(기본값 = 토큰), `PickPalette`(키 `pick-orange`…`pick-ink`, 순서 유지) |
| 아바타 글자색 | — | `onPersonColor(_:)`: WCAG 상대휘도 > 0.2면 `ink900`, 아니면 흰색 (design-system "사람 색 규칙") |
| `font`, `typography.*` | 2 + 13 | `DuriseoTypography`: 스타일마다 크기·굵기·행간·자간. 글꼴 파일은 확인 필요 1 |
| `radius.*`, `space.*`, `size.*` | 8 + 7 + 12 | `DuriseoRadius`, `DuriseoSpacing`, `DuriseoSize` (`CGFloat`, pt) |
| `shadow.*` | 3 | `DuriseoShadow` (`.shadow(color:radius:x:y:)`) |

| 테스트 / Preview | |
| --- | --- |
| `FR-CAL-04 아바타 글자색은 배경 상대휘도가 0.2보다 크면 ink-900이다` (`pick-amber`) / `…0.2 이하면 흰색이다` (`pick-blue`, `pick-ink`) | |
| `FR-CAL-04 우리 색상 팔레트는 tokens 순서대로 12색이다`, `FR-CAL-04 사람 색 기본값은 person-me, person-partner, person-together다` | |
| `tokens 색 값은 tokens.json과 같다` (brand-500, ink-900, scrim 알파 0.48) | |
| Preview `색 견본`, `팔레트`, `글꼴 견본`, `모서리`, `그림자` | |

### C. 공용 컴포넌트와 하단 탭 (D-30, design-system "하단 탭"·"스낵바")

| ID | 내용 | 테스트 / Preview |
| --- | --- | --- |
| D-30 | `MainTab`(`.calendar`·`.memo`), 첫 탭은 캘린더. `FeatureMain`의 `MainView`가 하단 탭 + 탭별 빈 자리표시. 탭 전환 때 탭 상태 유지 | `D-30 하단 탭은 캘린더와 메모 두 개다`, `D-30 앱의 첫 화면은 캘린더 탭이다` |
| design-system 하단 탭 | `DuriseoBottomNav`(`CoreDesignSystem`): 높이 80, 배경 `surface-0`, 위 테두리 1 `line-100`, 알약 56×30·모서리 15(선택만 `brand-100`), 아이콘 22 선택 `brand-700`·비선택 `ink-500`, 라벨 12 선택 700 `ink-900`·비선택 500 `ink-500`, 행간 16, 간격 4. 시스템 홈 인디케이터 영역은 80 아래에 더한다. 문구 "캘린더"·"메모" | Preview `하단 탭 캘린더 선택`, `하단 탭 메모 선택` |
| 탭 아이콘 | Docs `design/icons/tab-calendar.svg`·`tab-memo.svg`를 `CoreDesignSystem`의 에셋 카탈로그에 SVG(벡터 유지, 템플릿 렌더링)로 | Preview로 확인 |
| 접근성 | 탭 묶음 라벨 "주요 메뉴", 선택 칸 `.isSelected`, 아이콘은 장식(라벨이 있음) | `D-30 탭 라벨은 캘린더와 메모다` |
| design-system 스낵바 | `DuriseoSnackbar`: `ink-900` 면, 흰 글자 14/400/행간 21, 모서리 14, 안쪽 위아래 14·좌우 16, 좌우 16 띄움, `shadow-fab`, 문구 한 줄, 나타나면 VoiceOver가 읽음. 위치는 호출하는 쪽이 정한다(탭 있는 화면 바닥 96, 없는 화면 위 40, D-126) | Preview `스낵바` |
| NFR-OFF-02, SCREENS 공통 | 오류 → 문구: `.offline` → "인터넷 연결이 필요해요", 그 밖 `.api` → "문제가 생겼어요. 잠시 후 다시 시도해 주세요" (`DataError.message`) | `NFR-OFF-02 offline 오류는 인터넷 연결이 필요해요다`, `SCREENS 공통 모르는 코드와 INTERNAL_ERROR는 공통 오류 문구다` |

### D. 응답 형식 1.1·오류 변환·공통 헤더 (`DataRemote`, API.md 1장·1.1·5장, D-194)

| ID | 내용 | 테스트 (가짜 `URLProtocol`) |
| --- | --- | --- |
| API 1장 | `APIClient`(URLSession, `async throws(DataError)`): `https://<호스트>/api/v1/…`. JSON camelCase. 일시 `YYYY-MM-DDTHH:MM:SSZ` ↔ `Date`, 날짜 `YYYY-MM-DD` ↔ `LocalDate` | `API 1장 일시는 초 단위 Z 문자열로 읽고 쓴다`, `API 1장 날짜는 YYYY-MM-DD로 읽고 쓴다`, `API 1장 요청 주소는 호스트 뒤에 api v1 경로를 붙인다` |
| API 1장 공통 헤더 | 모든 요청에 `X-Platform: IOS`, `X-App-Version`(`CFBundleShortVersionString`), `X-App-Build`(`CFBundleVersion`), `X-OS-Version`(iOS 메이저 버전 정수) | `D-194 모든 요청에 공통 헤더 4개를 붙인다`, `D-194 OS 버전은 메이저 정수만 보낸다(17.4.1 → 17)` |
| API 1.1 | 단건(봉투 없음), `ListResponse<T>`, `PageResponse<T>`, `CountedPageResponse<T>`, 204 본문 없음 | `API 1.1 단건 성공 응답은 봉투 없이 읽는다`, `…페이지 목록은 items와 nextCursor를 읽는다`, `…204는 본문 없이 성공이다` |
| API 1.1 오류 객체 | `{code, message, details, traceId}` → `ApiError`(`message`는 담지 않고 Debug 로그에만). `details`: `VALIDATION_FAILED`·`DATE_OUT_OF_RANGE` → fields, `INVITE_REISSUE_TOO_SOON`·`INVITE_RATE_LIMITED` → retryAfterSeconds, 모양이 다르면 nil | `API 1.1 오류 본문은 code와 traceId를 읽고 message는 버린다`, `…VALIDATION_FAILED의 details.fields를 읽는다`, `…retryAfterSeconds를 읽는다` |
| SCREENS 공통·ARCH 3장 | JSON이 아닌 오류 본문, 모양이 맞지 않는 성공 본문, 비어 있는 호스트(CI) → `INTERNAL_ERROR` | `API 1.1 JSON이 아닌 오류 본문은 INTERNAL_ERROR다`, `…호스트가 비어 있으면 요청하지 않고 INTERNAL_ERROR다` |
| NFR-OFF-02 | `URLError`(연결 없음·시간 초과 등) → `.offline` | `NFR-OFF-02 연결이 끊기면 offline이다`, `NFR-OFF-02 시간 초과는 offline이다` |
| NFR-SEC-01 | 로그: Debug는 요청·응답 전체, Release는 경로·상태만(토큰·본문 없음) | `NFR-SEC-01 Release 로그에는 Authorization 값이 없다` |
| NFR-OFF-02 | `NWPathMonitor`로 `NetworkMonitor` 구현 (`DataRemote`) | (기기 동작이라 맥에서 확인) |

인증(토큰 갱신, 세션 끊김)은 단위 2. 단위 1의 클라이언트는 인증 없이 부른다.

### E. 저장소·쓰기 도우미 (`DataLocal`, `DataRepository`)

| ID | 내용 | 테스트 |
| --- | --- | --- |
| 결정 1 | GRDB 추가(`DataLocal`), `DuriseoDatabase`(앱 지원 폴더의 DB 파일, `DatabaseMigrator`, 테스트용 메모리 DB). 테이블 없음 | `DataLocal 메모리 DB를 열고 마이그레이션을 돌린다` |
| NFR-OFF-02 | `runOnlineWrite { … }`: 오프라인이면 블록을 부르지 않고 `.offline`을 던진다 | `NFR-OFF-02 오프라인이면 쓰기 요청을 보내지 않고 offline을 돌려준다` (가짜 `URLProtocol` 요청 수 0) |
| — | `UserDefaults` 설정 저장 래퍼 자리 (기기 단위 값: 단위 2 이후) | — |

### F. 앱 설정과 조립 (`App`, `CoreCommon`)

| ID | 내용 | 테스트 |
| --- | --- | --- |
| ARCH 6장 | `AppConfig`(`apiHost`, `adsMode`(test·none·real), 앱 버전·빌드): `Info.plist`의 `DuriseoApiHost`·`DuriseoAdsMode`·버전 값을 읽음. 비어 있으면 빈 값 | `ARCH 6장 Info 사전에서 설정값을 읽는다`, `…값이 없으면 빈 호스트다` |
| ARCH 1장 | `AppContainer`(앱 타깃): `AppConfig`, `APIClient`, `NetworkMonitor`, `DuriseoDatabase`, `SystemClock`을 한 번 만들고 `RootView`에 넘김 | 빌드로 확인 |
| ARCH 7장 | `SystemClock`(`AppClock` 구현), 로거 `DuriseoLog`(`OSLog`, 카테고리별) | — |
| 앱 | 표시 이름 "둘이서"(이미 `project.yml`), 글꼴 등록(확인 필요 1이 "넣기"면) | — |

### G. 테스트 도구

| 내용 | 위치 |
| --- | --- |
| 가짜 `URLProtocol`(`StubURLProtocol`: 요청 기록, 응답·오류 지정) | `DataRemoteTests`, `DataRepositoryTests` (두 곳뿐이라 공용 타깃을 만들지 않고 각자 둠) |
| 고정 시계 `FixedClock` | 필요한 테스트 타깃에 |
| 키트의 `moduleBuilds` 자리표시 테스트는 실제 테스트가 생긴 타깃에서 지운다 | |

## 읽을 곳

| 묶음 | 문서·파일 | 위치 |
| --- | --- | --- |
| A·D | `../Docs/docs/API.md` | 1장(11~48행), 1.1(49행~), 5장(804~836행) |
| A | `../Android/domain/.../error/` | `DataError.kt`, `ErrorCode.kt` (이름·모양 맞추기) |
| B | `../Docs/design/tokens.json` | 전체 |
| B·C | `../Docs/design/design-system.md` | "색"(23행~, 사람 색 규칙 36~40행), "글꼴"(45행~), "하단 탭"(134~153행), "스낵바"(155~172행) |
| C | `../Docs/docs/SCREENS.md` | 공통 표(20~50행): 하단 탭, 스낵바, 오프라인 안내, 공통 오류 |
| C | `../Docs/design/icons/` | `tab-calendar.svg`, `tab-memo.svg` |
| D | `../Android/data/remote/.../` | `response/ApiResponses.kt`, `call/ApiErrorBody.kt`, `network/CommonHeadersInterceptor.kt` |
| F | `project.yml`, `Config/*.xcconfig`, `App/DuriseoApp.swift` | 키트 |

## 서버 연동

| API | 개발 서버 배포 여부 | 확인 |
| --- | --- | --- |
| 없음 (경로는 단위 2부터) | 응답 형식 1.1은 서버에 있음 | 가짜 `URLProtocol`로, 서버 `ApiResponses.kt`·Android와 같은 모양인지 맞춰 봄 |

## 확인 필요

1. ~~글꼴 파일~~ → 해결: 앱에 넣기 (사용자 결정 2026-12-12, 위 "결정" 3)

## 다음 단계용 메모

- 오류: `Domain/Error/DataError.swift`(`DataError`, `ApiError`, `ErrorDetails`, `FieldError`), `ErrorCode.swift`. 호출은 `throws(DataError)`
- 네트워크: `DataRemote/Client/APIClient.swift`의 `send(_:as:)`(본문 읽기)·`send(_:)`(204). 요청은 `APIRequest`(`path`는 `/api/v1` 뒤), JSON 본문은 `APIRequest.json(_:_:body:)`. 공통 헤더는 클라이언트가 붙인다. 인증 헤더·토큰 갱신은 단위 2에서 이 클라이언트에 더한다
- 테스트 가짜 서버: `DataRemoteTests/StubURLProtocol.swift` (테스트마다 다른 호스트라 병렬 안전), 로그 수집 `LogCollector`
- 쓰기: `DataRepository/OnlineWrite.swift`의 `runOnlineWrite(monitor) { … }`
- 저장소: `DataLocal/DuriseoDatabase.swift`. 첫 테이블은 `migrator`에 `registerMigration("v1-…")`로 더한다
- 디자인: 색 `DuriseoColor.*`(원래 값 `TokenColors`), 글자 `.duriseoTextStyle(.bodyMedium)`, 간격 `DuriseoSpacing`, 크기 `DuriseoSize`, 모서리 `DuriseoRadius`, 그림자 `.duriseoShadow(.fab)`, 사람 색 `EnvironmentValues.personColors`·`onPersonColor(_:)`, 아이콘 `DuriseoIcon`, 오류 문구 `DataError.message`, 하단 탭 `DuriseoBottomNav`, 스낵바 `DuriseoSnackbar`
- 문구: 타깃마다 `Resources/Localizable.xcstrings`(키는 `영역.이름`, 값은 해요체), `String(localized: "키", bundle: .module)`
- 앱 조립: `App/AppContainer.swift` → `MainDependencies` → `RootView`

## 리뷰 기록

| 회차 | Critical | Major | 비고 |
| --- | --- | --- | --- |
| 1 | 0 | 0 | 리드가 diff로 확인 (사용량을 아끼려고 `ios-reviewer` 생략, 사용자에게 알림). CI: 빌드 3종 통과, 테스트 51개 통과, 우리 코드 경고 0 |

## 남은 일

- `Package.resolved`(GRDB 버전 고정)는 이 환경에 SwiftPM이 없어 커밋하지 못했다. 맥에서 처음 `xcodegen generate` 뒤 Xcode가 패키지를 받으면 `Packages/Data/Package.resolved`가 생기는지 보고, 생기면 다음 PR에 넣는다 (`upToNextMinor`라 7.12.x 안에서만 움직인다)
- 맥에서 확인: 하단 탭 모양(알약, 아이콘, 글꼴), 탭 전환
