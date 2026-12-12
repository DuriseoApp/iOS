# 둘이서 iOS 레포 규칙

둘이서(커플 일정·메모 앱)의 iOS 앱이에요. Swift 6 + SwiftUI, 최소 iOS 17, Android와 1:1로 맞춘 Swift Package Manager 로컬 패키지 구조, 화면마다 `@Observable` Store(MVI). 프로젝트 파일은 XcodeGen(`project.yml`)으로 만들어요. (PRD D-191~D-195)

## 언어

- 사용자에게는 항상 한국어로 답한다.
- 문서·주석·커밋 메시지도 한국어로 쓴다. 코드 식별자는 영어. 앱 문구는 해요체 (PRD NFR-COPY-01).

## 기준 문서

기획 문서는 `../Docs` 레포(DuriseoApp/Docs의 main)에 있다. **이 문서와 코드가 다르면 문서가 맞다.** 세션은 `claude --add-dir ../Docs`로 연다. 세션을 열 때 `scripts/sync-docs.sh`가 Docs를 최신으로 받는다.

- 요구사항: `../Docs/docs/PRD.md` (커밋·PR·테스트 이름에 FR·SCR ID를 쓴다). **iOS 차이는 D-191~D-195, Q-26~Q-28**: Apple 로그인·푸시 없음, 알림 설정 화면 없음, [앱 종료] 버튼 없음, 앱으로 돌아올 때 다시 불러오기
- 화면: `../Docs/docs/SCREENS.md` (공통 "iOS 차이" 행 포함. 이미지 `../Docs/design/screens/<SCR ID>.png`, 정확한 크기·색은 `../Docs/design/source/`)
- 디자인 토큰: `../Docs/design/tokens.json`, `../Docs/design/design-system.md`
- API: `../Docs/docs/API.md` (경로, 필드, 오류 코드, 응답 형식 1.1, 공통 요청 헤더의 iOS 값)
- 같은 기능의 Android 구현(`../Android`)은 동작을 맞출 때 참고만 한다. 기준은 Docs다.

문서에 없는 화면·문구·필드·오류 코드·토큰 값은 만들지 않는다. 문서가 틀려 보이거나 비어 있으면 **작업을 멈추고 보고한다.** 문서를 고치는 건 Docs 레포의 `/prd-sync`가 한다 (이 레포에서 Docs를 고치지 않는다).

## 이 레포의 문서

| 문서 | 내용 |
| --- | --- |
| `docs/ARCHITECTURE.md` | 레이어, 의존 규칙, 데이터 흐름(기기 저장소 구독·온라인 쓰기·다시 불러오기), 오류 모델, 인증 토큰, 빌드 3종 |
| `docs/MODULES.md` | 패키지·타깃 계획, 화면 → 타깃 표, 라이브러리 추가 계획 |
| `docs/CONVENTIONS.md` | MVI Store·SwiftUI·문구·이름·테스트·커밋 규칙 |
| `docs/PLAN.md` | 작업 단위와 순서. 지금 어디까지 했는지 |
| `docs/SETUP.md` | 맥 설정, `Config/Secrets.xcconfig` 설정값, CI |
| `docs/progress/` | 지금 하는 작업 단위의 진행 기록. 끝난 단위는 `archive/`에 있다 |
| `.claude/agents/`, `.claude/skills/` | 구현·리뷰 에이전트와 Skill (`/dev-unit`, `/new-screen`, `/add-api`, `/new-feature-module`, `/sync-tokens`) |

## 가장 중요한 규칙

1. **의존 방향은 `Feature → Domain ← Data`다.** Feature 타깃은 Data 패키지를 모르고, Domain은 SwiftUI·UIKit·Data를 모른다 (`docs/ARCHITECTURE.md`). 패키지 `Package.swift`의 의존성이 이 규칙을 지키게 한다.
2. **화면은 기기 저장소(로컬)의 값 흐름만 구독한다.** 서버 응답을 화면에 바로 쓰지 않는다. 쓰기는 온라인에서만 하고, 오프라인이면 실행하지 않고 "인터넷 연결이 필요해요"를 보여 준다 (PRD NFR-OFF-01·02, D-28).
3. **API 필드·경로·오류 코드는 API.md 그대로 쓴다.** 오류는 응답의 `code`로 판단하고 `message`는 화면에 쓰지 않는다 (API.md 1.1). 공통 요청 헤더 4개를 모든 요청에 붙인다(iOS 값은 D-194).
4. **색·크기·글꼴은 디자인 토큰(`CoreDesignSystem`)으로만 쓴다.** 하드코딩한 색·pt를 화면에 두지 않는다. 문구는 String Catalog(`Localizable.xcstrings`)에 둔다.
5. **비밀값과 비공개 설정값을 레포에 쓰지 않는다.** 서버 주소, Google 클라이언트 ID, 카카오 네이티브 앱 키, AdMob ID는 `Config/Secrets.xcconfig`(커밋 안 됨)에서 읽는다. 토큰은 Keychain에 저장한다 (NFR-SEC-01). **Release 빌드**는 토큰·개인 정보를 로그에 남기지 않는다. Debug 빌드는 개발 확인용으로 요청·응답 전체(토큰 포함)를 로그에 남겨도 된다 (Android와 같은 원칙).

## 빌드와 확인

- 프로젝트 파일은 커밋하지 않는다. `project.yml`을 고친 뒤 `xcodegen generate`로 만든다. **`Duriseo.xcodeproj`를 직접 고치지 않는다.**
- 코드를 고친 뒤 `bash scripts/build.sh`(빌드 3종)와 `bash scripts/test.sh`(패키지 단위 테스트)로 확인한다. 실패하면 고쳐서 성공할 때까지 반복한다.
- Xcode가 없는 환경(클라우드 세션 등)이면 PR을 연 뒤 CI 결과로 확인한다. CI는 `pull_request`에서만 도니 브랜치 push만으로는 돌지 않는다. draft PR을 먼저 연다. **CI가 초록불이 아니면 작업이 끝난 게 아니다.**

## Git

- `main`에 직접 커밋·push하지 않는다. 작업 브랜치는 `feat/<단위>-<내용>`, `fix/…`, `chore/…`.
- `git push --force`, `git reset --hard`, `rm -rf`를 쓰지 않는다.
- PR은 에이전트가 열고, **머지는 사람이 GitHub에서 한다** (`gh pr merge` 금지).
