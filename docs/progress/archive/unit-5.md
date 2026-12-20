# 단위 5: 기념일

> 브랜치: `feat/5-anniversary`(5-1), `feat/5-anniversary-edit`(5-2) · PR: #10 (5-1, 머지 완료), #11 (5-2) · 상태: 5-2 PR 완료 (#11)
> 기준: PRD v0.24 (FR-ANNIV-01~04, FR-CAL-01 AC2·AC8, D-65, D-71, D-75, D-104~D-106, D-117, D-121~D-123, D-156, D-157, Q-15, Q-19), SCREENS.md SCR-CAL-01·SCR-ANNIV-01·02, API.md 3.3 기념일 6개 경로·"같은 날 순서"·"커서 정렬 키"

사용자 결정 (2026-12-14):

1. 단위 5를 둘로 나눈다: **5-1 기념일 읽기**(API·기기 저장, 캘린더 표시, SCR-ANNIV-01) → **5-2 직접 기념일 작성·수정·삭제**(SCR-ANNIV-02).

## 5-1 범위: 기념일 읽기

| ID | 내용 | 테스트 |
| --- | --- | --- |
| API `GET /anniversaries?from=&to=` | 캘린더용. 월 앞뒤 하루 여유(Q-19), 응답 순서 그대로 기기에 위치와 함께 저장, 그 달 범위를 지우고 넣기 | `AnniversaryAPITests` month / `AnniversaryRepositoryTests` month, replaceMonth |
| API `GET /anniversaries/upcoming` | 커서 페이지. 화면에 들어올 때 첫 페이지로 바꾸고 스크롤 끝에서 이어 붙임. 기기 저장(오프라인은 저장된 목록) | `AnniversaryAPITests` upcoming / `AnniversaryRepositoryTests` upcoming, offline |
| API `GET /anniversaries/past` | `totalCount`로 "지난 기념일 N개", 0이면 행 숨김, 펼치면 목록(이어 붙임) | `AnniversaryAPITests` past / `AnniversaryRepositoryTests` past |
| FR-CAL-01 AC2, D-65, D-117, D-157 | 날짜 목록 맨 위 기념일 카드("기념일" 표시, 이름, 보조 줄 "자동 기념일"/"내가·상대가 만든 기념일"(+ " · 매년"), 자동은 그날의 D+N 알약, 직접은 사람 태그). 누르면 SCR-ANNIV-01 | `CalendarAnniversaryTests` anniversaryFirst, anniversaryDay / `AnniversaryRulesTests` dayNumber |
| FR-CAL-01 AC8, D-65, D-118 | 기념일 있는 날 `brand-500` 고리 + 사람 색 점 최대 2개(고리 없으면 3개). 펼친 칸 기념일 막대(막대 2개 안에 기념일 먼저) | `CalendarAnniversaryTests` ringAndDots / Preview "캘린더 기념일 있는 날", "캘린더 기념일 펼친 상태" |
| FR-CAL-01 AC3·AC5 | 앱바 "함께한 지 D+N ›"·"기념일 ›" → SCR-ANNIV-01. 처음 만난 날을 바꾸면 보이는 달 기념일 다시 불러오기 | `CalendarAnniversaryTests` openAnniversaries, refreshes, startDateReloads |
| FR-ANNIV-01 AC1~AC3 | 함께한 날 카드 D+N(처음 만난 날 = D+1, 최소 D+1), 개인 공간 없음 | `AnniversaryListStoreTests` together, solo |
| FR-ANNIV-02 AC1~AC6 | 자동 기념일은 서버 값 그대로(이름·2월 29일), 누를 수 없음, 처음 만난 날이 바뀌면 다시 불러옴 | `AnniversaryListStoreTests` onlyMine, startDateReloads / `AnniversaryRulesTests` canEdit |
| FR-ANNIV-03 AC2 | 직접 기념일은 작성자 것만 › (누르면 SCR-ANNIV-02, 5-2에서 연결), 상대 것은 누를 수 없음 | `AnniversaryListStoreTests` onlyMine |
| FR-ANNIV-04 AC1, D-75 | 오늘~2050 가까운 순, D-N 배지(오늘 "D-day", 30일 이내 `brand-100`/`brand-700`), 매년은 해마다 한 줄 | `AnniversaryListStoreTests` badge, meta, refresh, loadMore |
| FR-ANNIV-04 AC2 | 개인 공간: 카드 없이 목록, 빈 화면 "아직 기념일이 없어요" + [기념일 추가] | `AnniversaryListStoreTests` soloEmpty / Preview |
| FR-ANNIV-04 AC3, D-71 | "지난 기념일 N개" 접힘·펼침, 최근 순, 연도 없는 날짜 블록, 내 것만 › | `AnniversaryListStoreTests` pastToggle / Preview |
| FR-ANNIV-04 AC4 | 커플 + 처음 만난 날 없음: 안내 카드 + [처음 만난 날 입력] → 처음 만난 날 시트(`PATCH /space`), 자동 기념일 없음 | `AnniversaryListStoreTests` noStartDate, saveStartDateOffline |
| FR-ANNIV-04 AC5, Q-15, D-106 | 같은 날 순서는 서버 응답 순서 그대로(자동 일수 → 자동 주년 → 직접) | `AnniversaryRepositoryTests` keepsOrder |
| SCR-ANNIV-01 | 앱바(뒤로, "기념일", 추가 → 5-2), 하단 안내(커플·개인), 스낵바 위 40, 다시 불러오기(들어올 때·당겨서·앱으로 돌아올 때, 실패는 조용히) | `AnniversaryListStoreTests` back, refreshSilent, fullDate / Preview 기념일 커플, 기념일 개인 공간, 기념일 개인 빈 화면, 기념일 지난 펼침, 기념일 처음 만난 날 없음 |

**5-1에서 하지 않는 것**: SCR-ANNIV-02(5-2. 추가 버튼·내 항목 ›는 5-2에서 연결), 목록 광고(FR-AD-02, 단위 10), 기념일 알림·알림 목록에서 들어오기(단위 7, iOS는 푸시 없음 D-191), 저장 뒤 알림 권한(iOS 없음).

**문구**: 하단 안내는 SCREENS에 개인 공간 문구만 있어 커플 문구는 그림(`SCR-ANNIV-01.png`) 그대로 "100일 단위와 매년 돌아오는 날은 처음 만난 날로 자동 계산돼요. 직접 만든 기념일은 만든 사람만 고칠 수 있어요."(Android와 같음).

## 5-2 범위: 직접 기념일 작성·수정·삭제

| ID | 내용 | 테스트 |
| --- | --- | --- |
| API `POST /anniversaries` | `{name, date, repeatsYearly}` → 201. 성공하면 다가오는·지난 목록과 마지막으로 본 달을 다시 받는다 | `AnniversaryAPITests` create / `AnniversaryRepositoryTests` createRefreshes, writeOffline |
| API `PATCH /anniversaries/{id}` | 바꾼 필드만 보낸다 (D-156) | `AnniversaryAPITests` update / `AnniversaryRepositoryTests` updateRefreshes |
| API `DELETE /anniversaries/{id}` | 204 | `AnniversaryAPITests` delete / `AnniversaryRepositoryTests` updateRefreshes |
| FR-ANNIV-03 AC1, D-104 | 이름(앞뒤 공백 지움)·날짜·"매년 반복"으로 저장. 쓰기는 온라인에서만 (NFR-OFF-02) | `AnniversaryEditStoreTests` create, offline / `AnniversaryEditRulesTests` name |
| FR-ANNIV-03 AC4, D-122 | 새로 열면 날짜 오늘(기기 기준)·매년 반복 켜짐. 지운 뒤 빈 이름이면 [저장] 비활성, 30자에서 더 입력되지 않음, 글자 수 "N / 30" | `AnniversaryEditStoreTests` defaults, saveDisabled, maxLength / `AnniversaryEditRulesTests` maxLength |
| D-156 | 수정 화면의 날짜 칸은 누른 항목의 발생일. 바꾼 필드만 보내고, 바꾼 것이 없으면 요청 없이 닫기 | `AnniversaryEditStoreTests` patchOnlyChanged, patchDate, noChangeCloses / `AnniversaryEditRulesTests` emptyPatch |
| FR-ANNIV-03 AC2, D-71 | 진입: 앱바 추가 버튼·빈 화면 [기념일 추가](새로), 다가오는 목록의 내 직접 기념일·지난 기념일의 내 항목(수정). 자동·상대 것은 열리지 않음 | `AnniversaryListStoreTests` openNew, openEdit, openPast, partnerNotOpen, showMessage |
| SCR-ANNIV-02 삭제 | [기념일 삭제] → 확인 다이얼로그 "기념일을 삭제할까요?" / "[이름]이(가) 캘린더와 기념일 목록에서 사라져요."(D-161) [취소] [삭제](`danger-700`) | `AnniversaryEditStoreTests` deleteConfirm, deleteBody |
| FR-ANNIV-03 AC5, D-121 | 404 → 기기의 그 기념일을 지우고 닫은 뒤 공통 오류(목록 화면 위 40). 403 `NOT_AUTHOR` → 공통 오류, 다시 불러오기, 수정 화면 닫기 | `AnniversaryEditStoreTests` notFound, notAuthor / `AnniversaryRepositoryTests` notFoundDeletesLocal, notAuthorRefreshes |
| 공간별 안내 | 커플·개인 공간 안내 문구 (SCREENS 그대로) | `AnniversaryEditStoreTests` guide / Preview 기념일 추가 개인 공간 |
| SCR-ANNIV-02, D-74 | 앱바(닫기, "기념일 추가"/"기념일 수정", 저장), 날짜 시트(1950~2050, 4-2의 날짜 시트, 제목 "날짜"), 스낵바 위 40, 요청 중 덮개 | `AnniversaryEditStoreTests` dateRange / Preview 기념일 추가, 기념일 수정, 기념일 추가 개인 공간, 기념일 삭제 확인, 기념일 저장 못 함 (이름 없음) |

**5-2에서 하지 않는 것**: 저장 뒤 알림 권한 요청(FR-NOTI-01 AC1. iOS는 푸시가 없음, D-191), 기념일 알림·알림 목록에서 들어오기(단위 7), 목록 광고(단위 10).

**확인한 점**
- 삭제 문구는 보드(`AnniversaryEdit.dc.html`)에 "이"로 남아 있지만 SCREENS·D-161의 "이(가)"를 따른다 (Android와 같음).
- 안내 문구의 "당일 오전 9시에 … 알림이 가요"는 iOS에서는 상대 기기에만 해당하지만 문서가 iOS 화면을 Android와 같게 두므로 그대로 쓴다 (5-1 하단 안내와 같은 판단).
- 저장·삭제 성공 뒤 안내 문구는 문서에 없어서 보이지 않는다 (Android와 같음).
- 캘린더 기념일 카드는 문서대로 SCR-ANNIV-01로만 가고, SCR-ANNIV-02로 바로 가지 않는다.

## 읽을 곳

| 묶음 | 문서·파일 | 위치 |
| --- | --- | --- |
| 요구사항 | `../Docs/docs/PRD.md` | 6.4 FR-ANNIV(406~441행), FR-CAL-01 AC2·AC8, D-65·D-71·D-75·D-104~D-106·D-117·D-157, Q-15 |
| 화면 | `../Docs/docs/SCREENS.md` | SCR-CAL-01 "기념일 카드"·"날짜 표시"(115~125행), SCR-ANNIV-01(189~207행) |
| 보드·이미지 | `design/source/` | `Anniversaries*.dc.html`, `CalendarAnniversary.dc.html` / `design/screens/SCR-ANNIV-01*.png`, `SCR-CAL-01--anniversary.png` |
| API | `../Docs/docs/API.md` | 3.3 기념일(378~450행), "같은 날 순서", 1.1 "커서·`size` 공통 규칙" |
| 5-2 요구사항 | `../Docs/docs/PRD.md` | FR-ANNIV-03(423~430행), D-104·D-121·D-122·D-123·D-156·D-161 |
| 5-2 화면 | `../Docs/docs/SCREENS.md` / `design/source/AnniversaryEdit*.dc.html` | SCR-ANNIV-02(208~222행) / `design/screens/SCR-ANNIV-02*.png` |
| 5-2 API | `../Docs/docs/API.md` | 3.3 쓰기 경로(385~387행), `Anniversary`(394~405행), "쓰기 규칙"·"검사 순서"(429~452행) |
| 5-2 코드 | 고칠 곳 | `Domain/Anniversary/`(NewAnniversary·AnniversaryPatch·규칙), `AnniversaryAPI`·`AnniversaryStore`(id로 지우기)·`AnniversaryRepositoryImpl`, `FeatureAnniversary`(작성 Store·화면, 목록 효과), `FeatureMain/MainFlowView`(경로). 참고: 일정 작성 `FeatureCalendar/EventEdit*.swift` |
| 코드 | 고칠 곳 | `Domain/Anniversary/`(새), `DataRemote`·`DataLocal`·`DataRepository`, `FeatureAnniversary`(새 타깃), `FeatureCalendar`(카드·고리·막대), `FeatureMain/MainFlowView`(이동) |

## 서버 연동

| API | 개발 서버 | 확인 |
| --- | --- | --- |
| 기념일 6개 경로 | 배포됨 (Server 단위 4, Android 단위 5에서 사용) | 가짜 `URLProtocol` 테스트 + 맥에서 확인 |

## 결정

- 기기 저장: 달 기념일은 `anniversary_month`(날짜·서버 순서 위치), 다가오는·지난 목록은 위치를 키로 한 표에 첫 페이지부터 바꿔 저장하고 다음 커서·`totalCount`는 `anniversary_meta`에 둔다. 응답 순서를 그대로 지키려고 기기에서 다시 정렬하지 않는다 (Q-15, D-106).
- 달 기념일은 보이는 달 앞뒤 하루를 더 받는다 (Q-19). 처음 만난 날이 바뀌면(내 정보 구독) 캘린더는 그 달을, 기념일 목록은 첫 페이지부터 다시 받는다 (FR-ANNIV-02 AC3).
- 효과 전달 도우미 `StoreHolder`·`EffectRelay`를 FeatureCalendar에서 `CoreCommon`으로 옮겨 기념일 목록도 같은 방식으로 쌓인 화면 효과를 받는다.
- 추가 버튼·내 항목 누르기는 5-2에서 SCR-ANNIV-02로 잇는다 (지금은 반응 없음).
- (5-2) 쓰기 성공 뒤 리포지토리가 다가오는·지난 목록과 마지막으로 불러온 달을 다시 받는다 (Android `refreshAll`과 같음). 403 `NOT_AUTHOR`도 같은 다시 불러오기를 하고, 404는 캘린더·다가오는·지난 목록에서 그 `anniversaryId`를 지우고 `totalCount`를 줄인다.
- (5-2) 404·403이면 작성 화면을 닫고 문구를 기념일 목록(위 40)에 넘긴다. 그 밖의 실패(오프라인 등)는 작성 화면에 남아 안내한다.
- (5-2) 매년 반복 아이콘은 Docs에 아이콘 파일이 없어 보드(`AnniversaryEdit.dc.html`) 인라인 SVG를 `Repeat` 자산으로 옮겼다 (design-system "아이콘": 보드 인라인 SVG가 원본).
- (5-2) 날짜 시트 제목은 Android처럼 "날짜"(이름표 문구)를 쓴다. 시트 보드가 따로 없다.

## 다음 단계용 메모

- 5-2: `AnniversaryListIntent.tapAdd`·`tapItem`·`tapPastItem`이 비어 있다. `AnniversaryListEffect`에 열기 효과를 더하고 `MainFlowView.Route`에 작성·수정 경로를 더한다. 쓰기는 `runOnlineWrite` + `AnniversaryRepository`에 create·update·delete를 더하고, 성공 뒤 `refreshUpcoming`·`refreshPast`와 캘린더 달을 다시 받는다.
- 화면 값은 `DuriseoBoard.Anniversary`, 문구는 `FeatureAnniversary/Resources/Localizable.xcstrings`.

## 리뷰 기록

| 회차 | Critical | Major | 비고 |
| --- | --- | --- | --- |
| 1 (리드 diff 확인) | 0 | 0 | 보통 기능 단위. CI 초록불 뒤 리드가 문서 대조. 고친 것: 문서에 없는 접힘·펼침 읽기 문구를 넣지 않음, 없는 스타일 이름 수정 |
| 5-2 (리드 diff 확인) | 0 | 0 | 보통 기능 단위. 문구·필드·오류 처리를 SCREENS·API.md와 대조. CI 첫 회 초록불 |

## 남은 일

- 맥에서 확인(5-2): 작성·수정·삭제, 매년 반복 수정 뒤 등록일이 그대로인지(날짜 안 바꿈), 글자 수 표시, 삭제 확인, 상대가 지운 기념일 수정 시 안내
- 맥에서 확인: 캘린더 기념일 카드·고리·막대, 기념일 목록 5개 상태와 디자인 비교, 당겨서 새로고침, 스크롤 끝 다음 페이지
