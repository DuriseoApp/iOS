# 단위 9-2: Remote Config

> 브랜치: `feat/9-remote-config` · PR: #18 · 상태: PR 완료 (머지 대기)
> 기준: PRD FR-APP-01 AC1·AC6, D-176~D-178, D-190 ①, API.md 3.7("Remote Config 값과 모양이 같다")·4.9 2~3단계
> 9-1은 머지됨 (#17). 진행 기록은 `archive/unit-9-1.md`

## 범위

| ID | 내용 | 테스트 |
| --- | --- | --- |
| FR-APP-01 AC6, D-178 | 실행 때 Remote Config 가져오기와 서버 조회를 동시에, 가져오기 간격 5분(12시간 캐시 안 씀), 실패하면 마지막으로 활성화한 값 | `AppOpsRemoteConfigTests.both`, `fetchFails` |
| D-190 ① | Remote Config도 3초까지만 기다리고, 늦게 도착하면 다시 고름 | `AppOpsRemoteConfigTests.late` |
| FR-APP-01 AC1, D-178 | 앱을 쓰는 중 값이 바뀌면(실시간 리스너 → 활성화, 실제로 바뀐 때만) 바로 다시 고름. 항목이 사라지면 떠 있던 팝업을 닫음 | `AppOpsRemoteConfigTests.realtime`, `AppPopupCoordinatorChangeTests.remoteChange`, `AppPopupStoreRemoteTests.liveChange` |
| D-178 | 두 곳 같은 `id`는 Remote Config 값, 순서는 Remote Config 목록 → 서버 목록 | 9-1 `AppPopupResolverTests.merge` |
| API.md 3.7 | Remote Config 값(`{"items":[…]}` JSON 문자열)을 서버 응답과 같은 파서로 읽음. 기간은 앱이 판단 | 9-1 `AppOpsJSONParserTests.*` |
| D-152 | 오픈소스 라이선스에 Firebase·Promises 추가 | `LicensesTests.catalog` |

## 결정

1. **Firebase 위치**: `DataRemote`가 `firebase-ios-sdk` 13.3.x의 `FirebaseCore`·`FirebaseRemoteConfig`만 쓴다. `FirebaseRemoteConfigGateway.makeIfAvailable()`이 앱의 `GoogleService-Info.plist`가 있을 때만 `FirebaseApp.configure()`하고, 없으면 `NoRemoteConfigGateway`(서버 값만).
2. **3초 뒤에도 가져오기 계속**: 실행 확인은 3초만 기다리고, 가져오기는 끝까지 둔다. 늦게 성공하면 `changes`로 알린다 (Android와 같음).
3. **값 읽기**: `configValue(forKey:).dataValue`를 9-1 파서에 그대로 넘긴다. 키 `app_notices`, `app_update_rules`.
4. **라이선스**: Remote Config가 끌어오는 것 중 이미 목록에 없던 Firebase(firebase-ios-sdk)와 Promises(FBLPromises)를 더했다.

## 사람이 할 일

- Firebase 콘솔에 iOS 앱 등록 → `GoogleService-Info.plist`를 `App/`에 두기 (`docs/SETUP.md` 2장)

## 리뷰 기록

| 회차 | Critical | Major | 비고 |
| --- | --- | --- | --- |
| 리드 자체 확인 | 0 | 0 | 첫 CI 초록불 (러너 부족으로 두 번 취소된 뒤). Firebase를 더해도 CI는 26분 |

## 남은 일

- 맥에서 확인: plist를 넣고 Remote Config 콘솔에 `app_notices`·`app_update_rules`(iOS) 값을 게시했을 때 실행·쓰는 중 바로 뜨는지, 값을 지우면 닫히는지, 비행기 모드 실행(마지막 값), plist 없이도 서버 값으로 뜨는지
