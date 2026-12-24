# 단위 8-1: 프로필 (이름·사진)

> 브랜치: `feat/8-profile` · PR: #15 · 상태: PR 완료 (머지 대기)
> 기준: PRD (FR-AUTH-07, D-146~D-149, D-153, D-157), SCREENS.md SCR-SET-04, API.md 3.1·8.1
> 단위 8은 사용자 결정(2026-12-24)으로 8-1(프로필)과 8-2(정보 묶음)로 나눴다

## 범위

| ID | 내용 | 테스트 |
| --- | --- | --- |
| FR-AUTH-07 AC2 | 이름 변경 → `PATCH /me {nickname}` 응답을 기기에 저장 | `ProfileRepositoryTests.nickname`, `ProfileEditStoreTests.saveName` |
| FR-AUTH-07 AC3 | 앨범·카메라 사진 → `PUT /me/profile-image` 뒤 `GET /me`. 상대 화면 아바타(캘린더·메모 핀 카드·전체 메뉴)에 사진 | `ProfileRepositoryTests.upload`, `ProfilePhotoKey` 테스트 |
| FR-AUTH-07 AC4 | 사진이 없거나 받지 못하면(404) 글자 아바타 | `ProfileRepositoryTests.photoMissing` |
| FR-AUTH-07 AC5 | [기본 이미지로 변경] 저장 → `DELETE /me/profile-image` | `ProfileEditStoreTests.deletePhoto`, `defaultWithoutPhoto` |
| FR-AUTH-07 AC6 | 저장 순서 이름 → 사진, 중간 실패 시 멈춤·화면에 머묾·바뀐 것만 다시, 공백 이름 오류, 10자 제한 | `saveOrder`, `partialFailure`, `nameFailure`, `blankName`, `nameLimit`, `whitespaceOnly` |
| FR-AUTH-07 AC7 | 10MB 초과·JPEG/PNG 아님 문구 (고를 때, 서버 413·415도 같음) | `ProfileRulesTests.check`, `tooLarge`, `badType`, `serverRejects`, `ProfileAPITests.tooLarge` |
| FR-AUTH-07 AC8 | 로그인 계정 줄 (Google/카카오/게스트/Google · 카카오) | `ProfileRulesTests.accountLabel`, `ProfileEditStoreTests.accountLine` |
| FR-AUTH-07 AC9 | 사진 시트: 앨범은 시스템 사진 선택기, 카메라는 시스템 카메라. 카메라 없으면 [사진 찍기] 숨김 | `sheet`, `noCamera` |
| D-153 | 25MP 넘으면 비율 유지해 줄여 올림 | `ProfileRulesTests.fittedSize` |
| SCR-SET-04 | 기본, 이름 비움, 사진 시트, 사진 오류, 게스트, Google · 카카오 | Preview `SCR-SET-04 *` |
| SCR-SET-01 | 프로필 카드 [내 프로필 수정] 두 칸 버튼, 내 아바타 연필 배지 → SCR-SET-04 (D-149) | `MenuProfileCardTests.editProfile` |
| API | `PATCH /me`, `PUT·DELETE /me/profile-image`, `GET /users/{id}/profile-image?v=` | `ProfileAPITests.*` |

## 읽을 곳

| 묶음 | 문서·파일 | 위치 |
| --- | --- | --- |
| 요구 | `../Docs/docs/PRD.md` | FR-AUTH-07 (244~253행), D-146~D-149·D-153 (861~868행) |
| 화면 | `../Docs/docs/SCREENS.md` | SCR-SET-04 (502~517행) |
| 보드 | `../Docs/design/source/ProfileEdit.dc.html`, `Menu.dc.html` 40~76행 | 이미지 `design/screens/SCR-SET-04*.png` |
| API | `../Docs/docs/API.md` | 3.1 표 151~154행, 8.1 (893행~), 5장 413·415 |
| 코드 | `Packages/Feature/Sources/FeatureSettings/Profile/`, `MenuScreen.swift`, `Core/.../DuriseoAvatar.swift`, `Data/.../Profile/` | |

## 서버 연동

| API | 개발 서버 배포 여부 | 확인 |
| --- | --- | --- |
| `PATCH /me`, `PUT·DELETE /me/profile-image`, `GET /users/{id}/profile-image` | 배포됨 (Android 단위 8에서 사용) | 가짜 `URLProtocol` 테스트. 실제 서버는 맥에서 확인 |

## 결정

1. **카메라 권한 (사용자 결정 2026-12-24)**: iOS는 카메라를 열 때 시스템이 권한을 꼭 묻는다. `NSCameraUsageDescription` = "프로필 사진을 찍을 때 카메라를 써요". PRD AC9("카메라 권한을 요청하지 않는다")와 다른 iOS 차이라 PLAN "Docs 후속"에 올렸다.
2. **HEIC**: 사진 선택기를 `preferredItemEncoding: .compatible`로 열어 HEIC를 JPEG로 받는다. 그다음 앞 바이트(JPEG·PNG)와 10MB를 검사한다 (D-147). PLAN "Docs 후속"에 올렸다.
3. **사진 바이트 저장**: 받은 사진(서버가 긴 변 512px JPEG로 줄임)은 GRDB `profile_photo` 표(v7)에 사람마다 한 장. 로그아웃·초기화의 `clearAll`이 같이 지운다. 키는 `userId`+`profileImageVersion`.
4. **아바타 사진**: `DuriseoAvatar(photo:preview:label:)`. 앱이 루트에서 `\.profilePhotos`에 `ProfileRepository.photo`를 넣는다. Preview·테스트는 글자 아바타.
5. **사진 단계 뒤 다시 읽기**: 204라 `GET /me`로 새 버전을 읽고, 오프라인이 아닌 실패면 한 번 더 (Android와 같음). 다시 읽기 실패는 쓰기 실패가 아니다.
6. **서버가 사진을 거부(413·415)** 하면 고른 사진을 버리고 원래 모습으로 (같은 사진으로는 다시 실패, Android와 같음).
7. **로그**: Debug 로그에서 multipart 요청 본문과 `image/*` 응답 본문은 크기만 남긴다.

## 다음 단계용 메모

- Domain `Profile/Profile.swift`: `ProfilePhotoKey`, `ProfileRepository`, `ProfileRules`(이름·사진 검사·25MP·계정 줄)
- Data: `ProfileAPI`(multipart), `APIClient.data(_:)`, `ProfilePhotoStore`(v7), `ProfileRepositoryImpl`, `MeRepositoryImpl.saveWritten`
- Feature: `FeatureSettings/Profile/` (Store·Screen·View·`PickedPhoto`/`LivePhotoPreparer`), 메뉴 `.tapEditProfile`→`.openProfileEdit`
- `.task(id:)`는 쓰지 않는다 (iOS 17 Release 링크 문제). 아바타는 `onAppear`+`onChange`

## 리뷰 기록

| 회차 | Critical | Major | 비고 |
| --- | --- | --- | --- |
| 리드 자체 확인 | 0 | 0 | 첫 CI: 빌드 3종 성공, `FeatureSettingsTests`의 가짜 객체에 `@testable import FeatureSettings`가 빠져 컴파일 실패 → 고침. 러너 부족으로 여러 번 취소된 뒤 돈 CI에서 테스트 도우미 `waitUntil`의 메인 액터 표시가 빠져 컴파일 실패 → 고침. 마지막 CI 초록불 |

## 남은 일

- 맥에서 확인: 앨범·카메라(권한 안내), HEIC 사진, 큰 사진 줄이기, 저장 뒤 캘린더·메모·전체 메뉴 아바타, 상대 기기에서 사진·이름
- 프로필 수정 화면을 디자인 이미지(`SCR-SET-04*.png`)와 비교하기
