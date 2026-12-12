---
name: new-feature-module
description: Feature 패키지의 타깃 하나를 처음 채우거나 새로 만들고 앱에 연결한다. "FeatureMemo 시작해줘", "새 기능 모듈" 같은 요청이나 /dev-unit 중 모듈이 필요할 때 쓴다.
---

# 기능 타깃 시작·추가

`docs/MODULES.md`의 계획에 있는 타깃만 만든다. 계획에 없으면 멈추고, 어느 화면을 위한 타깃인지와 함께 사용자에게 묻는다. 키트에서 계획의 Feature 타깃은 모두 빈 채로 만들어 두었으니, 보통은 **처음 채우기**다.

## 1. 처음 채우기 (타깃이 이미 있음)

1. 키트의 자리표시 파일(`Feature<이름>.swift`의 `Feature<이름>Module`)과 테스트(`moduleBuilds`)를 지운다.
2. 진입점을 만든다: `public struct <이름>Dependencies`(이 기능이 쓰는 Domain 프로토콜만)와 `public` 진입 View 또는 route enum. 화면은 `/new-screen`으로 채운다.
3. 문구를 쓰면 `Resources/Localizable.xcstrings`를 만들고 `Package.swift`의 그 타깃에 `resources: [.process("Resources")]`를 넣는다.

## 2. 새로 만들기 (계획에 있는데 타깃이 없음)

1. `Packages/Feature/Package.swift`의 `products`·`targets`에 `Feature<이름>`과 `Feature<이름>Tests`를 기존 줄과 같은 모양으로 추가한다. 의존성은 `Domain`, `CoreCommon`, `CoreDesignSystem`(광고 자리가 있으면 `CoreAds`)만.
   - `Data*` 타깃에 의존하지 않는다. 리포지토리 구현은 `App`의 `AppContainer`가 넣어 준다.
   - 다른 `Feature*`에 의존하지 않는다.
2. `Sources/Feature<이름>/`와 `Tests/Feature<이름>Tests/` 폴더를 만든다.

## 3. 연결

1. `FeatureMain` 타깃의 의존성에 `"Feature<이름>"`을 추가하고(이미 있으면 그대로) 내비게이션에 진입 View를 넣는다.
2. `App`의 `AppContainer`가 `<이름>Dependencies`를 만들어 넘긴다.
3. 하단 탭은 캘린더·메모 두 개뿐이다 (D-30). 탭을 늘리지 않는다. 다른 화면은 앱바·메뉴에서 들어간다 (SCREENS.md).

## 4. 문서

같은 PR에서 `docs/MODULES.md` 1장의 그 타깃 줄을 고치고, 2장 화면 표가 맞는지 확인한다.

## 5. 확인

`bash scripts/build.sh Debug`와 `bash scripts/test.sh Feature` (Xcode가 없는 환경이면 PR CI로).
