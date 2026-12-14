# 단위 5: 기념일

> 브랜치: `feat/5-anniversary` · PR: #10 (5-1) · 상태: 5-1 PR 완료 (#10)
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

## 읽을 곳

| 묶음 | 문서·파일 | 위치 |
| --- | --- | --- |
| 요구사항 | `../Docs/docs/PRD.md` | 6.4 FR-ANNIV(406~441행), FR-CAL-01 AC2·AC8, D-65·D-71·D-75·D-104~D-106·D-117·D-157, Q-15 |
| 화면 | `../Docs/docs/SCREENS.md` | SCR-CAL-01 "기념일 카드"·"날짜 표시"(115~125행), SCR-ANNIV-01(189~207행) |
| 보드·이미지 | `design/source/` | `Anniversaries*.dc.html`, `CalendarAnniversary.dc.html` / `design/screens/SCR-ANNIV-01*.png`, `SCR-CAL-01--anniversary.png` |
| API | `../Docs/docs/API.md` | 3.3 기념일(378~450행), "같은 날 순서", 1.1 "커서·`size` 공통 규칙" |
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

## 다음 단계용 메모

- 5-2: `AnniversaryListIntent.tapAdd`·`tapItem`·`tapPastItem`이 비어 있다. `AnniversaryListEffect`에 열기 효과를 더하고 `MainFlowView.Route`에 작성·수정 경로를 더한다. 쓰기는 `runOnlineWrite` + `AnniversaryRepository`에 create·update·delete를 더하고, 성공 뒤 `refreshUpcoming`·`refreshPast`와 캘린더 달을 다시 받는다.
- 화면 값은 `DuriseoBoard.Anniversary`, 문구는 `FeatureAnniversary/Resources/Localizable.xcstrings`.

## 리뷰 기록

| 회차 | Critical | Major | 비고 |
| --- | --- | --- | --- |
| 1 (리드 diff 확인) | 0 | 0 | 보통 기능 단위. CI 초록불 뒤 리드가 문서 대조. 고친 것: 문서에 없는 접힘·펼침 읽기 문구를 넣지 않음, 없는 스타일 이름 수정 |

## 남은 일

- 5-2 직접 기념일 작성·수정·삭제 (SCR-ANNIV-02)
- 맥에서 확인: 캘린더 기념일 카드·고리·막대, 기념일 목록 5개 상태와 디자인 비교, 당겨서 새로고침, 스크롤 끝 다음 페이지
