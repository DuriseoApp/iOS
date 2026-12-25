# 단위 10: 광고·빌드

> 브랜치: `feat/10-ads` · PR: (draft 뒤 채움) · 상태: 진행 중
> 기준: PRD v0.24(D-193·D-195), SCREENS.md 공통 "광고"(캔버스 버전 53), API 변경 없음

## 범위

| ID | 내용 | 테스트 |
| --- | --- | --- |
| FR-AD-01 | 메모 목록 "전체 메모"에서 메모 5개마다 그 뒤에 한 줄 네이티브 카드. 핀 영역·SCR-MEMO-02에는 없음. 5개는 메모만 센다 | `AdInterleaveTests.everyFifthMemo`, `fewerThanFive` |
| FR-AD-02 | 기념일 목록: 다가오는 목록 아래, 지난 기념일 위 큰 네이티브 카드(이미지·영상). 다가오는 목록이 없으면 없음 | `NativeAdSlotsTests.failedStaysEmpty`(미디어 요청) |
| FR-AD-03 | 전체 메뉴(SCR-SET-01)만 아래 고정 적응형 배너. 하위 화면에는 없음 | 맥에서 확인 |
| FR-AD-04 AC1 | 받는 중·받지 못하면 자리 없음, 오류 안내 없음, 화면에 있는 동안 광고를 바꾸지 않음 | `appearsAfterLoad`, `keepsLoadedAd`, `failedStaysEmpty` |
| FR-AD-04 AC4, D-195 | Debug 테스트 광고, NoAdsDebug는 SDK 초기화·자리 없음, Release는 Secrets 값(하나라도 비면 끔) | `AdsSettingsTests.*`, `AppConfigTests.readsAdUnits` |
| D-193 | ATT·IDFA 없음, UMP 동의 팝업 없음 | (Info에 `NSUserTrackingUsageDescription` 없음) |
| SCREENS 공통 "광고" | "광고" 배지(`warning-50`/`warning-800`)를 낭독 맨 앞, AdChoices, 카드 `surface-50` | 맥에서 VoiceOver |

## 읽을 곳

| 묶음 | 문서·파일 | 위치 |
| --- | --- | --- |
| 공통 | `../Docs/docs/SCREENS.md` | 51행 공통 "광고", 204행(기념일), 245~248행(메모), 433행(메뉴) |
| 보드 | `../Docs/design/source/` | `AdDemoMemo.dc.html` 96~101, `AdDemoAnniversaries.dc.html` 77~83, `AdDemoMenu.dc.html` 177 |
| 코드 | CoreAds | `Packages/Core/Sources/CoreAds/*` |
| 코드 | 화면 | `FeatureMemo/MemoListScreen.swift`, `FeatureAnniversary/AnniversaryListScreen.swift`, `FeatureSettings/MenuScreen.swift` |
| 설정 | xcconfig·Info | `Config/{Debug,NoAdsDebug,Release}.xcconfig`, `project.yml` |

## 서버 연동

광고는 서버와 무관해요 (API 변경 없음).

## 결정

- SDK: Google Mobile Ads SPM 13.13.x (`upToNextMinor`). CoreAds만 SDK를 알고 Feature는 `NativeAdSlots`·`NativeAdRow`·`NativeAdLargeCard`·`BannerAdBar`만 쓴다.
- Debug는 Google 공개 iOS 테스트 ID(앱·네이티브·네이티브 영상·적응형 배너). NoAdsDebug는 앱 ID만 테스트 값(SDK가 앱 ID 없이 멈추지 않게, 초기화는 안 함)이고 단위 ID는 빈 값.
- Release 앱 ID가 비면 테스트 앱 ID로 채워 실행이 멈추지 않게 하고, 단위 ID가 하나라도 비면 광고를 끈다.
- 배너 자동 새로고침은 앱이 끌 수 없어서 AdMob 콘솔에서 끈다 (`docs/SETUP.md`).

## 다음 단계용 메모

-

## 리뷰 기록

| 회차 | Critical | Major | 비고 |
| --- | --- | --- | --- |

## 남은 일

-
