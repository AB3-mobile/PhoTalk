# PhoTalk 구조

[English](#english)

## 전체 구성

| 구성 | 위치 | 역할 |
|---|---|---|
| Flutter 앱 | `app/` | 화면. 서버와 HTTP로 통신한다 |
| Flask 서버 | `backend/` | API, 인덱싱, 질의, 통계, 사진 처리 |
| 저장소와 외부 서비스 | MySQL, GraphRAG 결과 파일, OpenAI | 서버만 접근한다 |

앱과 서버는 HTTP API로만 연결하며 서로의 코드를 import하지 않는다. 호출 목록은 [INTEGRATION.md](INTEGRATION.md)에 있다.

## 앱 계층

의존 방향은 `features → domain ← data`다.

| 계층 | 들어가는 것 | 규칙 |
|---|---|---|
| `domain/` | 모델, Repository 인터페이스 | Dart 기본 라이브러리와 domain 안의 파일만 import한다 |
| `data/` | 인터페이스 구현인 `api/`, `mock/` | domain과 core를 사용하며 features는 import하지 않는다 |
| `features/` | 화면, 상태, 위젯 | data를 직접 import하지 않는다 |
| `core/` | 서버 주소, 색, 글자, 테마, 파일 끌어놓기 | domain, data, features를 import하지 않는다 |
| `main.dart` | 조립 | 사용할 구현을 골라 Provider로 넣는다 |

`features/`는 기능마다 폴더를 나눈다. 메뉴 이동과 공통 위젯 때문에 기능 폴더끼리는 서로 import할 수 있다.

## 서버 계층

| 계층 | 위치 | 역할 |
|---|---|---|
| 라우트 | `src/app.py` | 요청 처리, JSON 응답 |
| 로직 | `src/util/` | 파싱, 인덱싱, 질의, 통계, 사진 |
| 백그라운드 작업 | `src/util/jobs/` | 작업 상태, 인덱싱 파이프라인 |
| DB 접근 | `src/util/database/` | MySQL 읽기와 쓰기 |
| 설정 | `src/config/` | 경로, DB 접속 |
| 템플릿 | `parquet_template/` | GraphRAG 설정과 프롬프트 |

# English

PhoTalk consists of a Flutter app in `app/` and a Flask server in `backend/`. They communicate only through the HTTP API listed in [INTEGRATION.md](INTEGRATION.md). Only the server accesses MySQL, the GraphRAG output files and OpenAI.

## App layers

Dependencies point as `features → domain ← data`.

| Layer | Contents | Rule |
|---|---|---|
| `domain/` | Models, repository interfaces | Imports only Dart libraries and domain files |
| `data/` | Implementations in `api/` and `mock/` | Uses domain and core, never features |
| `features/` | Screens, state, widgets | Never imports data directly |
| `core/` | Server address, colors, text, theme, file drop | Never imports domain, data or features |
| `main.dart` | Assembly | Chooses implementations and provides them |

Feature folders may import each other for navigation and shared widgets.

## Server layers

| Layer | Location | Role |
|---|---|---|
| Routes | `src/app.py` | Requests and JSON responses |
| Logic | `src/util/` | Parsing, indexing, queries, statistics, photos |
| Background jobs | `src/util/jobs/` | Job state and the indexing pipeline |
| Database | `src/util/database/` | MySQL reads and writes |
| Config | `src/config/` | Paths and DB connection |
| Templates | `parquet_template/` | GraphRAG settings and prompts |
