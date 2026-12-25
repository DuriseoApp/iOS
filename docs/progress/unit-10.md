# 단위 10: 광고·빌드

> 브랜치: `feat/10-ads` · PR: https://github.com/DuriseoApp/iOS/pull/19 · 상태: PR 완료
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

- CoreAds: `AdsSettings`(환경값 `\.adsSettings`, 기본 꺼짐), `AdInterleave`, `NativeAdSlots`(화면 `@State`, 자리별 받는 중·받음·실패), `NativeAdCardView`(UIKit `NativeAdView`, 한 줄·큰 카드), `NativeAdRow`·`NativeAdLargeCard`·`BannerAdBar`(SwiftUI), `AdsSDK.startIfEnabled`.
- SDK 13의 Swift 이름은 대부분 GAD 접두어가 없지만 `GADAdLoaderOptions`는 그대로다. 배너 크기는 `largeAnchoredAdaptiveBanner(width:)`(옛 `currentOrientation…`은 사용 중단).
- 앱: `AppContainer.adsSettings` → `RootView`에 환경값, 실행 때 `AdsSDK.startIfEnabled`. 미리보기·테스트는 기본값이라 광고가 없다.

## 리뷰 기록

| 회차 | Critical | Major | 비고 |
| --- | --- | --- | --- |
| 1 (리드 diff) | 0 | 0 | 리뷰어 없이 리드가 확인 (사용자 지시, 토큰 절약). 배너가 창에 붙기 전 배치면 요청을 놓칠 수 있어 `didMoveToWindow` 추가, 배너 광고 화면을 맨 위 화면에서 열게 고침, 사용 중단 API 교체 |

## 남은 일

- 맥에서 확인: Debug에서 메모 5개 뒤·10개 뒤 테스트 광고, 기념일 큰 카드(영상), 전체 메뉴 배너(받은 뒤 나타남, 앱 정보 카드가 가려지지 않음), 하위 화면에 배너 없음, NoAdsDebug에 광고 자리 없음, 비행기 모드에서 빈 자리 없음, VoiceOver가 "광고"를 먼저 읽는지, 큰 글씨
- 광고 카드·배너를 디자인 이미지(`SCR-MEMO-01--ad.png`, `SCR-ANNIV-01--ad.png`, `SCR-SET-01--ad.png`)와 비교하기
- AdMob 콘솔(사람): iOS 앱과 광고 단위 3개, 배너 자동 새로고침 끄기, `Secrets.xcconfig`의 `DURISEO_ADMOB_*` (`docs/SETUP.md` 4장). `app-ads.txt`와 App Store 개인정보("추적하지 않음")는 출시 단위
