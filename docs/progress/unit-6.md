# 단위 6: 메모

> 브랜치: `feat/6-memo-list`(6-1), `feat/6-memo-detail`(6-2) · PR: #12 (6-1, 머지 완료), #13 (6-2) · 상태: 6-2 PR 완료 (#13)
> 기준: PRD v0.24, SCREENS.md(캔버스 버전 53), API.md 3.3·3.4

사용자 결정(2026-12-20): 단위 6을 둘로 나눈다. **6-1** 메모 목록·고정 메모 전체·고정·즐겨찾기, **6-2** 메모 상세·작성·수정·삭제. 목록 광고 카드(메모 5개마다)는 단위 10에서 넣는다.

## 6-1 범위: 메모 목록, 고정, 즐겨찾기

| ID | 내용 | 테스트 |
| --- | --- | --- |
| API `GET /memos?view=&cursor=&size=` | `view` = `newest`·`oldest`·`favorites`. `{items, nextCursor, totalCount, favoriteCount}`. 보기별로 응답 순서를 위치와 함께 기기에 저장하고 다시 정렬하지 않는다(3.4 "앱 동작"). 첫 페이지는 바꿔 넣고 다음 페이지는 이어 붙인다 | `MemoAPITests` list / `MemoRepositoryTests` firstPage, nextPage, perView, offline |
| API `GET /memos/pinned` | `{items}` 최근 고정순. 기기에 저장 | `MemoAPITests` pinned / `MemoRepositoryTests` pinned |
| API `PUT`·`DELETE /memos/{id}/pin`, `…/favorite` | 204. 온라인에서만. 성공하면 지금 보기의 첫 페이지와 `/memos/pinned`를 다시 받는다(3.4). 404면 기기에서 그 메모를 지운다(D-121) | `MemoAPITests` pin, favorite / `MemoRepositoryTests` pinRefreshes, favoriteRefreshes, notFoundDeletesLocal |
| FR-MEMO-01 AC1·AC2, D-130 | 고정되지 않은 메모를 최신순. 보기 칩 [최신순 \| 오래된순 \| ★ 즐겨찾기 N]. 고른 칩은 `ink-900` 채움 | `MemoListStoreTests` newestFirst, changeView |
| FR-MEMO-01 AC3, D-57, D-131 | 항목: 제목(없으면 본문 첫 줄, 50자 넘으면 49자 + "…"), 사람 색 점 + 작성자 닉네임, 작성일 | `MemoRulesTests` titleFirst, previewTitle, longFirstLine, empty / `MemoListStoreTests` authorName |
| NFR-TIME-02, D-129 | 작성일 표기: 오늘 "오늘 오전 9:12", 어제 "어제", 올해 "M월 d일", 다른 해 "yyyy년 M월 d일" (기기 시간대) | `RelativeDateTextTests` today, yesterday, thisYear, otherYear (CoreDesignSystem) |
| FR-MEMO-05 AC2·AC3 | 고정 3개 이하는 모두, 4개 이상이면 최근 고정 3개 + [고정 메모 전체 보기 (N) ›] | `MemoListStoreTests` pinnedThree, pinnedMore |
| FR-MEMO-05 AC1·AC4, FR-MEMO-06 AC1 | 핀·별 버튼으로 고정·즐겨찾기 켜고 끄기. 고정 메모는 일반 목록·즐겨찾기 보기에 나오지 않는다 | `MemoListStoreTests` togglePin, toggleFavorite |
| NFR-OFF-02 | 고정·즐겨찾기는 온라인에서만. 오프라인이면 "인터넷 연결이 필요해요" | `MemoListStoreTests` offline |
| SCR-MEMO-01 개수 | "고정된 핀 N개" = pinned 길이, "전체 메모 N개" = 지금 보기 `totalCount`, "★ 즐겨찾기 N" = `favoriteCount` | `MemoListStoreTests` counts |
| SCR-MEMO-01 빈 상태 | 고정 없음 점선 상자, 즐겨찾기 없음 안내 (SCREENS 문구 그대로) | `MemoListStoreTests` emptyStates / Preview |
| SCR-MEMO-01 | 앱바 "메모장", FAB(6-2에서 작성 화면 연결, 지금은 반응 없음), 스낵바 바닥 96·FAB 161(D-126), 당겨서 새로고침, 탭에 들어올 때·앱으로 돌아올 때 다시 불러오기(Q-27), 스크롤 끝에서 다음 페이지 | `MemoListStoreTests` refresh, loadMore / Preview 메모 목록, 메모 고정 3개, 메모 고정 없음, 메모 즐겨찾기 없음, 메모 스낵바 |
| SCR-MEMO-02, FR-MEMO-05 AC3 | 앱바(뒤로, "고정된 메모 N"), 안내, 핀 카드 전체(최근 고정순), 핀을 누르면 해제, 빈 화면 "고정된 메모가 없어요.", 스낵바 위 40 | `PinnedMemosStoreTests` all, unpin, empty, back / Preview 고정 메모 전체, 고정 메모 없음 |

**6-1에서 하지 않는 것**: 메모 상세·작성·수정·삭제와 `GET /memos/{id}`·`POST`·`PATCH`·`DELETE /memos`(6-2). 메모를 누르면 6-2에서 상세로 잇는다(지금은 반응 없음). 고정·즐겨찾기 204 뒤 상세 다시 받기(D-160)는 상세를 저장하는 6-2에서. 목록 광고(단위 10). 알림에서 들어오기(단위 7).

**확인한 점**
- 보드 `Memo.dc.html`에 "쉐어 메모장"이 남아 있지만 SCREENS의 앱바 문구 "메모장"을 따른다 (Android와 같음).
- 핀 카드의 작성자 아바타 글자는 design-system "사람 호칭"대로 나 "나", 상대 "너"이고, 닉네임이 옆에 있어 아바타는 읽지 않는다 (Android와 같음).
- 핀·별 버튼의 접근성 문구("상단에 고정", "고정 해제", "즐겨찾기", "즐겨찾기 해제")는 보드 `Memo.dc.html`의 `aria-label`을 쓴다.

## 6-2 범위: 메모 상세·작성·수정·삭제

| ID | 내용 | 테스트 |
| --- | --- | --- |
| API `GET /memos/{id}` | 상세를 기기에 저장하고 화면은 그 값만 구독. 상세가 아직 없으면 목록·고정에 저장된 값을 먼저 보여 준다 | `MemoAPITests` detail / `MemoRepositoryTests` detailStored, detailFallback |
| API `POST /memos` | `{title?, body?, notifyPartner?}` → 201. 성공하면 마지막으로 본 보기의 첫 페이지와 고정 메모를 다시 받는다(3.4 "앱 동작") | `MemoAPITests` create / `MemoRepositoryTests` createRefreshes |
| API `PATCH /memos/{id}` | 바꾼 필드만, 비운 필드는 `null`(지움). 성공하면 상세 저장값을 응답으로 바꾸고 목록을 다시 받는다 | `MemoAPITests` update / `MemoRepositoryTests` updateStoresDetail |
| API `DELETE /memos/{id}` | 204. 기기에서 지우고 목록을 다시 받는다 | `MemoAPITests` delete / `MemoRepositoryTests` deleteRemovesLocal, notAuthorRefetches |
| D-160 | 고정·즐겨찾기 204 뒤 상세를 저장해 둔 메모만 `GET /memos/{id}`로 다시 받는다 | `MemoRepositoryTests` pinRefetchesDetail |
| SCR-MEMO-03, FR-MEMO-03 AC1·AC2 | 앱바(뒤로, 핀, 별, 내 메모만 [수정]), 제목(없으면 줄 없음), 사람 색 점 + "닉네임 · 작성일 작성", 본문. 상대 메모는 안내 "상대가 쓴 메모는 상대만 고치거나 지울 수 있어요. 고정과 즐겨찾기는 할 수 있어요."와 [수정]·[메모 삭제] 없음 | `MemoDetailStoreTests` mine, partner, vanished / Preview 메모 상세, 메모 상세 상대, 메모 상세 제목 없음 |
| SCR-MEMO-03 삭제 | [메모 삭제] → "메모를 삭제할까요?" / "삭제하면 상대 메모장에서도 사라지고 되돌릴 수 없어요." [취소] [삭제]. 삭제하면 목록으로 | `MemoDetailStoreTests` deleteConfirm, deleteDialog / Preview 메모 삭제 확인 |
| FR-MEMO-05·06 (상세) | 핀·별 켜고 끄기 (온라인에서만) | `MemoDetailStoreTests` togglePin, offline |
| FR-MEMO-03 AC3, D-121 (상세) | 열 때·쓸 때 404 → 기기에서 지우고 닫은 뒤 목록에 공통 오류. 403 → 공통 오류 + 다시 불러오기 | `MemoDetailStoreTests` notFound, notAuthor |
| SCR-MEMO-04, FR-MEMO-02 AC1·AC2·AC5, D-132·D-133 | 앱바(닫기, "새로 추가"/"메모 수정", 저장), 제목(placeholder "예) 주말에 살 것", 50자), 메모(본문, placeholder "상대에게 남길 내용을 적어주세요", 5,000자). 제목은 앞뒤 공백을 지우고, 본문은 그대로 두되 공백·줄바꿈뿐이면 빈 값. 둘 다 비면 [저장] 비활성. 요청 중 덮개, 스낵바 위 40 | `MemoEditStoreTests` create, trims, saveDisabled, maxLength / `MemoWriteRulesTests` normalize, canSave, maxLength / Preview 메모 새로 추가, 메모 수정, 메모 새로 추가 개인 공간 |
| FR-NOTI-04 | "상대에게 알림 보내기" 스위치(기본 켜짐, 설명 "저장하면 상대에게 푸시 알림이 가요"). 커플 공간의 새 메모만. 개인 공간·수정은 스위치 없이 `notifyPartner`를 보내지 않는다 | `MemoEditStoreTests` notify, soloNoNotify |
| FR-MEMO-03 AC4, D-123 | 수정은 바꾼 필드만 보내고, 바꾼 게 없으면 요청 없이 닫는다 (Android와 같음) | `MemoEditStoreTests` patchOnlyChanged, noChangeCloses |
| FR-MEMO-03 AC3, D-121 (수정) | 404 → 수정과 상세를 함께 닫고 목록에 공통 오류. 403 → 수정만 닫고 상세에 공통 오류, 상세는 다시 불러오기 | `MemoEditStoreTests` notFound, notAuthor |
| NFR-OFF-02 | 쓰기는 온라인에서만. 오프라인이면 그 화면에 "인터넷 연결이 필요해요" | `MemoEditStoreTests` offline |
| 진입 | 메모 행·핀 카드(목록, 고정 메모 전체) → 상세, FAB → 새로 추가, 상세 [수정] → 수정. 위 화면이 닫히며 남긴 문구는 그 아래 화면(상세·메모 탭)에 보인다 | `MemoListStoreTests` openDetail, showMessage / `MemoDetailStoreTests` showMessage / `PinnedMemosStoreTests` openDetail |

**6-2에서 하지 않는 것**: 알림·푸시에서 메모 상세로 들어오기(단위 7), 목록 광고(단위 10), 체크리스트·메모 날짜(문서에서 삭제됨).

**확인한 점**
- 제목 없는 메모의 상세: 문서와 보드에 따로 없어 제목 줄을 그리지 않는다 (Android와 같음, 목록의 "본문 첫 줄" D-131은 목록·카드용).
- 작성 화면 보드는 `AddEvent.dc.html`의 메모 종류(`AddEventMemo.dc.html`)다. 크기는 일정 작성(4-2)과 같은 값을 쓴다.
- 고정·즐겨찾기 뒤 목록을 다시 받을 보기는 리포지토리가 마지막으로 불러온 보기를 기억해 쓴다 (상세는 보기를 모름). 6-1의 `refreshing:` 인자를 이것으로 바꾼다.

## 읽을 곳

| 묶음 | 문서·파일 | 위치 |
| --- | --- | --- |
| 요구사항 | `../Docs/docs/PRD.md` | FR-MEMO-01·05·06(442~478행), NFR-TIME-02(703행), D-57·D-126·D-129·D-130·D-131·D-134 |
| 화면 | `../Docs/docs/SCREENS.md` | 공통 "날짜·시각 표기"(40행), SCR-MEMO-01(228~249행), SCR-MEMO-02(251~259행) |
| 보드·이미지 | `../Docs/design/source/` | `Memo.dc.html`, `PinnedAll.dc.html` / `design/screens/SCR-MEMO-01.png`, `SCR-MEMO-02.png` |
| API | `../Docs/docs/API.md` | 1.1 페이지 응답·커서 규칙(56~70행), 3.3 커서 정렬 키(471~475행), 3.4 메모(487~496행, `Memo` 498~509행, "앱 동작" 522행) |
| 6-2 요구사항 | `../Docs/docs/PRD.md` | FR-MEMO-02·03(448~461행), FR-NOTI-04(501행~), D-121·D-123·D-132·D-133·D-157·D-160 |
| 6-2 화면 | `../Docs/docs/SCREENS.md` | SCR-MEMO-03(261~271행), SCR-MEMO-04(273~284행) |
| 6-2 보드·이미지 | `../Docs/design/source/` | `MemoDetail.dc.html`(상대·삭제 확인 상태 포함), `AddEvent.dc.html`(메모 종류) / `design/screens/SCR-MEMO-03*.png`, `SCR-MEMO-04.png` |
| 6-2 API | `../Docs/docs/API.md` | 3.4 메모(490~493행), "메모 쓰기 규칙"(511~520행), "앱 동작"(522행) |
| 6-2 코드 | 고칠 곳 | `Domain/Memo`(새 메모·변경·규칙, 저장소 함수), `MemoAPI`·`MemoStore`(`memo_detail`, `v5-memo-detail`)·`MemoRepositoryImpl`, `FeatureMemo`(상세·작성 Store·화면, 목록·고정 전체 효과), `FeatureMain/MainFlowView`·`MainView`(경로, 탭 루트 문구). 참고: 일정 상세·작성 `FeatureCalendar/EventDetail*`·`EventEdit*` |
| 코드 | 고칠 곳 | `Domain/Memo/`(새로), `DataRemote/Memo`, `DataLocal/Memo`(GRDB 이전 `v4-memo`), `DataRepository/Memo`, `FeatureMemo`(목록·고정 전체), `FeatureMain/MainView`(메모 탭)·`MainFlowView`(경로)·`RootView`(의존성), `App/AppContainer`. 참고: 기념일 목록 저장(`AnniversaryStore`), 캘린더 탭 루트의 스낵바·FAB(`CalendarScreen`) |

## 서버 연동

| API | 개발 서버 배포 여부 | 확인 |
| --- | --- | --- |
| `/memos`, `/memos/pinned`, pin, favorite | 배포됨 (Server 단위 5, Android 단위 6에서 사용) | 맥에서 확인 |

## 결정

- 기기 저장: `memo_list`(보기·위치·id·payload)에 보기별로, `memo_pinned`에 고정 메모를, `memo_meta`에 보기별 다음 커서·`totalCount`·`favoriteCount`를 둔다 (GRDB 이전 `v4-memo`). 응답 순서 그대로, 다시 정렬하지 않는다 (API.md 3.4 "앱 동작").
- 다시 불러오기 실패·오프라인은 안내하지 않고 저장된 목록을 보여 준다 (캘린더 D-112와 같은 방식, NFR-OFF-01). 고정·즐겨찾기 실패만 공통 문구로 안내한다.
- 보기를 바꾸면 그 보기의 첫 페이지와 고정 메모를 다시 받는다. 고정·즐겨찾기를 바꾸면 리포지토리가 지금 보기의 첫 페이지와 고정 메모를 다시 받는다. 고정 메모 전체에서 해제하면 목록에서 고른 보기를 다시 받는다.
- 404면 그 메모를 모든 보기와 고정 메모에서 지우고 개수를 줄인다 (D-121). 상세 화면은 6-2.
- 작성일 표기(NFR-TIME-02)는 알림 목록(단위 7)도 쓰므로 `CoreDesignSystem`의 `DuriseoDateText.relative`에 둔다. 오전·오후는 문구로 두고 시각은 직접 만든다 (기기 언어와 무관하게 "오늘 오전 9:12").
- 핀·별 아이콘은 Docs에 아이콘 파일이 없어 보드(`Memo.dc.html`) 인라인 SVG를 `Pin`·`PinFill`·`Star`·`StarFill` 자산으로 옮겼다 (켜짐은 채움, design-system "아이콘").
- 핀 카드의 시각은 메모 행과 같은 작성일이다 (SCREENS "목록 항목: 핀 카드와 메모 행 모두 같은 규칙").
- (6-2) 쓰기 뒤 다시 받을 보기는 리포지토리가 마지막으로 불러온 보기(`refresh(view)`)를 기억해 쓴다 (불러온 적이 없으면 최신순). 6-1의 `refreshing:` 인자는 없앴다.
- (6-2) 상세는 `memo_detail`(GRDB `v5-memo-detail`)에 저장하고, 없으면 고정·목록에 저장된 값을 먼저 보여 준다. 고정·즐겨찾기 204 뒤에는 상세를 저장해 둔 메모만 다시 받는다 (D-160). 지우기·404는 상세까지 지운다.
- (6-2) 403 `NOT_AUTHOR`면 리포지토리가 상세를 다시 받는다. 상세 화면은 공통 오류를 보이고, 수정 화면은 닫혀 상세에 공통 오류를 넘긴다.
- (6-2) 위 화면이 닫히며 남긴 문구는 드러난 화면에 보인다: 메모 상세·고정 메모 전체는 위 40, 탭 루트는 고른 탭(캘린더·메모)의 하단 탭 위. 고른 탭은 `MainFlowView`가 갖고 `MainView`에 바인딩으로 넘긴다.
- (6-2) 제목 없는 메모의 상세는 제목 줄을 그리지 않는다 (문서·보드에 따로 없음, Android와 같음).
- 메모 목록 Store는 캘린더처럼 탭 루트라 `MainFlowView`가 만들어 두고 효과를 스택 바깥에서 받는다. 메모 탭이 보일 때마다(탭으로 들어오거나 위 화면이 닫힘) 다시 불러온다.

## 다음 단계용 메모

- 단위 7(알림 목록)에서 메모 상세로 들어갈 때 `MainFlowView`의 `.memoDetail(id)` 경로와 `MemoRepository.refreshDetail`의 404 처리("삭제된 메모예요"는 알림 목록에 머무는 별도 문구, FR-NOTI-05 AC5)를 쓴다.
- 작성일 표기는 `DuriseoDateText.relative` (단위 7 받은 시각에도 쓴다).

## 리뷰 기록

| 회차 | Critical | Major | 비고 |
| --- | --- | --- | --- |
| 6-2 (리드 diff 확인) | 0 | 0 | 보통 기능 단위. 문구·쓰기 규칙·오류 처리를 SCREENS·API.md와 대조. CI 첫 회 초록불 (FeatureMemoTests 40개) |
| 6-1 (리드 diff 확인) | 0 | 0 | 보통 기능 단위. 문구·개수 출처·스낵바 위치를 SCREENS·API.md와 대조. CI 첫 회 초록불 (FeatureMemoTests 16개) |

## 남은 일

- 맥에서 확인(6-1): Android에서 쓴 메모가 보이는지, 보기 칩 바꾸기, 핀·별 누르기, 고정 4개 이상 더보기와 고정 메모 전체에서 해제, 당겨서 새로고침, 다음 페이지, 탭 오가기
- 맥에서 확인(6-2): 메모 작성(커플·개인), 상대 기기 알림 목록에 "상대 메모 추가"가 쌓이는지, 상세 핀·별, 수정(제목만·본문 비우기), 삭제, 상대 메모 안내, 상대가 지운 메모를 열거나 고칠 때 안내
