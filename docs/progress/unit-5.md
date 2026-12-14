# 단위 5: 기념일

> 브랜치: `feat/5-anniversary` · PR: (5-1) · 상태: 5-1 구현 중 (CI 확인)
> 기준: PRD v0.24 (FR-ANNIV-01~04, FR-CAL-01 AC2·AC8, D-65, D-71, D-75, D-104~D-106, D-117, D-121~D-123, D-156, D-157, Q-15, Q-19), SCREENS.md SCR-CAL-01·SCR-ANNIV-01·02, API.md 3.3 기념일 6개 경로·"같은 날 순서"·"커서 정렬 키"

사용자 결정 (2026-12-14):

1. 단위 5를 둘로 나눈다: **5-1 기념일 읽기**(API·기기 저장, 캘린더 표시, SCR-ANNIV-01) → **5-2 직접 기념일 작성·수정·삭제**(SCR-ANNIV-02).

## 5-1 범위: 기념일 읽기

| ID | 내용 | 테스트 |
| --- | --- | --- |
| API `GET /anniversaries?from=&to=` | 캘린더용. 월 앞뒤 하루 여유(Q-19), 응답 순서 그대로 기기에 위치와 함께 저장, 그 달 범위를 지우고 넣기 | `AnniversaryAPITests` month / `AnniversaryRepositoryTests` month, replaceMonth |
| API `GET /anniversaries/upcoming` | 커서 페이지. 화면에 들어올 때 첫 페이지로 바꾸고 스크롤 끝에서 이어 붙임. 기기 저장(오프라인은 저장된 목록) | `AnniversaryRepositoryTests` upcomingFirstPage, upcomingNextPage, offline |
| API `GET /anniversaries/past` | `totalCount`로 "지난 기념일 N개", 0이면 행 숨김, 펼치면 목록(이어 붙임) | `AnniversaryRepositoryTests` past |
| FR-CAL-01 AC2, D-65, D-117, D-157 | 날짜 목록 맨 위 기념일 카드("기념일" 표시, 이름, 보조 줄 "자동 기념일"/"내가·상대가 만든 기념일"(+ " · 매년"), 자동은 그날의 D+N 알약, 직접은 사람 태그). 누르면 SCR-ANNIV-01 | `CalendarStoreTests` anniversaryFirst, anniversaryDay / `AnniversaryRulesTests` dayNumber |
| FR-CAL-01 AC8, D-65, D-118 | 기념일 있는 날 `brand-500` 고리 + 사람 색 점 최대 2개(고리 없으면 3개). 펼친 칸 기념일 막대(막대 2개 안에 기념일 먼저) | `CalendarStoreTests` ringAndDots / Preview 기념일 |
| FR-CAL-01 AC3·AC5 | 앱바 "함께한 지 D+N ›"·"기념일 ›" → SCR-ANNIV-01. 처음 만난 날을 바꾸면 보이는 달 기념일 다시 불러오기 | `CalendarStoreTests` openAnniversaries, startDateReloads |
| FR-ANNIV-01 AC1~AC3 | 함께한 날 카드 D+N(처음 만난 날 = D+1, 최소 D+1), 개인 공간 없음 | `AnniversaryListStoreTests` together, solo |
| FR-ANNIV-02 AC1~AC6 | 자동 기념일은 서버 값 그대로(이름·2월 29일), 누를 수 없음, 처음 만난 날이 바뀌면 다시 불러옴 | `AnniversaryListStoreTests` autoNotTappable, startDateReloads |
| FR-ANNIV-03 AC2 | 직접 기념일은 작성자 것만 › (누르면 SCR-ANNIV-02, 5-2에서 연결), 상대 것은 누를 수 없음 | `AnniversaryListStoreTests` onlyMine |
| FR-ANNIV-04 AC1, D-75 | 오늘~2050 가까운 순, D-N 배지(오늘 "D-day", 30일 이내 `brand-100`/`brand-700`), 매년은 해마다 한 줄 | `AnniversaryListStoreTests` badge |
| FR-ANNIV-04 AC2 | 개인 공간: 카드 없이 목록, 빈 화면 "아직 기념일이 없어요" + [기념일 추가] | `AnniversaryListStoreTests` soloEmpty / Preview |
| FR-ANNIV-04 AC3, D-71 | "지난 기념일 N개" 접힘·펼침, 최근 순, 연도 없는 날짜 블록, 내 것만 › | `AnniversaryListStoreTests` pastToggle / Preview |
| FR-ANNIV-04 AC4 | 커플 + 처음 만난 날 없음: 안내 카드 + [처음 만난 날 입력] → 처음 만난 날 시트(`PATCH /space`), 자동 기념일 없음 | `AnniversaryListStoreTests` noStartDate, saveStartDate |
| FR-ANNIV-04 AC5, Q-15, D-106 | 같은 날 순서는 서버 응답 순서 그대로(자동 일수 → 자동 주년 → 직접) | `AnniversaryRepositoryTests` keepsOrder |
| SCR-ANNIV-01 | 앱바(뒤로, "기념일", 추가 → 5-2), 하단 안내(커플·개인), 스낵바 위 40, 다시 불러오기(들어올 때·당겨서·앱으로 돌아올 때, 실패는 조용히) | Preview 커플, 개인 공간, 개인 빈 화면, 지난 펼침, 처음 만난 날 없음 |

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

-

## 다음 단계용 메모

-

## 리뷰 기록

| 회차 | Critical | Major | 비고 |
| --- | --- | --- | --- |

## 남은 일

- 5-2
