---
name: sync-tokens
description: Docs의 디자인 토큰(design/tokens.json)을 CoreDesignSystem의 SwiftUI 토큰에 반영한다. "토큰 반영해줘", "디자인 시스템 업데이트", Docs의 /design-sync PR이 머지된 뒤나 iOS 디자인 이슈를 처리할 때 쓴다.
---

# 디자인 토큰 반영

`../Docs/design/tokens.json`이 기준이다. **값을 지어내지 않는다.** 토큰에 없거나 `null`인 값은 만들지 않고, 필요한 곳은 멈추고 보고한다 (토큰 추가는 Docs의 `/design-sync`가 한다).

## 1. 기준 읽기

1. `../Docs/design/tokens.json` 전체와 `$meta.updated`.
2. `../Docs/design/design-system.md`: 역할(배경·글자·강조 등)과 컴포넌트 규칙. 매핑 표가 Compose 기준이면 같은 역할을 SwiftUI에 그대로 옮긴다. SwiftUI 매핑이 따로 필요해 보이면 Docs 후속(`docs/PLAN.md`)에 적는다.
3. 지난 반영 이후 바뀐 것: `git -C ../Docs log --oneline -- design/tokens.json`과 diff.
4. 같은 토큰의 Android 반영(`../Android/core/designsystem/.../theme/`)과 이름·값이 어긋나지 않는지 본다.

## 2. 반영 위치

`Packages/Core/Sources/CoreDesignSystem/Theme/`

| 토큰 | 파일 | 방법 |
| --- | --- | --- |
| `color.*` | `DuriseoColor.swift` | 토큰 이름을 camelCase로 (`brand-500` → `brand500`), `Color` 정적 상수. 값은 hex 그대로(sRGB). 에셋 카탈로그를 쓰지 않는다(다크 모드가 정의되기 전까지 라이트만) |
| `person-*`, `pick` | `PersonColors.swift` | `struct PersonColors { me, partner, together }`와 SwiftUI `Environment` 값. `pick` 팔레트는 키(`pick-*`) → 색. 서버의 팔레트 키를 그대로 쓴다 (ERD `space_members.color`) |
| `font`, `typography.*` | `DuriseoTypography.swift` | 스타일마다 `Font`(크기 pt·굵기)와 줄 높이(`lineSpacing`으로 맞춤). 글꼴 파일(IBM Plex Sans KR·Mono, SIL OFL 1.1)은 `Resources/Fonts`에 넣고 등록한다. 라이선스는 SCR-SET-05 목록에 있다 |
| `radius.*` | `DuriseoRadius.swift` | `CGFloat` 상수 |
| `space.*`, `size.*` | `DuriseoSpacing.swift`, `DuriseoSize.swift` | `CGFloat` 상수 (pt) |
| `shadow.*` | `DuriseoShadow.swift` | SwiftUI `.shadow`로 표현 가능한 값만. 표현할 수 없으면 주석으로 원본 값을 남긴다 |
| `icon` | 아이콘 그리기 규칙 | 아이콘을 만들 때 격자·선 두께를 따른다. SF Symbols로 바꾸지 않는다(디자인과 모양이 다름) |

- `usage`는 각 토큰을 어디에 쓰는지 설명이다. 문서 주석(`///`)으로 옮긴다.
- 토큰 이름이 바뀌거나 없어지면 그 상수를 쓰는 곳을 모두 고친다. 같은 값을 다른 이름으로 남겨 두지 않는다.

## 3. 확인

1. 화면 코드에 하드코딩한 색·크기가 생기지 않았는지: `grep -rnE "Color\(red:|Color\(hex|\.system\(size:|padding\([0-9]|frame\(width: [0-9]" Packages/Feature/Sources`로 보고, 토큰을 거치지 않는 값은 고친다.
2. 토큰 견본 `#Preview`(색 견본, 글꼴 견본)를 `CoreDesignSystem`에 두고 갱신한다.
3. 색 값 테스트: tokens.json의 몇 개 값과 상수가 같은지 확인하는 테스트를 `CoreDesignSystemTests`에 둔다.
4. `bash scripts/test.sh Core`와 `bash scripts/build.sh Debug`

## 4. PR

- 커밋: `chore(designsystem): 디자인 토큰 반영 (tokens.json <updated 날짜>)`
- 본문: 바뀐 토큰 목록(추가·변경·삭제), 영향을 받는 화면, `null`이라 반영하지 않은 값, 관련 iOS 이슈(`Closes #N`).
