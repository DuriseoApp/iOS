# 단위 6: 메모

> 브랜치: `feat/6-memo-list`(6-1) · PR: (6-1) · 상태: 6-1 구현 중 (CI 확인)
> 기준: PRD v0.24, SCREENS.md(캔버스 버전 53), API.md 3.3·3.4

사용자 결정(2026-12-20): 단위 6을 둘로 나눈다. **6-1** 메모 목록·고정 메모 전체·고정·즐겨찾기, **6-2** 메모 상세·작성·수정·삭제. 목록 광고 카드(메모 5개마다)는 단위 10에서 넣는다.

## 6-1 범위: 메모 목록, 고정, 즐겨찾기

| ID | 내용 | 테스트 |
| --- | --- | --- |
| API `GET /memos?view=&cursor=&size=` | `view` = `newest`·`oldest`·`favorites`. `{items, nextCursor, totalCount, favoriteCount}`. 보기별로 응답 순서를 위치와 함께 기기에 저장하고 다시 정렬하지 않는다(3.4 "앱 동작"). 첫 페이지는 바꿔 넣고 다음 페이지는 이어 붙인다 | `MemoAPITests` list / `MemoRepositoryTests` firstPage, nextPage, perView, offline |
| API `GET /memos/pinned` | `{items}` 최근 고정순. 기기에 저장 | `MemoAPITests` pinned / `MemoRepositoryTests` pinned |
| API `PUT`·`DELETE /memos/{id}/pin`, `…/favorite` | 204. 온라인에서만. 성공하면 지금 보기의 첫 페이지와 `/memos/pinned`를 다시 받는다(3.4). 404면 기기에서 그 메모를 지운다(D-121) | `MemoAPITests` pin, favorite / `MemoRepositoryTests` pinRefreshes, favoriteRefreshes, notFoundDeletesLocal |
| FR-MEMO-01 AC1·AC2, D-130 | 고정되지 않은 메모를 최신순. 보기 칩 [최신순 \| 오래된순 \| ★ 즐겨찾기 N]. 고른 칩은 `ink-900` 채움 | `MemoListStoreTests` newestFirst, changeView |
| FR-MEMO-01 AC3, D-57, D-131 | 항목: 제목(없으면 본문 첫 줄, 50자 넘으면 49자 + "…"), 사람 색 점 + 작성자 닉네임, 작성일 | `MemoRulesTests` previewTitle / `MemoListStoreTests` authorName |
| NFR-TIME-02, D-129 | 작성일 표기: 오늘 "오늘 오전 9:12", 어제 "어제", 올해 "M월 d일", 다른 해 "yyyy년 M월 d일" (기기 시간대) | `MemoDateFormatTests` today, yesterday, thisYear, otherYear |
| FR-MEMO-05 AC2·AC3 | 고정 3개 이하는 모두, 4개 이상이면 최근 고정 3개 + [고정 메모 전체 보기 (N) ›] | `MemoListStoreTests` pinnedThree, pinnedMore |
| FR-MEMO-05 AC1·AC4, FR-MEMO-06 AC1 | 핀·별 버튼으로 고정·즐겨찾기 켜고 끄기. 고정 메모는 일반 목록·즐겨찾기 보기에 나오지 않는다 | `MemoListStoreTests` togglePin, toggleFavorite |
| NFR-OFF-02 | 고정·즐겨찾기는 온라인에서만. 오프라인이면 "인터넷 연결이 필요해요" | `MemoListStoreTests` offline |
| SCR-MEMO-01 개수 | "고정된 핀 N개" = pinned 길이, "전체 메모 N개" = 지금 보기 `totalCount`, "★ 즐겨찾기 N" = `favoriteCount` | `MemoListStoreTests` counts |
| SCR-MEMO-01 빈 상태 | 고정 없음 점선 상자, 즐겨찾기 없음 안내 (SCREENS 문구 그대로) | `MemoListStoreTests` emptyStates / Preview |
| SCR-MEMO-01 | 앱바 "메모장", FAB(6-2에서 작성 화면 연결, 지금은 반응 없음), 스낵바 바닥 96·FAB 161(D-126), 당겨서 새로고침, 탭에 들어올 때·앱으로 돌아올 때 다시 불러오기(Q-27), 스크롤 끝에서 다음 페이지 | `MemoListStoreTests` refresh, loadMore / Preview 메모 목록, 고정 더보기, 고정 없음, 즐겨찾기 없음 |
| SCR-MEMO-02, FR-MEMO-05 AC3 | 앱바(뒤로, "고정된 메모 N"), 안내, 핀 카드 전체(최근 고정순), 핀을 누르면 해제, 빈 화면 "고정된 메모가 없어요.", 스낵바 위 40 | `PinnedMemosStoreTests` all, unpin, empty / Preview 고정 메모 전체, 고정 메모 없음 |

**6-1에서 하지 않는 것**: 메모 상세·작성·수정·삭제와 `GET /memos/{id}`·`POST`·`PATCH`·`DELETE /memos`(6-2). 메모를 누르면 6-2에서 상세로 잇는다(지금은 반응 없음). 고정·즐겨찾기 204 뒤 상세 다시 받기(D-160)는 상세를 저장하는 6-2에서. 목록 광고(단위 10). 알림에서 들어오기(단위 7).

**확인한 점**
- 보드 `Memo.dc.html`에 "쉐어 메모장"이 남아 있지만 SCREENS의 앱바 문구 "메모장"을 따른다 (Android와 같음).
- 핀 카드의 작성자 아바타 글자는 design-system "사람 호칭"대로 나 "나", 상대 "너"이고, 닉네임이 옆에 있어 아바타는 읽지 않는다 (Android와 같음).
- 핀·별 버튼의 접근성 문구("상단에 고정", "고정 해제", "즐겨찾기", "즐겨찾기 해제")는 보드 `Memo.dc.html`의 `aria-label`을 쓴다.

## 읽을 곳

| 묶음 | 문서·파일 | 위치 |
| --- | --- | --- |
| 요구사항 | `../Docs/docs/PRD.md` | FR-MEMO-01·05·06(442~478행), NFR-TIME-02(703행), D-57·D-126·D-129·D-130·D-131·D-134 |
| 화면 | `../Docs/docs/SCREENS.md` | 공통 "날짜·시각 표기"(40행), SCR-MEMO-01(228~249행), SCR-MEMO-02(251~259행) |
| 보드·이미지 | `../Docs/design/source/` | `Memo.dc.html`, `PinnedAll.dc.html` / `design/screens/SCR-MEMO-01.png`, `SCR-MEMO-02.png` |
| API | `../Docs/docs/API.md` | 1.1 페이지 응답·커서 규칙(56~70행), 3.3 커서 정렬 키(471~475행), 3.4 메모(487~496행, `Memo` 498~509행, "앱 동작" 522행) |
| 코드 | 고칠 곳 | `Domain/Memo/`(새로), `DataRemote/Memo`, `DataLocal/Memo`(GRDB 이전 `v4-memo`), `DataRepository/Memo`, `FeatureMemo`(목록·고정 전체), `FeatureMain/MainView`(메모 탭)·`MainFlowView`(경로)·`RootView`(의존성), `App/AppContainer`. 참고: 기념일 목록 저장(`AnniversaryStore`), 캘린더 탭 루트의 스낵바·FAB(`CalendarScreen`) |

## 서버 연동

| API | 개발 서버 배포 여부 | 확인 |
| --- | --- | --- |
| `/memos`, `/memos/pinned`, pin, favorite | 배포됨 (Server 단위 5, Android 단위 6에서 사용) | 맥에서 확인 |

## 결정

-

## 다음 단계용 메모

-

## 리뷰 기록

| 회차 | Critical | Major | 비고 |
| --- | --- | --- | --- |

## 남은 일

- 6-2 메모 상세·작성·수정·삭제 (SCR-MEMO-03·04)
