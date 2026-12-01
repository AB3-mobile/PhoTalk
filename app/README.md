# PhoTalk 앱

[English](#english)

PhoTalk의 Flutter 앱이다. 화면은 `lib/features/`, 데이터의 모양과 인터페이스는 `lib/domain/`, 구현은 `lib/data/`에 있다. 구조는 [../docs/ARCHITECTURE.md](../docs/ARCHITECTURE.md), 서버 연결은 [../docs/INTEGRATION.md](../docs/INTEGRATION.md)를 본다.

## 실행

Flutter SDK 설치는 루트 [README](../README.md)의 개발 환경을 먼저 따른다.

```
cd app
flutter pub get
flutter run -d chrome
```

- 터미널에서 `r`은 hot reload, `q`는 종료다.
- 경로에 한글이나 `[ ]`가 있으면 `flutter analyze`가 실패할 수 있다. 영문 경로로 복사해서 실행한다.
- 기기 확인은 `flutter devices`, 기기 지정 실행은 `flutter run -d <기기id>`다.

## 화면

앱은 시작 화면에서 출발한다. 시작하기를 누르면 데이터 수집 화면이 열리고, 왼쪽 위 메뉴로 다른 화면에 이동한다.

| 폴더 | 화면 |
|---|---|
| `features/start/` | 시작 |
| `features/menu/` | 공통 메뉴 |
| `features/collect/` | 데이터 수집, 대화방 추가, 사진 선택, 이름 입력, 수집 확인, 그래프 구축과 완성 |
| `features/graph/` | 지식 그래프 보기 |
| `features/photo/` | 대화방 선택, 사진 추가 |
| `features/people/` | 멤버 목록, 멤버 상세 |
| `features/history/` | 히스토리 |
| `features/search/` | 검색, 근거 원문 |

## 서버 연결

서버에 인덱싱한 대화방이 있어야 화면에 데이터가 나온다.

1. `backend`에서 `python src/app.py`로 서버를 켠다.
2. `python sample_data/upload_demo.py`로 샘플 대화를 올린다.
3. `app`에서 `flutter run -d chrome`으로 실행한다.

서버는 80번 포트를 쓴다. 주소의 기본값은 `lib/core/api_config.dart`에서 정한다.

| 실행 환경 | 서버 주소 |
|---|---|
| Chrome 웹 | `http://localhost` |
| 안드로이드 에뮬레이터 | `http://10.0.2.2` |
| Windows 앱, iOS 시뮬레이터, 실제 폰 | 직접 지정 |

주소를 직접 지정할 때는 `--dart-define`을 쓴다. 실제 폰은 PC와 같은 와이파이에 연결하고 방화벽을 허용한다.

```
flutter run --dart-define=API_BASE_URL=http://192.168.0.5
```

데이터를 불러오지 못하면 서버가 켜져 있는지, 인덱싱이 끝났는지, 주소가 맞는지 확인한다.

```
curl -X POST http://localhost/messenger-chatrooms -H "Content-Type: application/json" -d "{}"
```

## 더미 데이터

더미 구현은 대화방, 관계, 통계, 검색에 있고 데이터는 `assets/mock/*.json`이다. 대화방을 더미로 바꾸려면 `lib/main.dart`의 `main()`을 아래처럼 고친 뒤, 확인이 끝나면 되돌린다.

```dart
import 'data/mock/chatroom_repository_mock.dart';

runApp(PhoTalkApp(chatroomRepository: ChatroomRepositoryMock()));
```

관계, 통계, 검색은 `main.dart`의 Provider 목록에서 `Api`를 `Mock`으로 바꾼다.

## 테스트

```
flutter test
```

# English

This is the Flutter app of PhoTalk. Screens are in `lib/features/`, models and interfaces in `lib/domain/`, and implementations in `lib/data/`.

## Run

Install the Flutter SDK first by following the root [README](../README.md).

```
cd app
flutter pub get
flutter run -d chrome
```

If the path contains Korean characters or `[ ]`, `flutter analyze` may fail. Copy the project to an ASCII path.

## Screens

The app opens on the start screen. Tapping 시작하기 opens the collect screen, and the menu at the top left leads to the graph, photo, member, history and search screens.

## Server

Screens need an indexed chatroom on the server.

1. Start the server in `backend` with `python src/app.py`.
2. Upload the sample chat with `python sample_data/upload_demo.py`.
3. Run the app in `app` with `flutter run -d chrome`.

The server uses port 80. The default address is set in `lib/core/api_config.dart`.

| Target | Server address |
|---|---|
| Chrome web | `http://localhost` |
| Android emulator | `http://10.0.2.2` |
| Windows app, iOS simulator, real phone | Set it yourself |

```
flutter run --dart-define=API_BASE_URL=http://192.168.0.5
```

## Dummy data

Mock implementations exist for chatrooms, relationships, statistics and search, using `assets/mock/*.json`. Replace the `Api` class with the `Mock` class in `lib/main.dart`, and revert it after checking.

## Test

```
flutter test
```
