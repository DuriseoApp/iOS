# 단위 7: 알림 목록

> 브랜치: `feat/7-notifications` · PR: #14 · 상태: PR 완료 (#14)
> 기준: PRD v0.24, SCREENS.md(캔버스 버전 53), API.md 3.5

iOS는 푸시가 없다(D-191). 그래서 알림 권한(FR-NOTI-01), 알림 설정 화면(SCR-SET-02), 푸시를 눌렀을 때(FR-NOTI-03 푸시 진입), 동기화 데이터 메시지(NFR-SYNC-01)는 만들지 않는다. 알림 목록(FR-NOTI-05)과 캘린더 앱바의 안 읽음 점은 만든다.

## 범위

| ID | 내용 | 테스트 |
| --- | --- | --- |
| API `GET /notifications?cursor=&size=` | 최근 30일, 최신순 `{id, type, title, body, targetType, targetId, read, createdAt}`. 응답 순서 그대로 위치와 함께 기기에 저장. 첫 페이지는 바꿔 넣고 다음 페이지는 이어 붙인다 | `NotificationAPITests` list / `NotificationRepositoryTests` firstPage, nextPage, offline |
| API `GET /notifications/unread-count` | `{count}`. 캘린더 알림 버튼 점 | `NotificationAPITests` unreadCount / `NotificationRepositoryTests` unreadOnline |
| API `PUT /notifications/{id}/read` | 204. 기기 먼저 읽음으로 바꾸고 뒤에서 보낸다. 실패·오프라인은 조용히 (D-127) | `NotificationAPITests` read / `NotificationRepositoryTests` markReadLocalFirst, markReadOffline |
| FR-NOTI-05 AC2·AC7, D-141 | 기기에 저장된 30일 지난 알림은 지운다. 안 읽음 점은 온라인이면 서버 개수, 오프라인(받지 못함)이면 기기에 저장된 30일 안의 안 읽은 개수 | `NotificationRepositoryTests` prunesOld, unreadOffline |
| FR-CAL-01 AC4, SCR-CAL-01 알림 버튼 | 안 읽은 알림이 있으면 점, 누르면 SCR-NOTI-01 (4-1에서 그려 두고 반응 없던 버튼). 접근성 "알림"(안 읽음이면 "알림, 안 읽은 알림 있음") | `CalendarNotificationTests` dot, openNotifications |
| Q-27 | 캘린더가 보일 때·앱으로 돌아올 때 안 읽은 개수를 다시 받는다. 알림 목록이 닫혀 캘린더가 드러날 때도 | `CalendarNotificationTests` refreshesCount |
| SCR-NOTI-01, FR-NOTI-05 AC2 | 앱바(뒤로, "알림"), 안내 "최근 30일 알림이에요. 누르면 관련 화면으로 가요."(D-157), 항목: 종류 아이콘(44 원), 제목, 본문, "종류 이름 · 받은 시각", 안 읽음은 `brand-50` 줄 + 굵은 제목 + 점. 빈 화면 "최근 30일 동안 받은 알림이 없어요". 스낵바 위 40 | `NotificationListStoreTests` list, empty, back / Preview 알림 목록, 알림 모두 읽음, 알림 없음, 알림 상대 탈퇴 / 캘린더 Preview "캘린더 안 읽은 알림" |
| D-157 종류 이름 | 일정 알림·상대 일정 추가·상대 메모 추가(`PARTNER_CREATED`는 대상 종류로 가림)·메모 고정·기념일·연결·연결 해제. 아이콘은 보드 `Notifications.dc.html` TYPE 표(종·달력·메모·핀·링크·사람) | `NotificationRulesTests` kind / `NotificationListStoreTests` kindNames |
| NFR-TIME-02 | 받은 시각은 `DuriseoDateText.relative` (6-1) | `NotificationListStoreTests` timeText |
| FR-NOTI-05 AC3·AC6, D-127 | 누르면 기기 목록을 먼저 읽음으로 바꾸고(덮개 없음) 관련 화면으로: 일정 알림·상대 일정 추가 → SCR-CAL-02, 상대 메모 추가·메모 고정 → SCR-MEMO-03, 기념일 → SCR-ANNIV-01, 연결·해제 → SCR-SET-01(전체 메뉴, D-85) | `NotificationListStoreTests` markReadThenOpen, destinations, opensDetail / `NotificationRulesTests` destinations |
| FR-NOTI-05 AC5, D-43 | 일정·메모 알림은 온라인이면 대상 단건(`GET /events/{id}`, `GET /memos/{id}`)을 먼저 받아 404면 "삭제된 일정이에요"·"삭제된 메모예요"를 보이고 목록에 머문다. 오프라인이면 확인 없이 이동 (Android와 같음) | `NotificationListStoreTests` eventDeleted, memoDeleted, offlineOpens |
| SCR-NOTI-01 불러오기 | 들어올 때·당겨서·앱으로 돌아올 때 첫 페이지(실패·오프라인은 조용히 저장된 목록), 스크롤 끝에서 다음 페이지 | `NotificationListStoreTests` list, loadMore |

**하지 않는 것**: 푸시·알림 권한·알림 설정(SCR-SET-02)·동기화 메시지(D-191). 전체 메뉴의 알림 설정 항목은 이미 숨겨져 있다(단위 3).

**확인한 점**
- 캘린더 알림 버튼의 안 읽음 접근성 문구 "알림, 안 읽은 알림 있음"과 점 모양(지름 8, 위 11·오른쪽 12, `surface-0` 테두리 2)은 design-system "안 읽음 점"에 있다 (구현 중 찾음, Android와 같음).
- 보드 TYPE 표에서 연결·해제 알림의 링크는 `ConnectionInfo.dc.html`이지만 SCREENS·API.md의 이동은 설정(SCR-SET-01, D-85)이라 문서를 따른다 (Android와 같음).
- 보드 예시의 시각("방금", "오후 1:00")은 예시다. 받은 시각 표기는 SCREENS 공통 "날짜·시각 표기"(D-129)를 따른다.

## 읽을 곳

| 묶음 | 문서·파일 | 위치 |
| --- | --- | --- |
| 요구사항 | `../Docs/docs/PRD.md` | FR-NOTI-05(507~516행), D-39·D-43·D-85·D-127·D-141·D-157·D-191, Q-27 |
| 화면 | `../Docs/docs/SCREENS.md` | 공통 "알림 목록"(36행)·"날짜·시각 표기"(40행)·"요청 중"(48행), SCR-CAL-01 알림 버튼(113행), SCR-NOTI-01(383~400행) |
| 보드·이미지 | `../Docs/design/source/` | `Notifications.dc.html`(TYPE 표, 줄 모양), `NotificationsRead`·`NotificationsEmpty`·`NotificationsWithdrawn` / `design/screens/SCR-NOTI-01*.png` |
| API | `../Docs/docs/API.md` | 3.5 알림(526~541행), 3.3 커서 정렬 키(473~475행) |
| 코드 | 고칠 곳 | `Domain/Notification/`(새로), `DataRemote/Notification`, `DataLocal/Notification`(GRDB `v6-notification`), `DataRepository/Notification`, `FeatureNotification`(목록), `FeatureCalendar`(알림 버튼 점·효과), `FeatureMain/MainFlowView`(경로, 메뉴 열기), `App/AppContainer`. 참고: 메모 목록 저장(`MemoStore`)·상세 열기(`MemoRepository.refreshDetail`, `EventRepository.refreshEvent`) |

## 서버 연동

| API | 개발 서버 배포 여부 | 확인 |
| --- | --- | --- |
| `/notifications`, `/notifications/unread-count`, `/notifications/{id}/read` | 배포됨 (Server 단위 6, Android 단위 7에서 사용) | 맥에서 확인 |

## 결정

- 기기 저장: `notification_list`(위치·id·만든 시각·읽음·payload)와 `notification_meta`(다음 커서, 서버가 알려준 안 읽은 개수)를 둔다 (GRDB `v6-notification`). 응답 순서 그대로, 다시 정렬하지 않는다.
- 30일 경계(`created_at > now − 30일`, D-141)는 기기 목록·기기 개수 조회에서 거르고, 첫 페이지·개수를 받을 때 30일 지난 행을 지운다.
- 안 읽은 개수: 받은 서버 값을 저장해 쓰고, 오프라인이거나 받지 못하면 저장 값을 지워 기기에 저장된 30일 안의 안 읽은 개수를 쓴다. 기기에서 읽음으로 바꾸면 저장된 서버 값도 하나 줄여 점이 바로 맞는다.
- 누르면 읽음 처리를 뒤에서 시작하고(기기 먼저) 바로 갈 곳을 정한다. 일정·메모는 온라인이면 `refreshEvent`·`refreshDetail`로 대상을 받아 404면 지워진 대상 안내, 그 밖의 결과는 이동 (Android `NotificationTapHandler`와 같음). 확인 중에는 다시 누르지 못하게만 막고 덮개는 없다 (D-127).
- 관련 화면은 알림 목록 위에 쌓는다. 설정(SCR-SET-01)은 전체 메뉴(`openMenu`)를 연다.
- 알림 목록을 다시 받을 때 안 읽은 개수도 같이 받는다. 목록이 닫혀 캘린더가 보이면 캘린더가 다시 받는다 (Q-27).

## 다음 단계용 메모

- 푸시를 넣게 되면(Q-28) 푸시를 눌렀을 때도 `NotificationRepository.markRead`와 `NotificationRules.destination`을 쓰고, 동기화 신호 `NOTIFICATION`이 오면 `refreshUnreadCount`와 (목록이 열려 있으면) `refresh`를 부른다 (D-141).

## 리뷰 기록

| 회차 | Critical | Major | 비고 |
| --- | --- | --- | --- |
| 1 (리드 diff 확인) | 0 | 0 | 보통 기능 단위. 문구·점 모양·이동 표를 SCREENS·design-system·API.md와 대조. 첫 CI는 GitHub macOS 실행기 부족으로 시작 못 하고 취소돼 다시 돌림, 두 번째 초록불 (FeatureNotificationTests 12개) |

## 남은 일

- 맥에서 확인: 캘린더 알림 버튼 점(상대가 일정·메모를 쓴 뒤 앱으로 돌아올 때), 알림 목록 모양·당겨서 새로고침, 종류별 이동(일정·메모·기념일·전체 메뉴), 지워진 일정·메모 알림 안내, 오프라인에서 누르기
- 알림 목록을 디자인 이미지와 비교하기
