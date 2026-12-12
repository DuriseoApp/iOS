---
name: add-api
description: API.md의 경로 하나를 앱에 연결한다 (DTO, URLSession 호출, 오류 변환, 리포지토리, 기기 저장, 테스트). "GET /memos 연결해줘", "API 하나 추가" 같은 요청이나 /dev-unit 중 서버 호출이 필요할 때 쓴다.
---

# API 연결

API.md에 있는 경로만 연결한다. 경로·필드·오류 코드가 문서에 없거나 서로 다르면 **추측하지 말고 멈추고 보고한다.**

## 1. 기준 읽기

1. `../Docs/docs/API.md`의 그 경로: 메서드, 경로, 요청·응답 필드와 타입, null 여부, 페이지(`{items, nextCursor}`), 오류 코드, 권한 규칙(R-), 흐름(4장)이 있으면 그 순서.
2. 1.1 응답 형식: 성공 본문에 봉투가 없다. 목록은 `{items}` 또는 `{items, nextCursor}`, 내용 없는 성공은 204, 오류는 `{code, message, details, traceId}`.
3. 1장 공통 요청 헤더(iOS 값 D-194)는 공용 클라이언트가 모든 요청에 붙인다. 경로마다 따로 붙이지 않는다.
4. 오프라인에서 보여야 하는지(NFR-OFF-01). iOS는 동기화 신호가 없으니 다시 불러오는 때는 `docs/ARCHITECTURE.md` 2장을 따른다.
5. iOS가 부르지 않는 경로(`PUT /me/devices`, D-191)는 연결하지 않는다.

## 2. DataRemote

- DTO: `struct <이름>DTO: Decodable, Sendable` (요청은 `Encodable`). 프로퍼티 이름·타입은 API.md 그대로. 일시는 문자열로 받아 매퍼에서 `Date`로, 날짜는 `LocalDate`로 바꾼다. 응답의 모르는 필드는 무시하고, null이 올 수 있는 필드는 옵셔널.
- 호출: 그 도메인의 `<도메인>API`에 메서드 하나. 경로는 `/api/v1/…` 그대로. 204는 본문을 읽지 않는다.
- 오류: 공용 클라이언트가 오류 본문을 `ApiError(code, details, traceId)`로 바꾸고 네트워크 오류는 `.offline`으로 바꾼다. 새 `code`를 쓰면 API.md 5장에 있는지 확인하고 `ErrorCode`에 넣는다.
- 토큰·개인 정보를 Release 로그에 찍지 않는다. Debug 빌드는 요청·응답 전체를 남겨도 된다.

## 3. Domain

- 화면이 쓰는 모델이 없으면 `Domain`에 만든다 (DTO와 분리, `Sendable` 값 타입). 리포지토리 프로토콜에 메서드를 추가한다.
  - 읽기: `func observe…() -> AsyncStream<…>` + `func refresh…() async`
  - 쓰기: `func create/update/delete…() async -> Result<…, DataError>` (또는 단위 1에서 정한 형식)

## 4. DataRepository, DataLocal

- 읽기: refresh가 API를 부르고 결과를 기기 저장소에 한 번에 저장한다. 범위 조회는 그 범위를 지우고 새로 넣는다. 화면은 저장소 흐름만 본다.
- 쓰기: `runOnlineWrite`로 감싼다. 오프라인이면 API를 부르지 않고 `.offline`을 돌려준다 (NFR-OFF-02). 성공하면 응답을 기기 저장소에 반영한다. 낙관적 갱신은 하지 않는다.
- 404는 기기 저장소에서도 그 행을 지운다.
- 저장소 모델이 없으면 `DataLocal`에 만든다. 스키마가 바뀌면 마이그레이션을 추가한다 (출시 전에는 지우고 다시 만들어도 되고, 출시 후에는 마이그레이션 필수).
- 새 리포지토리는 `App`의 `AppContainer`에서 만든다.

## 5. 테스트

- DataRemote (가짜 `URLProtocol`): 요청 메서드·경로·헤더·본문 필드, 성공 파싱, 오류 본문 → `ApiError(code)`, 204 처리, 네트워크 오류 → `.offline`.
- DataRepository (가짜 remote + 메모리 저장소): refresh 후 흐름 값, 쓰기 성공 시 저장소 반영, 오프라인 쓰기 거부, 404 시 기기 삭제.
- 테스트 표시 이름에 FR·AC 또는 API 경로를 넣는다.

## 6. 확인

- [ ] 필드·경로·오류 코드가 API.md와 글자까지 같다
- [ ] 화면이 서버 응답을 직접 쓰지 않는다 (기기 저장소 경유)
- [ ] 오프라인 쓰기를 실행하지 않는다
- [ ] 토큰·개인 정보가 Release 로그에 없다
- [ ] `bash scripts/test.sh Data Domain`
