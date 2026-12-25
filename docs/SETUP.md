# 설정 가이드

## 1. 맥에서 처음 한 번

1. 폴더 구조를 맞춰요. Docs와 같은 폴더 안에 있어야 `../Docs`를 읽을 수 있어요.
   ```
   Duriseo/
   ├── Docs/      (DuriseoApp/Docs)
   ├── Server/    (DuriseoApp/Server)
   ├── Android/   (DuriseoApp/Android)
   └── iOS/       (DuriseoApp/iOS)
   ```
2. Xcode 최신 안정판(App Store)과 XcodeGen: `brew install xcodegen`
3. `cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig` 후 값을 채워요 (2장). 이 파일은 커밋되지 않아요.
4. `xcodegen generate` → `open Duriseo.xcodeproj`. `project.yml`이 바뀌면(git pull 뒤 등) `xcodegen generate`를 다시 해요. **프로젝트 파일은 커밋하지 않아요.**
5. 스킴: `Duriseo`(Debug, 개발 서버 + 테스트 광고), `Duriseo-NoAds`(광고 없음). 시뮬레이터는 바로 돼요. 내 아이폰에서 돌리려면 Xcode › Settings › Accounts에 Apple ID를 넣고 Signing의 Team을 고르면 돼요(무료 Apple ID는 7일마다 다시 설치). Team은 커밋하지 않아요(`*.local.xcconfig` 또는 Xcode에서만).
6. Claude Code는 `iOS` 폴더에서 `claude --add-dir ../Docs`로 열어요. 세션이 열릴 때 `scripts/sync-docs.sh`가 Docs를 최신으로 받아요.

## 2. Secrets.xcconfig 설정값

공개 레포에 두지 않기로 한 값이에요. 값은 claude.ai 프로젝트 "둘이서 - 커플 앱"의 `config/environment.md`에 있어요. `Config/Base.xcconfig`가 이 파일을 읽고, 앱에 넘기는 값은 `project.yml`의 `info.properties`를 거쳐 `Info.plist`에 들어가요. 값이 없어도 빌드는 되지만 그 기능은 동작하지 않아요.

**xcconfig에서 `//` 뒤는 주석이라 주소는 `https://` 없이 호스트만 적어요.**

| 키 | 내용 | 단위 |
| --- | --- | --- |
| `DURISEO_API_DEV_HOST` | 개발 서버 호스트. Debug·NoAdsDebug가 써요 | 1 |
| `DURISEO_API_PROD_HOST` | 운영 서버 호스트. Release가 써요 | 1 |
| `DURISEO_GOOGLE_IOS_CLIENT_ID` | Google iOS OAuth 클라이언트 ID | 2 |
| `DURISEO_GOOGLE_SERVER_CLIENT_ID` | Google 웹 클라이언트 ID (서버가 검증하는 `aud`, Android `duriseo.google.webClientId`와 같은 값) | 2 |
| `DURISEO_GOOGLE_REVERSED_CLIENT_ID` | iOS 클라이언트 ID를 점 단위로 뒤집은 값 `com.googleusercontent.apps.<번호-문자열>` (Google 로그인 콜백 URL 스킴, Google Cloud 콘솔의 iOS 클라이언트 화면에 "iOS URL 스킴"으로 나와요) | 2 |
| `DURISEO_KAKAO_NATIVE_APP_KEY` | 카카오 네이티브 앱 키 (Android와 같은 값) | 2 |
| `DURISEO_APP_STORE_ID` | App Store 앱 ID(숫자). 업데이트 팝업의 [업데이트]가 App Store 앱 페이지를 열어요. App Store Connect에 앱을 등록한 뒤 채우고, 비어 있으면 App Store에서 "둘이서"를 검색해요 | 9 |
| `DURISEO_ADMOB_APP_ID` | AdMob iOS 앱 ID(`ca-app-pub-…~…`). **Release만** 써요. Debug·NoAdsDebug는 Google 테스트 ID가 `Config/*.xcconfig`에 있어요. 비어 있으면 테스트 앱 ID로 채워 앱이 멈추지 않게 해요 | 10 |
| `DURISEO_ADMOB_MEMO_LIST_NATIVE_ID` | 메모 목록 네이티브 광고 단위 ID. Release만 | 10 |
| `DURISEO_ADMOB_ANNIVERSARY_LIST_NATIVE_ID` | 기념일 목록 네이티브 광고 단위 ID. Release만 | 10 |
| `DURISEO_ADMOB_MENU_BOTTOM_BANNER_ID` | 전체 메뉴 아래 배너 광고 단위 ID. Release만. **광고 단위 ID 셋 중 하나라도 비면 Release는 광고를 끄고 SDK도 시작하지 않아요** | 10 |

새 키를 만들면 이 표, `Config/Base.xcconfig`, `Config/Secrets.example.xcconfig`, (앱에 넘기면) `project.yml`의 `info.properties`를 같은 PR에서 고쳐요.

### GoogleService-Info.plist (Firebase, 단위 9)

Remote Config(공지·업데이트 팝업, D-176·D-177)에 쓰는 Firebase 설정 파일이에요. 커밋하지 않아요(`.gitignore`).

1. [Firebase 콘솔](https://console.firebase.google.com)에서 Android 앱이 있는 둘이서 프로젝트를 열어요 (Remote Config 값 `app_notices`·`app_update_rules`를 Android와 같이 써요).
2. 프로젝트 개요 › 앱 추가 › iOS를 골라 번들 ID `com.duriseo.ios`, 앱 닉네임 "둘이서 iOS"로 등록해요. App Store ID는 비워 둬요.
3. `GoogleService-Info.plist`를 받아 이 레포의 `App/` 폴더에 둬요. 콘솔의 "Firebase SDK 추가"·"초기화 코드" 단계는 건너뛰어요(코드에 이미 있어요).
4. `xcodegen generate`를 다시 돌리면 파일이 앱에 들어가요.

파일이 있으면 앱 시작 때 Firebase를 켜고 Remote Config를 읽어요(`FirebaseRemoteConfigGateway.makeIfAvailable`). 없으면 Remote Config 없이 서버 값만으로 동작해요. CI에는 파일을 두지 않아요(빌드·테스트는 서버 값만으로 해요). Remote Config 값은 플랫폼을 가리지 않으니 iOS 공지는 `platform: "IOS"`, iOS 규칙은 `platform: "IOS"`와 iOS 빌드 번호(`CFBundleVersion`)로 넣어요.

## 3. CI

- `.github/workflows/ci.yml`이 PR과 main push마다 `macos-26` 러너에서 `xcodegen generate` → `bash scripts/build.sh`(빌드 3종, 시뮬레이터용, 서명 없음) → `bash scripts/test.sh`(패키지 4개 단위 테스트, 가장 새 iPhone 시뮬레이터)를 돌려요.
- 작업 브랜치는 push만으로는 CI가 돌지 않아요. PR을 열어야 돌아요 (Xcode가 없는 환경이면 draft PR을 먼저 열어요).
- 실패하면 실행 화면의 Annotations에 요약이 나오고, 로그와 `.xcresult`가 `logs` 아티팩트로 올라가요.
- CI에는 `Secrets.xcconfig`가 없어요. 설정값이 필요한 테스트는 가짜 값을 써요.
- 레포 Settings › Rules › Rulesets의 main 규칙에서 Require status checks에 **빌드와 테스트**를 넣어 두면 CI가 실패한 PR은 머지할 수 없어요.
- 레포가 공개라 macOS 러너 사용 시간은 무료예요.

## 4. 콘솔 등록 (사람, 한 번)

로그인을 기기에서 확인하려면 콘솔에 iOS 앱을 등록해야 해요 (단위 2 전에 한 단계씩 안내해요).

- **카카오 Developers** (앱 설정 › 플랫폼 › iOS): 번들 ID `com.duriseo.ios`. 동의항목은 Android와 같아요(닉네임만, NFR-PRIV-01).
- **Google Cloud**: iOS OAuth 클라이언트(번들 ID `com.duriseo.ios`)를 같은 프로젝트에 만들어요. 서버가 검증하는 웹 클라이언트 ID는 Android와 같은 것을 써요.
- **Firebase**: iOS 앱 등록(단위 9).
- **AdMob**: iOS 앱 등록과 광고 단위 3개(단위 10). 메모 목록·기념일 목록은 **네이티브 고급형**, 전체 메뉴는 **배너**예요. 배너 단위의 **자동 새로고침은 끄기**로 해요 (한 화면에 있는 동안 광고를 바꾸지 않아요, FR-AD-04 AC1·Q-24). 개인정보 동의 메시지(UMP)는 만들지 않아요 (D-187). 값은 `Secrets.xcconfig`의 `DURISEO_ADMOB_*`에 넣어요.
- **Apple Developer Program**: 결제는 출시 단위에서 해요. 그 전에는 시뮬레이터와 무료 Apple ID로 개발해요.

## 5. 공개 레포 주의

이 레포는 공개예요. 커밋에 비밀값이나 비공개 설정값이 들어가면 지워도 기록에 남아요. 실수로 올렸으면 바로 그 키를 폐기하고 새로 발급해요.
