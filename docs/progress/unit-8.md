# 단위 8-2: 정보 (튜토리얼 다시 보기·문의하기·약관·오픈소스 라이선스·앱 정보)

> 브랜치: `feat/8-info` · PR: #16 · 상태: PR 완료 (머지 대기)
> 기준: PRD FR-SET-02 (AC1~AC3·AC5·AC6), D-150·D-152·D-154·D-155·D-159·D-169·D-170, Q-26 ①④, SCREENS SCR-SET-01 "정보"·SCR-SET-05
> 8-1(프로필)은 머지됨 (#15). 진행 기록은 `archive/unit-8-1.md`

## 범위

| ID | 내용 | 테스트 |
| --- | --- | --- |
| FR-SET-02 AC5, D-169 | 정보 첫 행 "튜토리얼 다시 보기": 메뉴를 닫고 캘린더 탭에서 튜토리얼 1단계부터 (오프라인도 같음) | `MenuInfoTests.tutorial` (캘린더 쪽 `.showTutorial`은 단위 4 테스트) |
| FR-SET-02 AC1·AC6, D-150, D-155 | 문의하기: `mailto:jucoding99@gmail.com`, 제목 "[둘이서 문의]", 본문 "앱 버전: …", "iOS 버전: …", "기기 모델: …" | `MenuInfoTests.contact` |
| D-150, D-159 | 메일 앱을 열지 못하면 다이얼로그 "메일 앱을 열 수 없어요" + 주소 상자 + [닫기] [복사]. [복사]는 복사하고 닫음, 스낵바 없음 | `mailUnavailable`, `dismissMail`, Preview `전체 메뉴 메일 앱 없음` |
| FR-SET-02 AC2, D-154 | "이용약관 · 개인정보처리방침" 한 행 → 개인정보처리방침 페이지 | `MenuInfoTests.terms` |
| FR-SET-02 AC3, D-152 | SCR-SET-05: 라이브러리 이름순 + 글꼴 두 행(SIL OFL 1.1) 끝, 누르면 펼침·다시 누르면 접힘, 접근성 "펼쳐짐"·"접힘" | `MenuInfoTests.licenses`, `LicensesTests.*`, Preview `SCR-SET-05 목록`·`펼침` |
| FR-SET-02 AC6, Q-26 ①, D-170 | 앱 정보 카드: 로고·"둘이서"·"버전 1.0.0 (100)"만. 목록 끝에서 함께 스크롤, 짧으면 화면 맨 아래 | `MenuInfoTests.appInfo` |

## 읽을 곳

| 묶음 | 위치 |
| --- | --- |
| 요구 | `../Docs/docs/PRD.md` FR-SET-02 (525~532행), D-150~D-155 (865~870행), D-169·D-170, Q-26 |
| 화면 | `../Docs/docs/SCREENS.md` SCR-SET-01 "정보" (427~432행), SCR-SET-05 (519~528행) |
| 보드 | `../Docs/design/source/Menu.dc.html` 129~210행 (정보·앱 정보 카드·메일 다이얼로그), `OpenSourceLicenses.dc.html` |
| 디자인 규칙 | `../Docs/design/design-system.md` "앱 정보 카드 상태"(436행), "오픈소스 라이선스 목록"(443행) |
| 코드 | `FeatureSettings/MenuStore.swift`·`MenuScreen.swift`·`Info/`, `FeatureMain/MenuFlowView.swift`·`RootView.swift`·`MainFlowView.swift`, `CoreDesignSystem/Components/DuriseoDialog.swift` |

## 결정

1. **라이선스 목록**: Swift Package로 연결하는 GRDB·GoogleSignIn·KakaoOpenSDK와 그것이 끌어오는 AppAuth·AppCheck·GTMAppAuth·GTMSessionFetcher·GoogleUtilities·Alamofire, 모두 9개. 각 저장소의 LICENSE 전문을 `FeatureSettings/Resources/licenses.json`에 넣었다. 글꼴은 앱에 넣은 OFL 파일 전문. 의존성이 바뀌면 이 파일도 고친다.
2. **문의 메일**: `mailto:`를 연다. 메일 앱이 없어 열지 못하면(`openURL` 실패) 다이얼로그. 기기 모델은 식별자(예: iPhone15,2).
3. **다이얼로그 부품**: `DuriseoDialogContent`에 주소 상자(`detail`)와 왼쪽 버튼 문구(`cancelTitle`)를 더했다. 기존 다이얼로그는 그대로.
4. **튜토리얼 다시 보기**: 메뉴 닫힘 결과 `.replayTutorial` → 루트가 숫자를 올리고 → 메인이 쌓인 화면을 닫고 캘린더 탭으로 바꾼 뒤 `.showTutorial`.

## 리뷰 기록

| 회차 | Critical | Major | 비고 |
| --- | --- | --- | --- |
| 리드 자체 확인 | 0 | 0 | 첫 CI: 공개 함수 기본값에 내부 `Bundle.module`을 써서 빌드 실패 → 고침. 두 번째 CI 초록불 |

## 남은 일

- 맥에서 확인: 튜토리얼 다시 보기(메모 탭·알림 목록에서 메뉴를 열었을 때도), 문의 메일(메일 앱 있음·지움), 약관 페이지, 라이선스 목록 펼침, 앱 정보 카드 위치(짧은 메뉴·긴 메뉴)
- 정보 묶음·SCR-SET-05를 디자인 이미지와 비교하기
