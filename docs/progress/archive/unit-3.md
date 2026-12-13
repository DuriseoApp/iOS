# 단위 3: 커플

> 브랜치: `feat/3-couple` (3-1), 3-2는 3-1 머지 뒤 새 브랜치 · PR: 3-1 #5(머지), 3-2 `feat/3-2-couple-menu` · 상태: 3-2 PR 완료
> 기준: PRD v0.24 (Docs `780fa99`) 6.2 FR-COUPLE, 6.3 FR-CAL-04, 6.1 중 단위 2가 미룬 FR-AUTH-02 AC1·FR-AUTH-03 AC4·FR-AUTH-04 AC2·FR-AUTH-05 AC3, 6.7 FR-SET-01(커플 부분), D-31·D-42·D-48·D-67·D-70·D-76·D-79·D-84·D-93~D-103·D-116·D-124·D-125·D-191, Q-27 / SCREENS.md 288~380행(커플 연결), 421~530행(SCR-SET-01·03) / API.md 3.1·3.2, 4.4, 4.5, 5장
> Android 단위 3(`../Android/docs/progress/archive/unit-3.md`)과 같은 범위다. 그때의 확인 필요 18건은 Docs v0.9 이후 모두 문서로 정해졌고 상태 이미지도 모두 있다(이미지 대기 없음).
> 서버: Server 단위 2(커플)는 개발 서버에 배포돼 있다. 단위 테스트는 가짜 `URLProtocol`.

## 나누기 (사용자 결정, 2026-12-13)

| PR | 범위 |
| --- | --- |
| **3-1 연결 흐름** | SCR-COUPLE-01(회원·게스트), SCR-COUPLE-02, SCR-COUPLE-03, SCR-COUPLE-04 연결 완료 시트, 처음 만난 날 선택 시트(연도·월 선택 포함, 공용), 해제 감지와 앱 초기화(다음 `GET /me`·앱으로 돌아올 때), 로그인 뒤 분기(FR-AUTH-02 AC1), 게스트 연동 뒤 돌아오기(FR-AUTH-03 AC4), 다른 계정으로 로그인(FR-AUTH-05 AC3), 사람 색 `PersonColors`를 서버 값으로(FR-CAL-04 AC1) |
| **3-2 전체 메뉴 커플 부분** | SCR-SET-01 프로필 카드·꾸미기 › 우리 색상 행·연결 정보 행, 연결 정보 하위 화면(커플·혼자), 연결 해제(FR-COUPLE-05 AC1), 처음 만난 날 수정, SCR-SET-03 우리 색상(FR-CAL-04 AC2~AC7) |

**이 단위에서 하지 않는 것**

| ID | 이유 | 단위 |
| --- | --- | --- |
| 동기화 신호 `SYNC SPACE/LINKED·UNLINKED`, 해제 푸시 | iOS는 푸시가 없다 (D-191). 5초 `GET /me`·[연결 확인하기]·앱 시작·앱으로 돌아올 때(Q-27)·전체 메뉴·연결 정보 진입으로 안다 | — |
| 커플 연결 때 알림 권한 요청 (D-70) | iOS는 알림 권한을 묻지 않는다 (D-191, API 7장) | — |
| SCR-CAL-01 D-day·"처음 만난 날 입력하기 ›" (FR-COUPLE-04 AC2), 일정 색 | 캘린더 단위 4. 시트는 지금의 캘린더 자리표시 위에 뜬다 | 4 |
| 자동 기념일 재계산 화면 | 단위 5 | 5 |
| [내 프로필 수정]·아바타 연필 배지 (SCR-SET-04) | 갈 화면이 단위 8. 그리지 않는다 (사용자 결정, Android 결정 8과 같음) | 8 |
| 정보 섹션·앱 정보 카드·광고 | 단위 8·10 | 8·10 |

## 결정

사용자 결정 (2026-12-13)

1. 단위를 3-1·3-2 두 PR로 나눈다.
2. SCR-COUPLE-03 [붙여넣기]는 보드 모양 버튼 그대로, 누르면 `UIPasteboard`를 읽는다. iOS가 처음에 "붙여넣기 허용"을 묻는 것은 시스템 동작이라 그대로 둔다. 거부하거나 비어 있으면 아무 일도 없다.
3. [내 프로필 수정]·연필 배지는 단위 8까지 그리지 않는다 (문서와 다름, PR 본문에 적음).

Android 결정을 그대로 따르는 것 (번호는 Android 기록)

4. 시트 [시작하기] 쓰기 순서: 날짜를 골랐으면 `PATCH /space` → 기록 선택이 있으면 `POST /couple/import` → 닫기 + 확인한 공간 ID 저장. 실패하면 멈추고 공통 오류, 시트 유지. `NO_IMPORT_PENDING`은 이미 정한 것으로 보고 닫기 (Android 2).
5. `GET /space`는 부르지 않는다. `Me.space`에 다 있고 `PATCH` 응답 `Space`를 내 정보에 합친다 (Android 3·23).
6. 코드 남은 시간·재요청 시각은 응답의 `expiresAt`·`reissueAvailableAt`을 `AppClock`과 비교한다. 만료로 보이면 `current`를 먼저 부르고 404일 때만 `POST` (Android 4, FR-COUPLE-01 AC5). 화면이 보이지 않으면(앱이 백그라운드) 만들지 않는다 (D-42).
7. 확인한 공간 ID는 `UserDefaults`(`DeviceSettings`)에 두고 API 4.4 8단계의 세 시점에 저장한다. 시트가 필요한지는 사건이 아니라 내 정보와 이 값에서 매번 계산한다 (Android 5·16).
8. 해제를 알면(공간 ID가 다르거나 COUPLE → PERSONAL, `NOT_COUPLE`) 토큰·소셜 SDK·최근 로그인 수단은 두고 GRDB와 확인한 공간 ID를 지운 뒤 `GET /me`를 다시 읽고 SCR-COUPLE-01로 간다 (Android 8·15·17, D-103). 커플 X → 커플 Y도 Android 22와 같다.
9. 계정 화면 출처: SCR-COUPLE-01(게스트)의 [로그인하고 연결하기]로 들어간 계정 화면은 연동 성공 뒤 안내 없이 SCR-COUPLE-01(회원)로 돌아간다 (D-79, Android 6).
10. 코드 입력: 보이지 않는 `TextField` + 칸 6개. 입력 정리 = 대문자 + 영문·숫자 아닌 글자 제거 + 6자 (보드 `clean()`, Android 10). 입력 제한 [N]은 `ceil(retryAfterSeconds/60)`, 최소 1 (Android 18).
11. D+N = 오늘 − 처음 만난 날 + 1, 최소 1 (D-116). `Domain`의 순수 함수로 두고 단위 5가 같이 쓴다.
12. 아바타 "나·너·둘", 모르는 팔레트 키는 기본 사람 색으로 그린다 (Android 13, API 3.2).
13. 바텀시트는 `CoreDesignSystem`의 공용 레이어로 그린다(위 모서리 24, 손잡이). 시스템 `.sheet`를 쓰지 않는다 (CONVENTIONS "SwiftUI": 하단 탭 위에 떠야 함). 가져올 기록이 있으면 [시작하기] 전에는 닫히지 않는다 (FR-COUPLE-03 AC4).

iOS에만 있는 것

14. 공유는 `ShareLink`(코드 6자리만, D-102), 복사는 `UIPasteboard` + 버튼 라벨 "복사됨".
15. 5초 확인은 SCR-COUPLE-02가 보이고 앱이 활성일 때만 한다 (`scenePhase`). 다른 화면은 Q-27대로 앱으로 돌아올 때 내 정보를 다시 읽는다(단위 2의 `RootStore.becameActive`에 해제 감지를 더함).
16. 리뷰는 단위 2처럼 리드가 diff를 보고, 공간 바뀜 감지·초기화·시트 조건은 테스트를 촘촘히 쓴다.

## 범위 (3-1)

(S) Store + 가짜 리포지토리, (R) 리포지토리 + 가짜 remote + 메모리 DB, (C) `APIClient` + 가짜 `URLProtocol`

| ID | 내용 | 테스트 (대표) |
| --- | --- | --- |
| FR-COUPLE-01 AC1·AC3·AC4·AC5 | 코드 보기(`current` → 404면 `POST`), 재요청 대기, 소문자 → 대문자, 만료 뒤 새 코드 + 안내, 백그라운드면 안 만듦 | (S) `FR-COUPLE-01 AC1 유효한 코드가 없으면 새 코드를 만든다`, `…AC3 1분이 지나기 전에는 재요청 버튼이 꺼지고 남은 초를 보여 준다`, `…AC5 남은 시간이 0이 되면 새 코드와 안내를 보여 준다`, (C) `API POST invite-codes의 429는 retryAfterSeconds를 읽는다` |
| FR-COUPLE-02 AC1~AC5 | 연결(`POST /couple/join`) → 내 정보 → 캘린더 + 시트, 코드 오류 6종 문구, 입력 제한, 5초 확인·[연결 확인하기]·"아직 연결되지 않았어요" | (S) `FR-COUPLE-02 AC2 코드 오류는 종류마다 다른 문구를 보여 준다`, `…AC4 입력 제한이면 안내를 보여 주고 연결을 시도하지 않는다`, `…AC5 공간이 커플이 되면 캘린더로 가고 시트를 요청한다` |
| FR-COUPLE-03 AC1~AC6 | 시트: 개수 문구, [가져오기] 미리 선택, 가져오지 않기 확인, 닫기 막음, 다시 뜨는 조건 | (S) `FR-COUPLE-03 AC2 삭제하고 시작을 누르면 import false를 보낸다`, `…AC4 가져올 기록이 있으면 시작하기 전에는 시트를 닫을 수 없다`, (R) `FR-COUPLE-03 AC4 importPending이 true면 다음 실행 때 시트를 다시 요청한다` |
| FR-COUPLE-04 AC1·AC3·AC4 (시트) | 날짜 칸 → 날짜 시트 한 겹 위, [저장]은 칸만, [시작하기]에서 `PATCH /space`, 1950-01-01~오늘, 연도·월 선택 | (S) `FR-COUPLE-04 AC3 오늘보다 뒤 날짜는 고를 수 없다`, (C) `API PATCH space는 startDate만 보내고 Space를 읽는다` |
| FR-COUPLE-05 AC3·AC4, FR-COUPLE-06 | 해제 감지 → 초기화 → SCR-COUPLE-01, 복구 연결도 같은 시트 | (R) `FR-COUPLE-05 AC3 다음 실행 때 공간이 커플에서 개인으로 바뀌었으면 초기화한다`, `…AC3 초기화는 토큰을 남기고 기기 데이터를 지운다` |
| FR-AUTH-02 AC1, FR-AUTH-03 AC4, FR-AUTH-04 AC2, FR-AUTH-05 AC3 | 새 소셜 회원 → SCR-COUPLE-01, 게스트 연결 안내·연동 뒤 돌아오기, 다른 계정으로 로그인 | (S) `FR-AUTH-02 AC1 신규 회원은 로그인 뒤 커플 연결 화면으로 간다`, `FR-AUTH-03 AC4 커플 연결에서 시작한 연동이 끝나면 성공 안내 없이 돌아간다` |
| FR-CAL-04 AC1 | 내 정보의 색 → `PersonColors` (개인 공간은 나만) | `FR-CAL-04 AC1 내 정보의 색으로 PersonColors를 만든다` |
| NFR-OFF-02, D-88 | 코드 만들기·연결·가져오기·날짜 저장은 온라인 쓰기, 서버 오류는 공통 오류 | 각 쓰기마다 |

화면: SCR-COUPLE-01(회원·게스트·로그아웃 확인), SCR-COUPLE-02(기본·받는 중·재요청 대기·새 코드·아직 연결 전), SCR-COUPLE-03(빈칸·6자리·오류·입력 제한), SCR-COUPLE-04(기록 있음·없음·날짜 고름·가져오지 않기 확인), 처음 만난 날 시트(달력·연도·월). 이미지는 `design/screens/` 모두 있음.

API: `GET /invite-codes/current`, `POST /invite-codes`, `POST /couple/join`, `POST /couple/import`, `PATCH /space`(3-1은 날짜만). 3-2에서 `PATCH /space/colors`, `DELETE /couple`.

## 읽을 곳

| 묶음 | 문서·파일 | 위치 |
| --- | --- | --- |
| 기능 | `../Docs/docs/PRD.md` | 6.2 FR-COUPLE(276행~), FR-CAL-04(373행~), D-93~D-103 |
| 화면 | `../Docs/docs/SCREENS.md` | 288~380행, 공통 표 24~54행 |
| 보드 | `../Docs/design/source/` | `Connect*`, `InviteCreate*`, `InviteEnter*`, `CalendarLinkedSheet*`, `StartDateSheet*` |
| 컴포넌트 | `../Docs/design/design-system.md` | 342~410행(연결 방법 카드·초대코드·시트·처음 만난 날), 459~478행(연도·월 선택), "아바타", "바텀시트" |
| API | `../Docs/docs/API.md` | 3.1·3.2(206행~), 4.4(684행~), 4.5(740행~), 5장(804행~) |
| Android 참고 | `../Android/docs/progress/archive/unit-3.md`, `feature/couple`, `data/repository/.../couple` | 동작만 맞춤 |
| 코드 | `FeatureMain/RootStore.swift`·`RootView.swift`(분기·초기화), `FeatureSettings/AccountStore.swift`(출처), `DataRepository/Auth/SessionManager.swift`(정리 재사용), `DataLocal/Auth/DeviceSettings.swift`, `CoreDesignSystem/Theme/PersonColors.swift` | |

## 서버 연동

| API | 개발 서버 | 확인 |
| --- | --- | --- |
| 커플 6개 | 배포됨 (Server 단위 2) | 단위 테스트는 가짜 `URLProtocol`. 두 기기 연결은 맥에서 시뮬레이터 + 실제 폰 또는 Android 기기로 |

## 다음 단계용 메모

3-1에서 만든 것 (3-2가 이어 쓴다)

- 공간 감지: `DataRepository/Auth/MeRepositoryImpl.swift`의 `saveLocked`(해제 감지 → 저장 → 확인한 공간 ID), `resetAfterUnlink`, `linkedSheetNeeded`. 쓰기 응답 `Space`는 `apply(_:requestedGeneration:)`로 합친다. 모든 저장은 `AsyncLock` 아래, 요청 전 `CacheGeneration`을 적어 둔다.
- 확인한 공간 ID: `DataLocal/Me/AcknowledgedSpaceStore.swift`(UserDefaults). `SessionManager.clearUserData()`가 GRDB와 이 값을 지운다(토큰·소셜·최근 수단은 남김).
- `CoupleRepository`(Domain) / `CoupleRepositoryImpl`·`CoupleAPI`: 3-2에서 `updateColors`, `unlink`(`DELETE /couple`, `NOT_COUPLE`도 성공으로 보고 `resetAfterUnlink`)를 더한다. `updateStartDate`는 이미 있다(전체 메뉴 [처음 만난 날 수정]이 그대로 씀).
- 공용 UI: `StartDatePickerSheet`(연도·월 선택 포함, `onSave`가 저장 방식을 정함), `DuriseoBottomSheet`, `DuriseoPrimaryButtonStyle`, `DuriseoCodeBoxes`, `DuriseoCoupleMarks`, `DuriseoDateText.yearMonthDay`, `PersonColors(myKey:partnerKey:togetherKey:)`. D+N은 `StartDateRules.daysTogether`.
- 화면 흐름: `FeatureMain/RootView.swift`의 `CoupleFlowView`(SCR-COUPLE-01 → 02·03, 게스트는 `AccountView(fromCouple: true)`). 3-2의 전체 메뉴 [상대와 연결하기]·연결 정보는 이것을 `showsBack: true`로 `SettingsView` 안에서 띄우면 된다 (`Outcome.back`).
- 루트 분기: `RootStore.Route`에 `.coupleConnect`. `spaceChanges`의 `.unlinked`면 `routeID`를 새로 만들어 SCR-COUPLE-01 하나로.

## 리뷰 기록

| 회차 | Critical | Major | 비고 |
| --- | --- | --- | --- |

3-2에서 만든 것

- 전체 메뉴 흐름은 `FeatureMain/MenuFlowView.swift`로 옮겼다 (기능 모듈끼리 서로 모르므로 계정·우리 색상·연결 정보·커플 연결 이동을 여기서 잇는다). `FeatureSettings`는 `MenuView`·`AccountView`·`ConnectionInfoView`·`ColorSettingsView`를 내놓는다.
- `CoupleRepository.updateColors(ColorChange)`(바뀐 것만, 나는 내 userId·상대는 상대 userId), `unlink()`(성공·`NOT_COUPLE` 모두 `resetAfterUnlink`). 공간 쓰기 공통은 `CoupleRepositoryImpl.patchSpace`.
- 공용 UI: `DuriseoAvatar`(나·너·둘), `DuriseoEmptyAvatar`(점선 원), `DuriseoColorDot`, `DuriseoDashedGap`, `DuriseoLogo.mark`. 수치는 `DuriseoBoard.Profile`·`Colors`.
- 연결 정보 화면에 들어올 때 `GET /me`를 다시 읽는다(iOS는 해제 푸시가 없음).

## 남은 일

- 맥에서 확인(CI로 못 봄): 두 기기 연결(시뮬레이터 + 폰 또는 Android), 5초 확인, 붙여넣기 허용 창, 공유 창, 시트 닫기 막음, 앱을 껐다 켜면 시트 다시 뜸, 상대가 해제하면 앱으로 돌아올 때 SCR-COUPLE-01.
- 화면 모양은 디자인 이미지와 아직 비교하지 않았다 (사용자가 나중에 한 번에). 연결 카드·패널 등의 일부 수치는 보드 값을 `DuriseoBoard.Couple`·`Sheet`에 모았다.
