# PhoTalk

[English](#english)

PhoTalk은 지식 그래프로 메신저 대화와 사진을 시각화하는 모바일 앱이다. 3-1 고급 모바일 프로그래밍 팀 프로젝트다.

## 주요 기능

| 메뉴 | 내용 |
|---|---|
| 데이터 수집 | 카카오톡 대화와 인물 사진을 추가하고 지식 그래프를 만든다 |
| 지식 그래프 보기 | 대화에서 뽑은 인물과 주제의 연결을 그래프로 본다 |
| 사진 추가 | 만든 그래프에 인물 사진을 추가한다 |
| 멤버 | 대화방 참여자와 송수신 통계, 관계, 설명, 키워드를 본다 |
| 히스토리 | 월별 요약, 연락처, 키워드를 본다 |
| 검색 | 자연어로 질문하고 근거 원문을 확인한다 |

## 구성

```
PhoTalk/
├─ app/                      Flutter 앱
│  ├─ pubspec.yaml           패키지 목록
│  ├─ assets/mock/           더미 JSON
│  ├─ test/                  위젯 테스트
│  ├─ android/ ios/ web/ windows/ macos/ linux/
│  └─ lib/
│     ├─ main.dart           앱 시작점, Provider 등록
│     ├─ core/               서버 주소, 색, 글자, 테마, 파일 끌어놓기
│     ├─ domain/
│     │  ├─ models/          데이터 모양
│     │  └─ repositories/    데이터를 가져오는 인터페이스
│     ├─ data/
│     │  ├─ api/             Flask 서버 통신
│     │  └─ mock/            더미 JSON 구현
│     └─ features/           화면
│        ├─ start/           시작
│        ├─ menu/            공통 메뉴
│        ├─ collect/         데이터 수집, 수집 확인, 그래프 구축
│        ├─ graph/           지식 그래프 보기
│        ├─ photo/           사진 추가
│        ├─ people/          멤버
│        ├─ history/         히스토리
│        └─ search/          검색
├─ backend/                  Flask 서버
│  ├─ src/
│  │  ├─ app.py              서버 시작점, API 라우트
│  │  ├─ util/               파싱, 인덱싱, 질의, 통계, 사진, DB
│  │  ├─ config/             설정
│  │  └─ parquet/.env        API 키, DB 정보. 직접 만든다
│  ├─ parquet_template/      GraphRAG 설정, 프롬프트 템플릿
│  ├─ db/schema.sql          MySQL 테이블
│  ├─ sample_data/           테스트용 가짜 대화, 사진, 업로드 스크립트
│  ├─ user_data/             서버가 만드는 사용자 데이터
│  ├─ PhoTalk_venv/          Python 가상환경. 직접 만든다
│  └─ requirements.txt       Python 패키지 목록
└─ docs/                     구조, 작업 안내, 서버 연결 문서
```

## 문서 목록

| 문서 | 내용 |
|---|---|
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | 앱과 서버의 계층 구조, 의존 방향 |
| [docs/GUIDE.md](docs/GUIDE.md) | 화면, 데이터, API를 추가하는 방법 |
| [docs/INTEGRATION.md](docs/INTEGRATION.md) | 앱과 서버 연결, API 대응표 |
| [app/README.md](app/README.md) | 앱 실행과 테스트 |
| [backend/sample_data/README.md](backend/sample_data/README.md) | 테스트용 대화와 업로드 스크립트 |
| [backend/sample_data/people/README.md](backend/sample_data/people/README.md) | 테스트용 인물 사진과 얼굴 매칭 |
| [backend/user_data/README.md](backend/user_data/README.md) | 서버가 만드는 사용자 데이터 폴더 |
| [backend/parquet_template/README.md](backend/parquet_template/README.md) | GraphRAG 설정, 프롬프트 템플릿 |
| [backend/src/util/README.md](backend/src/util/README.md) | 서버 로직 파일별 역할 |
| [backend/src/util/database/README.md](backend/src/util/database/README.md) | DB 읽기, 쓰기 모듈 |
| [backend/src/util/jobs/README.md](backend/src/util/jobs/README.md) | 백그라운드 작업 모듈 |

## 직접 설치할 것 한눈에 보기

처음 한 번만 하면 되는 것들이다. 자세한 명령은 아래 "개발 환경"에 있다.

| 항목 | 용도 | 비고 |
|---|---|---|
| Git | 코드 받기 | |
| Flutter SDK | 앱 실행 | `C:\src\flutter`, Path 등록 |
| Chrome | 앱 실행·확인 | `flutter run -d chrome` |
| Windows 개발자 모드 | 플러그인 빌드에 필요한 심볼릭 링크 | `start ms-settings:developers` 에서 켠다 |
| Python 3.11 | 서버 실행 | |
| MySQL | 서버 DB | `backend/db/schema.sql` 적용 |
| OpenAI API 키 | 인덱싱(그래프 생성) | `backend/src/parquet/.env`의 `LLM_API_KEY` |

Flutter 패키지(`provider`, `http`, `google_fonts`, `file_picker`, `desktop_drop`, `shared_preferences`)는 `app` 폴더에서 `flutter pub get` 한 번이면 설치된다. 따로 `pub add` 할 필요 없다. 서버 패키지는 가상환경을 켠 뒤 `pip install -r requirements.txt` 로 설치한다.

## 실행 방법

터미널 두 개를 쓴다. 대화방 추가(미리보기)와 그래프 구축은 서버가 필요하다.

**터미널 A: 서버** (`backend` 폴더)
```
cd backend
source PhoTalk_venv/Scripts/activate      # PowerShell: PhoTalk_venv\Scripts\activate
python src/app.py
```
프롬프트 앞에 `(PhoTalk_venv)`가 보여야 한다. 가상환경을 켜지 않고 실행하면 GraphRAG 버전이 달라 인덱싱이 실패한다. 터미널을 새로 열 때마다 다시 활성화한다.

**터미널 B: 앱** (`app` 폴더)
```
cd app
flutter pub get          # 처음이나 pubspec.yaml이 바뀐 뒤에만
flutter run -d chrome
```

- 모바일 화면처럼 보려면 Chrome에서 `F12` → `Ctrl+Shift+M` 으로 기기 모드를 켜고 402×874 로 맞춘다.
- 실행 중 `r`은 hot reload, `R`은 hot restart, `q`는 종료다. 패키지를 추가하거나 상태 구조를 바꾼 뒤에는 끄고 다시 실행한다. `Ctrl+C` 후 "일괄 작업을 끝내시겠습니까 (Y/N)?"가 나오면 `Y`를 입력한다.
- 앱은 기본으로 서버에서 데이터를 가져온다. 더미 구현은 대화방, 관계, 통계, 검색에만 있으며 바꾸는 방법은 [app/README.md](app/README.md)를 본다.
- 안드로이드 에뮬레이터는 `flutter run -d emulator-5554` 로 실행하고 서버 주소는 `10.0.2.2`로 자동 설정된다. 파일 선택에는 에뮬레이터에 대화 파일이 있어야 하므로 파일을 에뮬레이터 창에 끌어다 놓아 Downloads에 넣는다.

**앱 사용 순서**: 시작하기 → 데이터 수집(`+ 대화방 추가`로 카카오톡 `.txt` 선택, 또는 파일을 창에 끌어다 놓기) → 다음 → 수집 확인 → 그래프 만들기. 사진은 선택 사항이다. "그래프 만들기"를 눌러야 서버에 업로드되고 인덱싱이 시작된다. 인덱싱에는 OpenAI 호출 비용이 든다.

## 데모 한 번에 돌리기

서버에 샘플 대화를 올려 인덱싱하고, 앱에서 참여자와 아바타를 보는 순서다. 처음 한 번은 아래 "개발 환경"의 Flutter 설치와 서버 준비(패키지, MySQL, `.env`)를 끝내 둔다.

1. 서버를 켠다 (터미널 A, `backend` 폴더, 가상환경 활성화 상태)
   ```
   python src/app.py
   ```
2. 샘플 대화를 올린다 (터미널 B, `backend` 폴더). OpenAI 호출 비용이 조금 든다(샘플 기준 약 $0.2).
   ```
   python sample_data/upload_demo.py
   ```
   서버 터미널에 `[JOB][pipeline] SUCCESS` 가 뜰 때까지 기다린다.
3. 앱을 실행한다 (터미널 C, `app` 폴더)
   ```
   flutter run -d chrome
   ```
   시작하기를 누른 뒤 왼쪽 위 메뉴에서 멤버를 연다. 데모 동아리방과 참여자 3명이 보이면 성공이다.

질문 검색 등 서버만 따로 확인하는 방법은 [backend/sample_data/README.md](backend/sample_data/README.md), 앱 쪽 자세한 설명은 [app/README.md](app/README.md) 를 본다.

## 개발 환경

### Flutter (app/)

Windows 기준이다. Git이 설치돼 있어야 한다.

**2번(환경 변수 설정)은 반드시 PowerShell에서** 실행해야 한다 (Git Bash에서는 동작하지 않는다). 나머지는 PowerShell/Git Bash 어느 쪽이든 되지만 명령 문법이 다르니 각 단계에 적힌 표기를 따른다.

1. Flutter SDK 설치 (한글·공백 없는 경로 `C:\src\flutter`에 받는다. `--depth 1`은 최신 버전만 받는다)

   PowerShell 또는 Git Bash 중 쓰는 쪽 하나만 실행한다. PowerShell에서는:
   ```
   git clone https://github.com/flutter/flutter.git -b stable --depth 1 C:\src\flutter
   ```
   Git Bash에서는 경로를 `/c/src/flutter`로 쓴다:
   ```
   git clone https://github.com/flutter/flutter.git -b stable --depth 1 /c/src/flutter
   ```
   받다가 중단했다면 폴더를 지우고 다시 받는다. (PowerShell: `Remove-Item -Recurse -Force C:\src\flutter`, Git Bash: `rm -rf /c/src/flutter`)

2. 환경 변수 Path에 Flutter를 추가한다 (**PowerShell 전용**)
   ```
   $p = [Environment]::GetEnvironmentVariable("Path", "User")
   [Environment]::SetEnvironmentVariable("Path", "$p;C:\src\flutter\bin", "User")
   ```
   **VS Code(또는 터미널)를 완전히 종료했다가 다시 켠다.**

3. 설치 확인 (처음에는 Dart SDK를 받는다)
   ```
   flutter doctor
   ```
   `Flutter` 항목이 ✓면 된다. Android·Visual Studio 항목의 ✗는 실행 방법에 따라 필요할 때만 해결한다.

4. Windows 개발자 모드를 켠다 (플러그인 패키지 빌드에 필요하다. 안 켜면 `Building with plugins requires symlink support` 오류가 난다)
   ```
   start ms-settings:developers
   ```
   열린 설정 창에서 개발자 모드를 켠다 (PowerShell에서 실행).

5. 레포를 받고 의존 패키지를 설치한다
   ```
   cd app
   flutter pub get
   ```

6. 실행한다 (가장 쉬운 방법은 Chrome)
   ```
   flutter run -d chrome
   ```
   폰이나 에뮬레이터로 실행하려면 Android Studio를 설치해 에뮬레이터를 만들거나, 폰을 USB로 연결한 뒤 `flutter devices`로 기기를 확인하고 `flutter run`을 실행한다.

처음부터 새로 만들 때만 아래 명령을 쓴다 (`app/`에 이미 `android/`, `ios/`가 있으면 필요 없다).
```
cd app
flutter create --project-name photalk --org com.ab3 .
```

### 서버 (backend/)

1. Python 3.11 가상환경(`PhoTalk_venv`)을 만들고 패키지를 설치한다.
   ```
   cd backend
   python -m venv PhoTalk_venv
   PhoTalk_venv\Scripts\activate        # Git Bash: source PhoTalk_venv/Scripts/activate
   pip install -r requirements.txt
   ```
2. MySQL을 실행하고 스키마를 만든다.
   ```
   mysql -u root -p < db/schema.sql
   ```
   `mysql: command not found` 가 나오면 PATH에 없는 것이니 전체 경로로 실행한다 (버전 폴더는 설치된 것에 맞춘다).
   ```
   "/c/Program Files/MySQL/MySQL Server 8.0/bin/mysql.exe" -u root -p < db/schema.sql
   ```
3. `src/parquet/.env.example`을 `src/parquet/.env`로 복사한다. DB 정보와 **`LLM_API_KEY=` 뒤에 본인 OpenAI API 키**를 넣는다. 모델명(`gpt-5.4-mini` 등)은 예시 값이 이미 들어 있다.
4. `backend` 폴더에서 서버를 실행한다.
   ```
   python src/app.py
   ```
5. 샘플 대화로 동작을 확인한다 (서버가 켜진 상태에서 다른 터미널로).
   ```
   python sample_data/upload_demo.py
   ```
   `backend/sample_data/demo_chat.txt`(가짜 대화)를 업로드해 인덱싱까지 진행한다. 임베딩 모델을 바꾼 뒤에는 대화방을 다시 인덱싱해야 한다.

# English

PhoTalk is a mobile app that visualizes messenger chats and photos as a knowledge graph. It is a team project for the Advanced Mobile Programming course.

## Features

| Menu in the app | What it does |
|---|---|
| 데이터 수집 (Collect) | Add KakaoTalk chats and photos of people, then build the knowledge graph |
| 지식 그래프 보기 (Graph) | See how people and topics from the chats are connected |
| 사진 추가 (Add photos) | Add photos of people to an existing graph |
| 멤버 (Members) | See participants, message statistics, relationships, descriptions and keywords |
| 히스토리 (History) | See monthly summaries, contacts and keywords |
| 검색 (Search) | Ask questions in natural language and check the source messages |

## Layout

| Path | Contents |
|---|---|
| `app/lib/core/` | Server address, colors, text styles, theme, file drop |
| `app/lib/domain/` | Data models and repository interfaces |
| `app/lib/data/` | Repository implementations: `api/` for the Flask server, `mock/` for dummy JSON |
| `app/lib/features/` | Screens: start, menu, collect, graph, photo, people, history, search |
| `backend/src/` | Flask server: `app.py` for routes, `util/` for logic, `config/` for settings |
| `backend/parquet_template/` | GraphRAG settings and prompt templates |
| `backend/db/schema.sql` | MySQL tables |
| `backend/sample_data/` | Fake chat, test photos and upload scripts |
| `backend/user_data/` | User data created by the server |
| `docs/` | Architecture, development guide and integration notes |

## Requirements

| Item | Purpose |
|---|---|
| Git | Get the code |
| Flutter SDK | Run the app. Install it in `C:\src\flutter` and add it to Path |
| Chrome | Run and check the app |
| Windows Developer Mode | Symlinks needed to build plugins |
| Python 3.11 | Run the server |
| MySQL | Server database |
| OpenAI API key | Indexing and queries. Set `LLM_API_KEY` in `backend/src/parquet/.env` |

## Setup

The commands below are for Windows.

### Flutter

1. Clone the SDK into a path without Korean characters or spaces. In Git Bash use `/c/src/flutter`.
   ```
   git clone https://github.com/flutter/flutter.git -b stable --depth 1 C:\src\flutter
   ```
2. Add Flutter to Path. Run this in PowerShell only, then restart your terminal and editor.
   ```
   $p = [Environment]::GetEnvironmentVariable("Path", "User")
   [Environment]::SetEnvironmentVariable("Path", "$p;C:\src\flutter\bin", "User")
   ```
3. Check the installation with `flutter doctor`.
4. Turn on Developer Mode with `start ms-settings:developers`.
5. Install the packages.
   ```
   cd app
   flutter pub get
   ```

### Server

1. Create a virtual environment and install the packages.
   ```
   cd backend
   python -m venv PhoTalk_venv
   PhoTalk_venv\Scripts\activate        # Git Bash: source PhoTalk_venv/Scripts/activate
   pip install -r requirements.txt
   ```
2. Start MySQL and create the schema. If `mysql` is not found, use the full path to `mysql.exe`.
   ```
   mysql -u root -p < db/schema.sql
   ```
3. Copy `src/parquet/.env.example` to `src/parquet/.env`, then fill in the database settings and your OpenAI API key.

## Run

Use two terminals. Keep the virtual environment active for the server, otherwise indexing fails because of a different GraphRAG version.

```
# Terminal A: server
cd backend
PhoTalk_venv\Scripts\activate
python src/app.py
```
```
# Terminal B: app
cd app
flutter run -d chrome
```

To use the app, tap 시작하기, add a KakaoTalk `.txt` export on the collect screen, continue to the confirmation screen and build the graph. Photos are optional. Indexing costs OpenAI credits.

The app reads from the server by default. For an Android emulator, run `flutter run -d emulator-5554`.

## Demo

1. Start the server.
2. In another terminal, from `backend`, upload the sample chat. It costs about $0.2.
   ```
   python sample_data/upload_demo.py
   ```
3. Wait until the server terminal shows `[JOB][pipeline] SUCCESS`.
4. Run the app, tap 시작하기, open the menu at the top left and choose 멤버. The demo room with 3 participants should appear.
