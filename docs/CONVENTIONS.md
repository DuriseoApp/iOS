# 규칙

## 이름

- 타깃: `<레이어><이름>` (`FeatureCalendar`, `DataRemote`). import도 같은 이름이다.
- 화면 파일: `<이름>View`(Store를 만들고 연결) + `<이름>Screen`(상태와 `send`만 받는 화면) + `<이름>Store` + `<이름>Contract.swift`(`State`·`Intent`·`Effect`). Android의 Route·Screen·ViewModel·Contract와 같다.
- API·DB 이름은 문서 그대로: JSON은 camelCase이고 DTO 프로퍼티도 같은 이름(`CodingKeys`를 따로 두지 않는 게 기본).
- 화면 ID는 코드 주석과 테스트 이름에 쓴다 (`// SCR-CAL-01`).

## MVI (Store)

```swift
// CalendarContract.swift
struct CalendarState: Equatable { ... }          // 화면에 그릴 모든 것. 값 타입
enum CalendarIntent { ... }                      // 사용자가 한 일 (누르기, 입력, 당겨서 새로고침)
enum CalendarEffect: Equatable { ... }           // 한 번만 일어나는 일 (이동, 스낵바, 로그인 창 열기)

// CalendarStore.swift
@MainActor @Observable
final class CalendarStore {
    private(set) var state = CalendarState()
    let effects: AsyncStream<CalendarEffect>      // 화면이 .task에서 하나씩 처리
    init(dependencies: CalendarDependencies) { ... }
    func send(_ intent: CalendarIntent) { ... }   // 입력은 이것 하나로만
}
```

- Store는 `@MainActor @Observable final class`다. 상태는 `private(set) var state` 하나에 모으고, 입력은 `send(_:)` 하나로 받는다 (D-192).
- `State`는 리포지토리의 `AsyncStream`(기기 저장소)을 받아 만든다. 서버 응답을 `State`에 직접 넣지 않는다 (`docs/ARCHITECTURE.md` 2장).
- 로딩·빈 화면·오류·오프라인 상태를 `State`에 명시한다. SCREENS.md에 그 상태가 있으면 그대로 그린다.
- Store가 시작한 `Task`는 Store가 사라질 때 취소한다. 화면의 `.task`에서 시작한 구독은 SwiftUI가 취소한다.

## SwiftUI

- `Screen`은 `State`와 `send`만 받는다. Store, 내비게이션 경로를 받지 않는다. 상태별 `#Preview`를 둔다.
- 색·글꼴·간격·모서리는 `CoreDesignSystem`의 토큰으로만 쓴다. 숫자 pt·`Color(red:…)`·`.system(size:)`를 화면에 직접 쓰지 않는다. 토큰에 없는 값이 필요하면 멈추고 보고한다.
- 사람 색(나·상대·함께)은 `PersonColors`로 쓰고, 색만으로 뜻을 전하지 않는다 (라벨이나 아바타 글자를 함께, FR-CAL-04).
- 터치 영역은 `size-touch` 이상, 아이콘 버튼에는 `accessibilityLabel`을 넣는다.
- 수정·삭제 메뉴는 PRD 7장 권한 매트릭스대로 보이거나 숨긴다.
- 하단 시트·다이얼로그·요청 중 덮개는 `CoreDesignSystem`의 공용 레이어로만 그린다(단위 1~2에서 만듦). 하단 탭 위에 떠야 하기 때문이다 (Android `DuriseoDialogLayer` 등과 같은 이유).

## 문구

- 모든 문구는 그 타깃의 String Catalog(`Resources/Localizable.xcstrings`, 패키지 `defaultLocalization: "ko"`)에 두고 `String(localized:bundle: .module)`·`Text("키", bundle: .module)`로 쓴다. 해요체 (NFR-COPY-01, D-58).
- 문구는 SCREENS.md에 적힌 그대로 쓴다. 없는 문구는 만들지 않고 멈추고 보고한다. Android `strings.xml`의 같은 문구와 글자가 같아야 한다.
- 서버 오류 문구는 오류 `code`별로 정한다. 서버 `message`를 화면에 쓰지 않는다.

## 테스트

- Swift Testing(`import Testing`, `@Test`, `#expect`)을 쓴다. AC마다 테스트 하나 이상. 테스트 표시 이름에 ID를 넣는다: `@Test("FR-AUTH-01 AC1 게스트 시작을 누르면 캘린더로 간다")`
- Store: 가짜 리포지토리로 `send` 뒤의 `state`와 `effects`를 확인한다.
- DataRemote: 가짜 `URLProtocol`로 요청 경로·헤더·필드와 오류 변환(API.md 1.1)을 확인한다.
- DataRepository: 가짜 remote + 메모리 저장소로 refresh·쓰기 흐름을 확인한다 (오프라인 쓰기는 실행하지 않음 포함).
- 단위 테스트는 `bash scripts/test.sh`로 시뮬레이터에서 돈다. UI 테스트는 CI에서 돌리지 않는다.

## 커밋과 PR

- 커밋 메시지: `feat(calendar): 월 일정 보기 (FR-CAL-01, SCR-CAL-01)`처럼 `type(타깃 또는 영역): 내용 (ID)`. type은 feat, fix, chore, test, docs, refactor.
- PR 하나 = 작업 단위 하나. 본문에 다룬 FR·AC·SCR ID와 테스트 이름 표, 리뷰 결과, 문서와 다르게 한 점(없어야 정상), 화면 캡처나 Preview 목록, 남은 일을 쓴다.
- 커밋 메시지 끝에 세션이 알려 준 저작자 줄을 붙인다.
