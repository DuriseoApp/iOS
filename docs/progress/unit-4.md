# 단위 4: 캘린더

> 브랜치: `feat/4-3-calendar-tutorial` · PR: 4-1 #7, 4-2 #8(머지), 4-3 #9 · 상태: 4-3 PR 완료
> 기준: PRD v0.24 (Docs main `780fa99`), SCREENS.md SCR-CAL-01~03(캔버스 버전 45), API.md 3.3 일정, 1.1, 5장, design-system(하단 탭, FAB, 스낵바)

사용자 결정 (2026-12-13):

1. 단위 4를 셋으로 나눈다: **4-1 캘린더 홈**(조회) → **4-2 일정 상세·작성·수정·내 알림** → **4-3 튜토리얼**.
2. 당겨서 새로고침(Q-16 기본값 유지)은 iOS 기본 `.refreshable` 모양. 디자인의 원판은 그리지 않는다 → Docs 후속(iOS 차이).
3. 휠("연도와 월" 시트, 4-2의 시간 선택)은 iOS 기본 `Picker(.wheel)`. 위아래 값 누르기(D-165)는 기본 동작으로 된다. 가운데 띠는 iOS 기본 → Docs 후속(iOS 차이).
4. 앱바의 알림 버튼은 그려 두고 누르면 아무 동작 없음. 안 읽음 점과 SCR-NOTI-01 이동은 단위 7.

## 4-1 범위: 캘린더 홈

| ID | 내용 | 테스트 |
| --- | --- | --- |
| FR-CAL-01 AC1 | 처음 열면 오늘이 속한 달, 오늘 선택 | `CalendarStoreTests` today |
| FR-CAL-01 AC2 (일정 부분), D-119, D-113 | 날짜를 누르면 그 날 목록. 종일(시작 날짜→id) → 시간 일정(카드 "HH:mm"→start→id). 시간 "19:30"/"종일". 선택한 날 제목 + "오늘" 배지 + 개수, 빈 안내 "아직 일정이 없어요" + "+ 이 날에 추가하기" | `CalendarStoreTests` selectDay, dayOrder / `EventDayRulesTests` order, timeLabel |
| FR-CAL-01 AC3, FR-ANNIV-01 AC1, D-116 | 커플 + 처음 만난 날: 앱바 "함께한 지 D+N ›"(1보다 작으면 D+1) | `CalendarStoreTests` dday, ddayMinimum |
| FR-CAL-01 AC5 | 개인 공간 앱바: 내 아바타, "나의 캘린더", "기념일 ›" (이동은 단위 5) | `CalendarStoreTests` soloAppBar |
| FR-COUPLE-04 AC2 | 커플 + 처음 만난 날 없음: "처음 만난 날 입력하기 ›" → 처음 만난 날 시트 → `PATCH /space` | `CalendarStoreTests` startDatePrompt, saveStartDate, saveStartDateOffline |
| FR-CAL-01 AC6, D-166, D-167 | 1950-01 ~ 2050-12만. 이전·다음 달, 옆으로 쓸기, 월 제목 → "연도와 월" 시트(iOS 휠). 선택한 날은 새 달의 같은 날(없으면 말일) | `MonthRulesTests` bounds, keepDay / `CalendarStoreTests` nextMonth, monthPicker |
| FR-CAL-01 AC7, NFR-SYNC-02, Q-16, Q-19 | 들어올 때·달을 넘길 때 `GET /events`(보이는 달 앞뒤 하루 여유). 기기 저장소 먼저, 실패·오프라인은 조용히. 당겨서 새로고침(`.refreshable`) | `CalendarStoreTests` refreshOnAppear, refreshOnMonthChange, refreshSilent / `EventRepositoryTests` replaceRange, offline |
| FR-CAL-01 AC8, D-118 | 날짜 칸 사람 색 점: 종일 → 시간 순으로 서로 다른 색 최대 3개 (기념일 고리는 단위 5) | `EventDayRulesTests` dots |
| FR-CAL-02 AC5 | 여러 날 일정은 걸친 모든 날(기기 시간대)에 보이고, 시간 일정은 걸친 날마다 시작 시각 | `EventDayRulesTests` multiDay |
| FR-CAL-04 AC1·AC6 | 일정 색은 대상의 사람 색(나·상대·함께), 사람 태그 글자와 함께 | `EventDayRulesTests` person |
| D-163, D-171, D-172 | 위아래로 쓸어 펼치기·접기(칸 52↔88, 원 34↔26, 숫자 15 고정), 펼친 칸 일정 막대(좌우 2 안쪽). 접근성 동작 "달력 크게 보기"·"달력 작게 보기" | Preview 펼친 상태 |
| D-175 | 날짜 칸 낭독 "일정 N개", FAB 라벨 "일정 추가" | Preview |
| API `GET /events?from=&to=` | `{items: Event[]}`. 종일 `YYYY-MM-DD`, 시간 일정 UTC 일시. 범위에 걸친 행을 지우고 새로 넣기(한 번에) | `EventAPITests` list, decodeAllDay, decodeTimed |
| SCR-CAL-01 | 앱바(커플·개인), 알림 버튼(동작 없음), 전체 메뉴 버튼(→ 전체 메뉴, `MainView` 임시 버튼 삭제), 월 제목·이전·다음, 요일 행(일요일 `danger-600`), 달력, 손잡이, 날짜 목록, FAB(바닥 100, 스낵바 있으면 161), 스낵바(바닥 96) | Preview: 기본, 펼친 상태, 개인 공간, 처음 만난 날 없음, 빈 날, 연도와 월 시트, 스낵바 |

**4-1에서 하지 않는 것**

| 무엇 | 단위 |
| --- | --- |
| FAB·"이 날에 추가하기"·날짜 칸 두 번 누르기(D-173)로 SCR-CAL-03 열기, 일정 카드 → SCR-CAL-02 | 4-2 (4-1은 버튼만 두고 동작 없음) |
| 튜토리얼 (FR-CAL-06) | 4-3 |
| 기념일 카드·고리·막대, "함께한 지 D+N ›"·"기념일 ›" 이동 | 5 |
| 알림 버튼 점·이동 | 7 |

## 4-2 범위: 일정 상세·작성·수정·내 알림

| ID | 내용 | 테스트 |
| --- | --- | --- |
| FR-CAL-02 AC1 | 제목·시작·종료 → `POST /events`. 제목은 앞뒤 공백을 지운 값(D-89). 시작 행·종료 행 따로, 종료 날짜로 여러 날 | `EventEditStoreTests` create, trimTitle |
| FR-CAL-02 AC2 | 하루 종일: 날짜만(`YYYY-MM-DD`), 행의 시간이 사라짐. 켰다 끄면 마지막 시간으로 | `EventEditStoreTests` allDay, allDayRestoresTime |
| FR-CAL-02 AC3 | 종료 < 시작이면 저장 안 함, 종료 칩 `danger-600` + "종료는 시작보다 뒤여야 해요." (같으면 저장) | `EventEditStoreTests` endBeforeStart, endEqualsStart |
| FR-CAL-02 AC4, D-34, D-107 | 대상 [나 \| 함께](기본 나), 개인 공간은 대상 선택 없음, 일정 메모, 내 알림(기본 없음, 하루 종일을 바꾸면 없음으로) | `EventEditStoreTests` targetDefault, together, solo, reminderResetOnAllDay |
| FR-CAL-02 AC6, D-108, D-120 | 알림을 골랐으면 `POST` 뒤 `PUT …/reminder`. 알림만 실패하면 일정은 두고 닫은 뒤 공통 오류. 수정도 같음 | `EventEditStoreTests` createWithReminder, reminderFails, editReminder |
| FR-CAL-02 AC7, NFR-LIMIT-01 | 제목이 비면 [저장] 비활성, 제목 50자·메모 1,000자(코드 포인트)에서 더 안 들어감 | `EventRulesTests` limit / `EventEditStoreTests` emptyTitle |
| FR-CAL-02 AC8, D-114, Q-17 | 새 일정 날짜는 선택한 날, 시간은 다음 정시부터 1시간. 다음 정시가 다음 날이면 23:00, 종료가 넘으면 23:59 | `EventRulesTests` defaultTime, lateNight |
| FR-CAL-02 AC9, D-173 | 이번 달 날짜 칸 두 번 누르기 → 그 날로 "새로 추가"(첫 누름은 바로 선택). 접근성 동작 "새로 추가". FAB·"이 날에 추가하기"도 같은 화면 | `CalendarStoreTests` doubleTap, fab |
| FR-NOTI-04 (앱 부분) | 커플 새 일정만 "상대에게 알림 보내기"(기본 켜짐) → `notifyPartner`. 개인 공간·수정에는 없음 | `EventEditStoreTests` notifyPartner |
| FR-CAL-03 AC1~AC5, D-52, D-77 | 수정·삭제는 작성자, '함께'면 둘 다. 대상은 작성자만 바꿈(상대는 읽기 전용 "누구의 일정 · 함께" + 안내). 상대가 만든 '나' 일정은 수정·삭제 없음 + 안내. 작성자 닉네임 | `EventDetailStoreTests` permissions, author / `EventRulesTests` canEdit / `EventEditStoreTests` partnerEdit |
| FR-CAL-03 AC6, D-109 | [일정 삭제] → "일정을 삭제할까요?", 본문 커플·개인 공간 따로 → `DELETE /events/{id}` | `EventDetailStoreTests` delete, deleteSolo, cancel |
| FR-CAL-03 AC7, D-111, D-121 | 404면 기기에서 지우고 닫은 뒤 공통 오류(수정 화면이면 상세까지 닫음), 403 `NOT_AUTHOR`면 공통 오류 + 다시 읽기(수정 화면은 상세로) | `EventDetailStoreTests` notFound, notAuthor / `EventEditStoreTests` notFound, notAuthor / `EventRepositoryTests` notFoundDeletes |
| FR-CAL-05 AC1~AC3·AC5, D-90 | 상세의 내 알림: 시간 일정 없음·정시·10분 전·1시간 전·1일 전, 종일 없음·당일 오전 9시·1일 전 오전 9시. `PUT`/`DELETE …/reminder`. 내 설정만 보임 | `EventDetailStoreTests` setReminder, clearReminder |
| FR-CAL-05 AC4 | 하루 종일을 바꿔 저장하면 응답 `reminder: null` → 없음 | `EventRepositoryTests` allDayChangeClearsReminder |
| D-64, D-113 | 상세 일시: 시작 줄·종료 줄, "10월 17일 (토) 오후 7:30", 종일은 날짜만. 작성 화면 시간 칩 "오후 7:30" | `EventFormatTests` |
| NFR-OFF-02, D-88 | 쓰기는 온라인에서만("인터넷 연결이 필요해요"), 그 밖은 공통 오류. 요청 중 덮개(D-115). 스낵바 위에서 40 | 각 Store 테스트 offline |
| API | `POST /events`, `GET·PATCH·DELETE /events/{id}`, `PUT·DELETE /events/{id}/reminder`. 시간은 UTC 초 단위 `Z` | `EventAPITests` create, patch(바뀐 필드만, `note: null`), delete, reminder |
| SCR-CAL-02 | 기본, 상대 일정, 여러 날, 개인 공간, 삭제 다이얼로그(커플·개인) | Preview |
| SCR-CAL-03 | 커플, 개인 공간, 하루 종일, 수정, 상대의 함께 일정 수정, 오류, 요청 중, 날짜 시트, 시간 시트(iOS 기본 휠), 내 알림 시트 | Preview |

**4-2에서 하지 않는 것**: "색상 변경" 링크는 우리 색상(SCR-SET-03)으로 가지만 전체 메뉴 흐름 안에 있어서, 4-2에서는 우리 색상 화면을 같은 방식으로 띄운다. 알림 목록에서 들어오기는 단위 7.

## 4-3 범위: 캘린더 튜토리얼

| ID | 내용 | 테스트 |
| --- | --- | --- |
| FR-CAL-06 AC1 | 이 기기에서 처음이면 캘린더 탭이 보이고 위를 덮은 것(전체 메뉴, 일정 화면, 연결 완료 시트, 캘린더 시트)이 없을 때 1단계부터 | `CalendarTutorialTests` firstTime, blocked, waitsForSheet |
| FR-CAL-06 AC2, D-168 | 5단계: ① 요일 행 + 달력 ② FAB ③ "함께한 지 D+N ›"(없으면 "처음 만난 날 입력하기 ›", 개인 공간 "기념일 ›") ④ 메모 탭 아이콘·이름 ⑤ 전체 메뉴 버튼. `scrim` 덮개에 구멍(둘레 8, 모서리 대상 모양), 말풍선(진행 "1/5", [건너뛰기], 문구) | `CalendarTutorialTests` steps, soloText / Preview 1~5단계 |
| FR-CAL-06 AC3 | 아무 곳이나 누르면 다음, 5단계에서 닫힘. 구멍 안을 눌러도 기능은 실행 안 됨. [건너뛰기]는 닫기(iOS는 뒤로 가기 버튼 없음) | `CalendarTutorialTests` next, skip |
| FR-CAL-06 AC4·AC5 | 처음 뜰 때 기기에 저장(UserDefaults, 로그아웃·탈퇴·앱 초기화로 지우지 않음), 서버 없음 | `CalendarTutorialTests` once / `TutorialStoreTests` |
| (단위 8 준비) FR-SET-02 AC5, D-169 | "튜토리얼 다시 보기"가 부를 `CalendarIntent.showTutorial`(저장 여부와 상관없이 1단계부터). 메뉴 행은 단위 8 | `CalendarTutorialTests` replay |

## 읽을 곳

| 묶음 | 문서·파일 | 위치 |
| --- | --- | --- |
| 공통 | `../Docs/docs/PRD.md` | 6.3 FR-CAL-01, D-112·D-113·D-116·D-118·D-119·D-163·D-166·D-167·D-171·D-172·D-175, Q-16·Q-17·Q-19 |
| 화면 | `../Docs/docs/SCREENS.md` | "SCR-CAL-01 캘린더 홈" (89~136행), 공통 표(하단 탭, FAB, 스낵바) |
| 화면 | 보드·이미지 | `design/source/Calendar.dc.html`, `CalendarExpanded`, `CalendarSolo`, `CalendarNoStartDate`, `CalendarMonthPicker`, `CalendarSnackbar` / `design/screens/SCR-CAL-01*.png` |
| 화면 | `../Docs/design/design-system.md` | 하단 탭(134~), 스낵바(155~), FAB |
| API | `../Docs/docs/API.md` | 3.3 일정 표, `Event`, 조회 규칙 |
| 4-2 화면 | `../Docs/docs/SCREENS.md` | "SCR-CAL-02 일정 상세", "SCR-CAL-03 일정 작성·수정" (137~186행), 공통 표(요청 중, 스낵바) |
| 4-2 보드 | 보드·이미지 | `EventDetail*.dc.html`, `AddEvent*.dc.html`(Memo·_v1 제외) / `design/screens/SCR-CAL-02*.png`, `SCR-CAL-03*.png` |
| 4-2 디자인 | `../Docs/design/design-system.md` | 날짜·시각 표기(116~), 다이얼로그(283~), 일정 날짜 시트(479~), 시간 휠(491~), 로딩(525~), 일정 상세 제목(567~) |
| 4-2 API | `../Docs/docs/API.md` | 3.3 일정: 쓰기 규칙, 검사 순서, 알림 option, 저장 순서 |
| 4-3 | 문서·보드 | PRD FR-CAL-06, D-168·D-169 / SCREENS SCR-CAL-01 "튜토리얼"(99~106행) / design-system "튜토리얼 (코치 마크)"(551~) / `CalendarTutorial*.dc.html`, `SCR-CAL-01--tutorial-1~5.png` |
| 코드 | 고칠 곳 | `FeatureCalendar/`, `FeatureMain/MainView.swift`(임시 버튼), `DataLocal/DuriseoDatabase.swift`(events 테이블), `DataRemote`, `DataRepository`, `Domain` |

## 서버 연동

| API | 개발 서버 배포 여부 | 확인 |
| --- | --- | --- |
| `GET /events` | 배포됨 (Server 단위 3) | 가짜 `URLProtocol` 테스트 + 맥에서 Android로 만든 일정이 보이는지 |

## 결정

- (4-1) 날짜 목록 끌기: 접힌 상태의 목록은 iOS 기본 `.refreshable`이라 당기면 새로고침이다(D-163의 "목록을 맨 위에서 끌어 펼치기"는 달력·손잡이·날짜 제목 끌기로 한다). 펼친 상태의 목록은 스크롤하지 않고(`scrollDisabled`) 위아래 끌기가 접기·펼치기다 → "목록이 스크롤되기 전에 먼저 접는다"를 지킨다. iOS 17에는 스크롤과 끌기를 이어 주는 API가 없어서다. Docs 후속에 올렸다.
- (4-1) 펼친 칸의 위 줄 색: 보드 `#F1EEF4`는 토큰에 없어 가장 가까운 `line-100`을 쓴다.
- (4-1) 화면에 들어온 것으로 보는 때: 처음 나타날 때, 캘린더 탭으로 돌아올 때, 전체 메뉴를 닫을 때, 앱으로 돌아올 때(Q-27).

- (4-2) 시간 시트는 iOS 기본 `DatePicker(.wheel, .hourAndMinute)`(한국어 지역 고정)로 오전·오후·시·분 휠을 그린다. 분은 1분 단위.
- (4-2) 스위치(하루 종일, 상대에게 알림 보내기)는 iOS 기본 `Toggle`(색 `brand-500`). 보드는 52×32 직접 그림이지만 iOS 기본 크기 51×31과 거의 같다.
- (4-2) 날짜 칸 두 번 누르기 간격: UIKit은 기본값을 내주지 않아 Android `ViewConfiguration` 기본 300ms와 맞췄다(`DuriseoBoard.EventEdit.doubleTapInterval`).
- (4-2) 일정 상세는 들어올 때 `GET /events/{id}`로 다시 읽는다. 404면 닫고 공통 오류, 그 밖의 실패(오프라인 포함)는 조용히 기기 값을 보여 준다(D-112와 같은 읽기 규칙).
- (4-2) 위 화면이 닫히며 남긴 안내(알림 설정 실패, 404·403)는 드러난 화면이 보여 준다: 일정 상세면 위에서 40, 캘린더 홈이면 하단 탭 위.
- (4-2) 쌓인 화면의 효과는 `.task` 대신 화면과 같은 수명의 `EffectRelay`가 받는다. `.task` 구독은 위에 화면이 쌓일 때 끊기고 AsyncStream이 끝나 돌아와도 다시 받을 수 없다.

- (4-3) 튜토리얼은 캘린더가 보이고(`MainView`의 `isCalendarVisible`: 캘린더 탭 + 전체 메뉴·일정 화면·연결 완료 시트가 없음) 캘린더 시트가 없을 때 띄운다. 가려지면 단계는 두고 그리지만 않는다(Android와 같음).
- (4-3) 구멍 위치는 `coachMarkTarget(_:)`(anchor preference)으로 재고, `MainView`의 `overlayPreferenceValue`가 하단 탭까지 덮어 그린다. 3단계 구멍은 앱바 링크 줄("함께한 지 D+N ›")만 감싼다.
- (4-3) iOS에는 뒤로 가기 버튼이 없어 [건너뛰기]만 닫는다. 화면 낭독기는 설명 문구를 두 번 누르면 다음 단계(새 문구 없음).

## 다음 단계용 메모

- (4-1) Domain `Event/`: `Event`(API 모양 그대로 Codable, `EventTiming`), `ReminderOption`, `EventTarget`, `EventRepository`(`observeMonth`·`refreshMonth`), `CalendarMonth`(범위·`gridDays`·`day(keeping:)`), `EventRules`(대상·걸친 날·정렬·점), `LocalDate.adding(days:)`·`weekday`.
- (4-1) Data: `EventAPI`(`GET /events`), `EventStore`(GRDB `event` 테이블: id, startDay, endDay(종일은 날짜, 시간 일정은 UTC 날짜), payload JSON), `EventRepositoryImpl`(요청은 앞뒤 하루 여유, 지우는 범위는 그 달). 4-2에서 쓰기 API를 더할 때 성공 응답을 `EventStore`에 넣는 함수(upsert·delete)를 더한다.
- (4-1) Feature: `CalendarStore`/`CalendarScreen`/`CalendarViews`(`CalendarView`, `CalendarOverlays`, `CalendarDependencies`). 시트·덮개는 `MainView`가 하단 탭 위에 `CalendarOverlays`로 그린다. 4-2에서 `CalendarEffect`에 일정 열기·새로 추가를 더하고 `tapAdd`·`tapEvent`·날짜 칸 두 번 누르기(D-173)를 잇는다. 탭 이동은 `FeatureMain`에서 한다.
- (4-2) Domain: `NewEvent`, `EventPatch`(`NoteChange`), `EventRepository`에 `observeEvent`·`refreshEvent`·`create`·`update`·`delete`·`setReminder`, `EventRules`(제목·메모 길이, 종료 검사, 권한, 기본 시각). Data: `EventAPI` 쓰기 6개, `EventStore.upsert`·`delete`·`observe(id:)`, 리포지토리가 404면 기기에서 지우고 403 `NOT_AUTHOR`(수정·삭제)면 다시 읽는다.
- (4-2) Feature: `EventDetailStore`/`EventDetailScreen`, `EventEditStore`/`EventEditScreen`(`TimeWheelSheet`, `ReminderChips`, `FlowLayout`), `EventFormat`. 이동은 `FeatureMain/MainFlowView`(NavigationStack: 상세·새로 추가·수정·우리 색상). 처음 만난 날 시트는 `StartDatePickerSheet(kind: .eventDate(title:))`로 일정 날짜 시트도 그린다.
- (4-3) `TutorialRepository`(Domain) / `TutorialStore`(DataLocal, UserDefaults `duriseo.calendarTutorialShown`). `CalendarIntent.showTutorial`은 단위 8의 "튜토리얼 다시 보기"가 부른다(전체 메뉴를 닫고 캘린더가 보이면 1단계부터). 공용 `DuriseoCoachMark`(CoreDesignSystem), 하단 탭 칸 대상 이름은 `DuriseoBottomNav.coachMarkID(_:)`.
- (4-1) 보드 수치는 `DuriseoBoard.CalendarHome`, 글자 스타일은 `calendarTitle` 등(`DuriseoBoardStyles.swift` 끝).

## 리뷰 기록

| 회차 | Critical | Major | 비고 |
| --- | --- | --- | --- |

## 남은 일

- 단위 8: 전체 메뉴 "튜토리얼 다시 보기" 행 → `CalendarIntent.showTutorial`
- 일정 알림 푸시에서 들어오기(FR-NOTI-03)는 iOS에 없다(D-191). 알림 목록에서 들어오기는 단위 7
