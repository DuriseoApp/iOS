# 단위 9-1: 운영 팝업 (서버 값)

> 브랜치: `feat/9-app-popups` · PR: #17 · 상태: PR 완료 (머지 대기)
> 기준: PRD FR-APP-01·02, D-176~D-183, D-190, D-191, Q-21·Q-23·Q-26, SCREENS SCR-APP-01·02, API.md 1.1(426 details)·3.7·4.9·R-20
> 사용자 결정(2026-12-25): 단위 9를 9-1(서버 값)과 9-2(Remote Config)로 나눔. App Store ID는 설정값, 비면 App Store 검색. Firebase iOS 앱 등록은 9-2 전에 사용자가

## 범위

| ID | 내용 | 테스트 |
| --- | --- | --- |
| FR-APP-01 AC1·AC5 | 공지: 기간·플랫폼 거르기, 두 곳 같은 id 하나로(Remote Config 우선, 9-1은 서버만), 한 번에 하나 | `AppPopupResolverTests.noticeActive`, `merge`, `order` |
| FR-APP-01 AC2, D-179 | 앱을 막는 공지는 닫히지 않음(iOS 버튼 없음), 알리는 공지 [확인]·[오늘 하루 안 보기] | `AppPopupStoreTests.launchAndConfirm`, `hideToday`, `block`, `AppPopupCoordinatorTests.*` |
| FR-APP-01 AC3·AC4, D-181, D-183 | 링크 버튼(https만), 기본 이미지 4종, 웹 이미지, 이미지만 넣은 팝업, 값 거르기 | `AppOpsJSONParserTests.*`, `imageParse` |
| FR-APP-01 AC6·AC7, D-190 ③④ | 서버 3초, 실패하면 떠 있는 서버 공지 유지, 받은 목록에 없으면 닫기, 링크 복귀 한 번 건너뛰기 | `AppOpsRepositoryTests.*`, `keepOnServerFailure`, `closeWhenGone`, `linkReturn` |
| FR-APP-02 AC1·AC4·AC5 | 규칙 판단(빌드 5종·OS·플랫폼), 강제 먼저, 강제는 숨기지 못함 | `ruleMatches`, `hidden`, `order` |
| FR-APP-02 AC2·AC3, Q-26 ②③ | 강제는 [업데이트] 한 칸, 권장은 [업데이트] + [오늘 하루 안 보기 \| 닫기]. [업데이트]는 App Store 앱 페이지(ID 없으면 검색) | `AppPopupStoreTests.update` |
| FR-APP-02 AC6·AC7, D-180, D-190 ② | 426 → 지금 화면 위 강제 팝업, 기본 문구·update 이미지, 공통 오류 스낵바 없음, 서버 목록에 규칙이 없을 때만 닫기 | `AppOpsAPITests.forceUpdate`, `boxReplays`, `forced`, `signalDefaults`, `forcedLifetime` |
| Q-23 | 웹 이미지는 띄우기 전에 받기(실행 때 합쳐 3초), 못 받으면 문구만 | `imageFails` |
| D-178 | 모든 화면 위(로그인 전, 전체 메뉴, 시트): 앱 창 위 별도 창 | 맥에서 확인 |
| SCR-APP-01·02 | Preview: 앱을 막는 공지 iOS·링크, 알리는 공지·이미지 없음, 본문이 길 때, 강제 iOS·기본 문구, 권장 | Preview |

## 읽을 곳

| 묶음 | 위치 |
| --- | --- |
| 요구 | `../Docs/docs/PRD.md` FR-APP-01·02 (538~558행), D-176~D-183 (891~898행), D-190·D-191, Q-21·Q-23·Q-26 |
| 화면 | `../Docs/docs/SCREENS.md` SCR-APP-01 (556행~), SCR-APP-02 (598행~), 공통 "iOS 차이" |
| 디자인 | `../Docs/design/design-system.md` "공지·업데이트 팝업", `design/illustrations/popup-*.svg`, 요청서 `design/change-requests/prd-v0.24.md` 2·3번(iOS 그림, 요청 중) |
| API | `../Docs/docs/API.md` 1.1 표(426 details), 3.7 (564~660행), 4.9 (787행~), R-20 |
| Android | `../Android` `domain/appops/*`, `data/remote/appops/AppOpsJsonParser.kt`, `feature/appops/AppPopupViewModel.kt` (동작 맞추기 참고) |

## 결정

1. **모든 화면 위**: 앱 창 위에 `windowLevel = .alert + 1` 창을 하나 두고 팝업이 있을 때만 보인다 (`AppPopupPresenter`). 전체 메뉴(fullScreenCover)·사진 선택기 위에도 뜬다.
2. **App Store**: `Secrets.xcconfig`의 `DURISEO_APP_STORE_ID` → Info `DuriseoAppStoreID`. 있으면 `itms-apps://apps.apple.com/app/id…`, 비면 App Store에서 "둘이서" 검색 (사용자 결정).
3. **426**: `APIClient`가 어느 요청이든 426 `APP_VERSION_UNSUPPORTED`를 받으면 `ForceUpdateSignalBox`에 넣고 오류는 그대로 던진다. 이 오류는 스낵바 문구가 없다(`snackbarMessage` nil). details의 제목·본문·이미지 조합이 D-183에 맞지 않으면 기본 문구로.
4. **오늘 하루 안 보기**: `UserDefaults`(기기 단위)라 로그아웃·탈퇴로 지우지 않는다.
5. **웹 이미지**: 인증·공통 헤더 없는 별도 세션으로 받아 메모리에만 둔다.
6. **앱을 막는 공지(iOS)**: 버튼 없이(링크가 있으면 링크만) 문구만. 디자인 요청서 그림이 나오면 비교.

## 리뷰 기록

| 회차 | Critical | Major | 비고 |
| --- | --- | --- | --- |
| 리드 자체 확인 | 0 | 0 | 첫 CI: 메인 액터 클래스의 시간 상수를 다른 곳 기본값에 써서 빌드 실패 → `nonisolated`로 고침. 두 번째 CI 초록불. 팝업이 열릴 때 화면 낭독기 알림을 더함 |

## 남은 일

- 맥에서 확인: 개발 서버 관리자 API로 공지·규칙 넣고 실행·돌아올 때, 오늘 하루 안 보기, 링크 열고 돌아오기, 강제·권장, 426(빌드 번호 낮춘 규칙), 전체 메뉴·사진 선택기 위에 뜨는지
- 디자인 이미지(`SCR-APP-01*`, `SCR-APP-02*`, iOS 그림은 요청 중)와 비교
