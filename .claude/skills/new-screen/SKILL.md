---
name: new-screen
description: SCREENS.md의 화면 하나(SCR ID)를 SwiftUI 화면 + MVI Store로 만든다. "SCR-CAL-02 만들어줘", "화면 추가" 같은 요청이나 /dev-unit 중 화면을 만들 때 쓴다.
---

# 화면 추가

화면 하나를 만든다. 타깃에 아직 내용이 없으면 먼저 `/new-feature-module`을 한다.

## 1. 기준 읽기

1. `../Docs/docs/SCREENS.md`에서 그 SCR 항목 전체: 구성, 상태, 문구, 동작, 근거 ID, `디자인:` 표시, 그리고 공통 규칙의 **"iOS 차이"** 행.
   - `디자인: 변경 요청됨`이고 이미지가 없으면 **만들지 않고 멈춘다.**
   - `차이:`가 있으면 PRD를 따른다.
   - iOS에 없는 요소(푸시, 알림 설정, [앱 종료], Play 인앱 업데이트)는 만들지 않는다 (D-191, Q-26).
2. 이미지: `../Docs/design/screens/<SCR>.png`와 상태별 `<SCR>--<상태>.png` (iOS 전용 상태는 `--ios`). 레이아웃 확인용이다.
3. 정확한 크기·간격·색: `../Docs/design/canvas-map.md`에서 보드를 찾아 `../Docs/design/source/`의 원본을 읽는다. 값은 pt로 그대로 옮긴다.
4. 근거 FR·AC(PRD), 쓰는 API(API.md), 권한(PRD 7장 권한 매트릭스).
5. 어느 타깃인지는 `docs/MODULES.md` 2장.
6. 같은 화면의 Android 코드(`../Android/feature/<모듈>/`)는 동작을 맞출 때 참고만 한다.

## 2. 파일

`Packages/Feature/Sources/Feature<이름>/<화면>/`

| 파일 | 내용 |
| --- | --- |
| `<화면>Contract.swift` | `State`(로딩·빈 화면·오류·오프라인 포함, `Equatable`), `Intent`, `Effect` |
| `<화면>Store.swift` | `@MainActor @Observable final class`. 리포지토리의 `AsyncStream`을 구독해 `state`를 만들고, 들어올 때 refresh. `send(_:)` 하나로 입력 처리. `effects: AsyncStream<Effect>` |
| `<화면>Screen.swift` | `<화면>Screen`(`state`·`send`만 받음)과 상태별 `#Preview` |
| `<화면>View.swift` | Store를 만들고 `Screen`에 연결, `.task`에서 `effects` 처리(이동, 스낵바, 로그인 창) |

화면이 작으면 Contract를 Store 파일에 함께 둬도 된다. 문구는 타깃의 `Resources/Localizable.xcstrings`에 넣는다.

## 3. 규칙

- 색·글꼴·간격·모서리는 `CoreDesignSystem` 토큰만 쓴다. 원본의 값이 토큰에 없으면 멈추고 보고한다 (토큰 추가는 `/design-sync` → `/sync-tokens`).
- 공용 모양(버튼, 다이얼로그, 앱바, 배너, 아바타, 시트)은 `CoreDesignSystem` 컴포넌트를 쓴다. 없으면 거기에 만든다 (design-system.md "컴포넌트").
- 문구는 SCREENS.md 그대로. Android `strings.xml`의 같은 문구와 글자가 같아야 한다. 자리표시(`[상대 이름]`, `D+189`)는 실제 값으로.
- 사람 색은 `PersonColors`. 색만으로 뜻을 전하지 않는다.
- 쓰기 동작(저장·삭제·고정)은 오프라인이면 실행하지 않고 "인터넷 연결이 필요해요"를 보여 준다 (NFR-OFF-02).
- 수정·삭제 메뉴는 권한 매트릭스대로만 보인다.
- 날짜 선택은 1950-01-01 ~ 2050-12-31 (처음 만난 날은 오늘까지).
- 접근성: 터치 영역 `size-touch` 이상, 아이콘 버튼 `accessibilityLabel`, 다이내믹 타입에서 잘리지 않게.

## 4. 연결

1. 화면을 그 타깃의 진입 View(또는 route enum)에 넣고, 다른 화면에서 오는 길은 `FeatureMain`의 내비게이션에서 연결한다. feature끼리 import하지 않는다.
2. 필요한 리포지토리는 그 feature의 `<기능>Dependencies`에 프로토콜로 추가하고, `App`의 `AppContainer`가 구현을 넣는다.

## 5. 테스트

- Store: AC마다 `send` 뒤 `state`·`effects` 테스트 (가짜 리포지토리, Swift Testing). 오프라인 쓰기 거부, 서버 오류 `code`별 문구 선택을 포함한다.
- Preview: SCREENS.md에 있는 상태마다 하나씩. 이름에 상태를 넣는다 (`#Preview("빈 화면")`).
- `bash scripts/test.sh Feature`와 `bash scripts/build.sh Debug`

## 6. 확인 목록

- [ ] SCREENS.md의 구성·상태·문구가 모두 있다 (iOS 차이 반영)
- [ ] 하드코딩한 색·pt·글꼴·문구가 없다
- [ ] 로딩·빈 화면·오류·오프라인을 그렸다
- [ ] 권한에 따라 메뉴가 보이거나 숨는다
- [ ] 테스트 이름에 FR·AC 또는 SCR ID가 있다
