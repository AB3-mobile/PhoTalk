# PhoTalk 작업 안내

[English](#english)

새 기능을 만들 때 어느 파일을 고치는지 정리한 문서다. 폴더 구조는 [루트 README](../README.md), 계층 규칙은 [ARCHITECTURE.md](ARCHITECTURE.md)를 본다.

## 화면 추가

1. `app/lib/features/<기능>/` 폴더를 만든다. 그 화면에서만 쓰는 위젯은 `widgets/`에 둔다.
2. 데이터는 `context.read<ChatroomRepository>()`처럼 domain의 인터페이스로 받는다.
3. 메뉴에서 열 화면이면 `features/menu/app_menu_drawer.dart`에 항목을 추가한다.
4. 여러 화면에서 쓰는 색과 글꼴은 `core/`에 둔다.

## 데이터 추가

| 순서 | 할 일 | 위치 |
|---|---|---|
| 1 | 모델과 `fromJson` 작성 | `domain/models/` |
| 2 | 인터페이스에 메서드 추가 | `domain/repositories/` |
| 3 | 서버 구현 | `data/api/`. POST 요청은 `api_post.dart`의 `apiPost` 사용 |
| 4 | 더미가 필요하면 JSON과 Mock 구현 | `assets/mock/`, `data/mock/` |
| 5 | Provider 등록 | `main.dart` |

기존 인터페이스에 메서드를 추가하면 그 인터페이스의 Api와 Mock 모두에 구현해야 컴파일된다. JSON 키 이름은 서버 응답 그대로 `fromJson`에서만 다룬다.

## 서버 API 추가

1. `backend/src/app.py`에 라우트를 추가한다.
2. 로직은 `src/util/`, DB 읽기와 쓰기는 `src/util/database/`에 둔다.
3. 인덱싱이나 LLM 호출처럼 바로 끝나지 않는 일은 `util/jobs/job_store.py`의 작업으로 실행한다. `/run-query-async`, `/message-upload`를 참고한다.
4. 테이블이 필요하면 `backend/db/schema.sql`을 고친다. 이미 있는 테이블은 건너뛰므로 구조 변경은 따로 적용한다.
5. 응답 모양을 앱의 `domain/models`와 맞추고 [INTEGRATION.md](INTEGRATION.md)에 추가한다.

## OpenAI 설정

| 바꿀 것 | 위치 |
|---|---|
| 모델 이름, API 키 | `backend/src/parquet/.env` |
| GraphRAG 설정 | `backend/parquet_template/src/prompts/settings.j2` |
| 프롬프트 | `backend/parquet_template/src/prompts/`, `src/configs/messenger.json` |
| 질의 응답 | `util/graphrag_query.py`, `util/graphrag_engine.py` |
| 키워드, 통계, 요약, 분위기 | `util/extract_statics.py`, `message_statics.py`, `message_summary.py`, `message_mood.py` |
| 아바타 이미지 | `util/avatar_generator.py` |

- API 키는 서버의 `.env`에만 둔다.
- `gpt-5` 계열은 `temperature`를 기본값 외로 지정할 수 없다.
- 임베딩 모델을 바꾸면 대화방을 다시 인덱싱해야 한다.

## 실행과 테스트

| 할 일 | 명령 |
|---|---|
| 앱 테스트 | `cd app && flutter test` |
| 앱 정적 분석 | `cd app && flutter analyze` |
| 서버 실행 | `cd backend && python src/app.py` |
| 샘플 대화 업로드 | `cd backend && python sample_data/upload_demo.py` |

## 협업 규칙

- 브랜치는 `<type>_<이슈번호>`, 이슈 제목은 `feat: …`, `refactor: …`, `docs: …` 형식이다.
- PR 본문에 `Closes #번호`를 적고 리뷰어를 지정한다.
- 더미 데이터에는 가짜 값만 쓴다.

# English

This guide shows which files to change when adding features. See the [root README](../README.md) for the layout and [ARCHITECTURE.md](ARCHITECTURE.md) for layer rules.

## Add a screen

1. Create `app/lib/features/<name>/`, with local widgets in `widgets/`.
2. Get data through domain interfaces, for example `context.read<ChatroomRepository>()`.
3. Add a menu item in `features/menu/app_menu_drawer.dart` if needed.

## Add data

1. Add a model with `fromJson` in `domain/models/`.
2. Add a method to an interface in `domain/repositories/`.
3. Implement it in `data/api/`, using `apiPost` for POST requests.
4. If dummy data is needed, add JSON to `assets/mock/` and a class to `data/mock/`.
5. Register the provider in `main.dart`.

## Add a server API

1. Add a route in `backend/src/app.py`.
2. Put logic in `src/util/` and database code in `src/util/database/`.
3. Run indexing or LLM work as a job through `util/jobs/job_store.py`.
4. Change `backend/db/schema.sql` if tables are needed. Existing tables are skipped, so apply structure changes separately.
5. Match the app models and update [INTEGRATION.md](INTEGRATION.md).

## AI settings

Model names and the API key are in `backend/src/parquet/.env`. GraphRAG settings and prompts are in `backend/parquet_template/src/`. Re-index chatrooms after changing the embedding model.

## Conventions

Branches are named `<type>_<issue number>`, and issue titles start with `feat:`, `refactor:` or `docs:`. Pull requests include `Closes #number` and a reviewer. Dummy data uses fake values only.
