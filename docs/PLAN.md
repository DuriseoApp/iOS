# 작업 계획

작업 단위 하나가 PR 하나예요. 단위가 끝나면 이 표의 상태를 같은 PR에서 바꿔요. 화면·기능 내용은 Docs를 보고, 여기에는 순서와 범위만 적어요. 서버는 이미 모든 API가 개발 서버에 있어요(Server 단위 1~8 완료). 순서와 나눔은 Android(`../Android/docs/PLAN.md`)와 같게 했고, iOS에 없는 것(푸시, 알림 설정, Play 인앱 업데이트)은 뺐어요 (PRD D-191, Q-26~Q-28).

**지금 위치: 단위 5-2(직접 기념일 작성·수정·삭제) PR 완료 (#11), 머지 대기.** 진행 기록은 작업 중인 단위만 `docs/progress/`에 두고, 끝난 단위는 `docs/progress/archive/`로 옮겨요 (다음 단위를 시작할 때, `/dev-unit`).

| 단위 | 범위 | 기준 | 상태 |
| --- | --- | --- | --- |
| 키트 | 에이전트 지침, Skill, XcodeGen 프로젝트, SPM 패키지 4개 빈 타깃, 빌드 3종 xcconfig, macOS CI | D-192, D-195 | PR 완료 (#2) |
| 1 | 기반: 기기 저장소 GRDB, 결과 타입 `throws(DataError)`, 글꼴 앱에 넣기(사용자 결정), 디자인 토큰 반영(`CoreDesignSystem`), 하단 탭 2개, `AppContainer`·`AppConfig`(Info.plist 값), 응답 형식 1.1·오류 변환, 공통 요청 헤더(iOS 값), 온라인 확인, `LocalDate`·`AppClock`, 로거, 테스트 도구(가짜 `URLProtocol`) | design-system, tokens.json, API.md 1장·5장, D-194, NFR-OFF, NFR-COPY | PR 완료 (#3) |
| 2 | 인증: SCR-START-01, 게스트 시작, Google·카카오 로그인, 게스트 연동·기존 계정 로그인, Keychain 토큰·자동 갱신·세션 끊김, 로그아웃, 탈퇴, 내 정보, 시간대 갱신, SCR-SET-01의 계정 부분, "최근 사용" 배지(FR-AUTH-10) | FR-AUTH, SCR-START-01, SCR-SET-01, API 3.1·4.1~4.3·4.6~4.7 | 머지 완료 (#4) |
| 3-1 | 커플 연결 흐름: SCR-COUPLE-01~04, 초대코드, 연결, 기록 가져오기, 처음 만난 날 시트, 해제 감지·앱 초기화, 로그인 뒤 분기 (사용자 결정으로 단위 3을 둘로 나눔) | FR-COUPLE-01~04·05 AC3·06, FR-AUTH-02 AC1·03 AC4·04 AC2·05 AC3, FR-CAL-04 AC1 | 머지 완료 (#5) |
| 3-2 | 전체 메뉴 커플 부분: 프로필 카드, 연결 정보·연결 해제, 처음 만난 날 수정, 우리 색상(SCR-SET-03) | FR-SET-01, FR-COUPLE-05 AC1, FR-CAL-04 AC2~AC7 | 머지 완료 (#6) |
| 4-1 | 캘린더 홈: SCR-CAL-01 앱바·달력·날짜 목록, `GET /events`, 월 이동·연도와 월 시트, 펼치기·접기, 처음 만난 날 입력 (사용자 결정으로 단위 4를 셋으로 나눔) | FR-CAL-01, FR-CAL-02 AC5, FR-CAL-04 AC1, FR-COUPLE-04 AC2, FR-ANNIV-01 AC1 | 머지 완료 (#7) |
| 4-2 | 일정 상세·작성·수정: SCR-CAL-02·03, 일정 쓰기 API, 내 알림(서버 저장, iOS는 푸시가 없어 상대 기기에서만 울림), 날짜·시간 선택 | FR-CAL-02·03·05, FR-NOTI-04 | 머지 완료 (#8) |
| 4-3 | 캘린더 튜토리얼 | FR-CAL-06 | 머지 완료 (#9) |
| 5-1 | 기념일 읽기: 기념일 API 3개(달·다가오는·지난)와 기기 저장, 캘린더 기념일 카드·고리·막대, SCR-ANNIV-01 (사용자 결정으로 단위 5를 둘로 나눔) | FR-ANNIV-01·02·04, FR-CAL-01 AC2·AC8 | 머지 완료 (#10) |
| 5-2 | 직접 기념일 작성·수정·삭제: SCR-ANNIV-02, `POST`·`PATCH`·`DELETE /anniversaries` | FR-ANNIV-03 | PR 완료 (#11) |
| 6 | 메모: SCR-MEMO-01~04, 고정, 즐겨찾기 | FR-MEMO | 대기 |
| 7 | 알림 목록: SCR-NOTI-01, 안 읽음 점, 앱으로 돌아올 때 다시 불러오기(Q-27). 푸시·알림 권한·SCR-SET-02는 없음 | FR-NOTI-04·05, D-191, Q-27 | 대기 |
| 8 | 프로필·정보: SCR-SET-04 프로필 사진(25MP 줄이기), SCR-SET-01 정보(문의하기 "iOS 버전", 약관, 오픈소스 라이선스 SCR-SET-05, 앱 정보 카드는 버전만) | FR-AUTH-07, FR-SET-02(AC6), NFR-FILE-01, API 8장 | 대기 |
| 9 | 운영: SCR-APP-01·02, Remote Config·서버 두 곳 합치기, 426 처리, [앱 종료] 없음·[업데이트]는 App Store(Q-26) | FR-APP-01~03, D-176~D-183, D-190, Q-21·Q-23·Q-26 | 대기 |
| 10 | 광고·빌드: AdMob 세 곳(ATT 없음), `NoAdsDebug`에서 광고 자리 없음 | FR-AD-01~04, D-193, D-195, Q-24 | 대기 |
| 출시 | Apple Developer Program, 서명, App Store Connect, 앱 개인정보 정보("추적하지 않음"), **Apple 로그인·푸시 다시 정하기(Q-28)** | | 대기 |

- 단위 4~6은 서로 독립이라 순서를 바꿀 수 있어요.
- 콘솔 등록(사람): 카카오 iOS 플랫폼, Google 로그인 iOS 클라이언트를 번들 ID `com.duriseo.ios`로 등록해요. 단위 2 PR 뒤에 한 단계씩 안내해요 (`docs/SETUP.md` 4장). Firebase iOS 앱은 단위 9(Remote Config) 전에 해요.
- 디자인: Docs `design/change-requests/prd-v0.24.md`(iOS 상태 이미지 3개)는 단위 2(전체 메뉴)·단위 9(팝업) 전에 claude.ai 프로젝트 채팅에서 "디자인 반영해줘"로 반영해요.

## 앞 단위에서 넘어온 일

- 단위 1: 하단 탭 모양(알약·아이콘·글꼴)을 디자인과 비교하기. 사용자가 디자인은 나중에 한 번에 보기로 함 (2026-12-13). 맥에서 빌드·실행은 확인됨
- 단위 2: 맥에서 로그인 확인(게스트·Google·카카오, 재실행, 로그아웃·탈퇴, 재설치). 콘솔 등록과 `Secrets.xcconfig`는 끝남 (2026-12-13). 사용자가 나중에 확인하기로 함
- 단위 2: 시작 화면·전체 메뉴·계정 화면을 디자인 이미지와 비교하기 (디자인은 나중에 한 번에)
- 단위 3: 맥에서 확인(두 기기 연결, 붙여넣기 허용 창, 공유 창, 연결 완료 시트, 상대가 해제하면 SCR-COUPLE-01, 우리 색상 저장, 연결 해제). 사용자가 나중에 확인하기로 함
- 단위 3: 커플 연결·전체 메뉴 커플 부분·우리 색상 화면을 디자인 이미지와 비교하기 (디자인은 나중에 한 번에)
- 단위 4: 맥에서 확인(Android로 만든 일정이 보이는지, 달력 끌기·쓸기, 일정 만들기·고치기·지우기·알림, 상대의 함께 일정 수정, 재설치 후 튜토리얼 5단계). 사용자가 나중에 확인하기로 함
- 단위 4: 캘린더 홈·일정 상세·작성·튜토리얼을 디자인 이미지와 비교하기 (디자인은 나중에 한 번에)
- 단위 4 → 8: 전체 메뉴 "튜토리얼 다시 보기" 행 → `CalendarIntent.showTutorial` (FR-SET-02 AC5, D-169)
- 단위 1: `Package.resolved`는 로컬 패키지를 쓰는 Xcode 프로젝트라 `Duriseo.xcodeproj` 안에 생겨 커밋하지 않는다(프로젝트 파일은 커밋 안 함). GRDB는 `upToNextMinor`로 7.12.x에 묶여 있다

## Docs 후속

이 레포에서 Docs를 고치지 않아요. Docs 레포의 `/prd-sync`로 올릴 것이에요.

- PRD D-192의 `Feature` 목록에 `Notification`이 빠져 있어요. 알림 목록(SCR-NOTI-01)이 iOS에도 있어서 `FeatureNotification`을 두었어요 (`docs/MODULES.md` 1장). 다음 PRD 변경 때 D-192 목록에 넣어요.
- `design/design-system.md`에 Compose 매핑만 있고 SwiftUI 매핑이 없어요. 단위 1에서 토큰 이름을 그대로 옮기고, 매핑 표가 필요하면 Docs에 올려요.
- 당겨서 새로고침(SCR-CAL-01, Q-16)은 iOS 기본 `.refreshable` 모양으로 해요 (사용자 결정 2026-12-13). SCREENS 공통 "iOS 차이"에 올려요.
- 휠("연도와 월" 시트, 시간 선택)은 iOS 기본 `Picker(.wheel)`로 해요. 가운데 띠는 `surface-100`이 아니라 iOS 기본이에요 (사용자 결정 2026-12-13). SCREENS 공통 "iOS 차이"에 올려요.
- 날짜 목록 끌기(SCR-CAL-01, D-163): iOS 기본 당겨서 새로고침과 겹쳐서, 접힌 상태의 목록을 당기면 새로고침이고 펼치기는 달력·손잡이·날짜 제목을 끌어서 해요. 펼친 상태의 목록은 스크롤하지 않고 위로 끌면 접혀요 (단위 4-1 결정). SCREENS "iOS 차이"에 올려요.
- 시간 시트(SCR-CAL-03)는 iOS 기본 휠이라 가운데 띠가 `surface-100`이 아니에요. 스위치도 iOS 기본(51×31)이에요 (단위 4-2). SCREENS "iOS 차이"에 올려요.
