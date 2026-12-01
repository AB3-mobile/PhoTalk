# 앱과 서버 연결

[English](#english)

화면은 domain의 Repository 인터페이스만 사용한다. 어떤 구현을 쓸지는 `app/lib/main.dart`에서 고르며, 기본값은 모두 서버 구현인 Api다.

## 구현 현황

| Repository | Api | Mock |
|---|---|---|
| Chatroom | O | O |
| Relationship | O | O |
| Stats | O | O |
| Search | O | O |
| Graph | O | |
| History | O | |
| People | O | |
| Photo | O | |

더미로 바꾸려면 `main.dart`에서 `Api` 클래스를 `Mock` 클래스로 바꾼다. 예: `RelationshipRepositoryApi()`를 `RelationshipRepositoryMock()`으로 바꾼다. Mock 파일의 import도 추가한다.

```dart
import 'data/mock/relationship_repository_mock.dart';
```

## 서버 주소

서버는 `python src/app.py`로 실행하며 80번 포트를 쓴다. 앱의 기본 주소는 `core/api_config.dart`에서 정한다.

| 실행 환경 | 서버 주소 |
|---|---|
| Chrome 웹 | `http://localhost` |
| 안드로이드 에뮬레이터 | `http://10.0.2.2` |
| Windows 앱, iOS 시뮬레이터, 실제 폰 | `--dart-define=API_BASE_URL=http://PC의_IP`로 지정 |

## API 대응표

날짜는 `YYYY-MM-DD` 형식이다. 응답의 정확한 모양은 `backend/src/app.py`의 라우트를 본다.

| 앱 메서드 | 방식과 주소 | 보내는 값 |
|---|---|---|
| `getChatrooms` | POST `/messenger-chatrooms` | 없음 |
| `getPeople` | POST `/chatroom-people` | `chatroom_id` |
| `getPersonDetail` | POST `/chatroom-person-detail` | `chatroom_id`, `participant_id`, `start_date`, `end_date` |
| `previewMessenger` | POST `/message-preview` | `content`, `filename` |
| `uploadMessenger` | POST `/message-upload` | `content`, `room_name`, `filename` |
| `getUploadStatus` | GET `/message-upload-status/<jobId>` | 없음 |
| `getGraphBuildStatus` | GET `/indexing-history` | 없음 |
| `getGraph` | GET `/graph-data` | `user_id`, `domain` |
| `getRelationships` | POST `/chatroom-relationships` | `chatroom_id`, `start_date`, `end_date` |
| `getKeywordsByPerson` | POST `/chatroom-keywords-by-person` | `chatroom_id`, `participant_id`, `start_date`, `end_date` |
| `getMonthlyMessageCounts` | POST `/chatroom-person-monthly-stats` | `chatroom_id`, `participant_id` |
| `getDateRange` | POST `/messenger-date-range` | 없음 |
| `getMoods` | POST `/chatroom-mood` | `chatroom_id`, `start_date`, `end_date` |
| `getDailyCounts` | POST `/chatroom-person-daily-stats` | `chatroom_id`, `participant_id`, `month` |
| `getDayMessages` | POST `/chatroom-day-messages` | `chatroom_id`, `date` |
| `getMonthlySummaries` | POST `/chatroom-summaries` | `chatroom_id`, `summarize_unit` |
| `getMonthlyKeywords` | POST `/chatroom-keyword-monthly-stats` | `chatroom_id` |
| `getDailyKeywords` | POST `/chatroom-keyword-daily-stats` | `chatroom_id`, `month` |
| `getKeywordMentioners` | POST `/chatroom-keyword-mentioners` | `chatroom_id`, `date`, `keyword` |
| `uploadPhoto` | POST `/photo-upload` (multipart) | `file`, `name`, `candidates` |
| `matchPhoto` | POST `/photo-match` (multipart) | `file`, `candidates` |
| `getPersonFace` | GET `/person-face` | `name`, `random` |
| `search` | POST `/run-query-async` 후 GET `/job-status/<jobId>` | `message`, `user_id`, `domain`, `resMethod` |
| `getChatBlock` | POST `/messenger-body-by-ids` | `account`, `mail_id` |

- 검색은 `/run-query-async`에서 `jobId`를 받은 뒤 `status`가 `done`이 될 때까지 `/job-status/<jobId>`를 반복해서 확인한다.
- 검색 대상은 인덱싱한 전체 대화방이다.

## 자주 나는 문제

| 증상 | 확인할 것 |
|---|---|
| 데이터를 불러오지 못함 | 서버 실행, 인덱싱 완료 여부(`/messenger-chatrooms`의 `indexed`) |
| 에뮬레이터에서 연결 거부 | 주소가 `10.0.2.2`인지 확인 |
| 한글이 깨짐 | `utf8.decode(res.bodyBytes)`로 읽는지 확인 |
| 웹에서 CORS 오류 | 서버의 `CORS(app)` 설정 확인 |

# English

Screens use only the repository interfaces in domain. `app/lib/main.dart` chooses the implementation, and every default is the server `Api` class.

## Implementations

| Repository | Api | Mock |
|---|---|---|
| Chatroom | O | O |
| Relationship | O | O |
| Stats | O | O |
| Search | O | O |
| Graph | O | |
| History | O | |
| People | O | |
| Photo | O | |

To use dummy data, replace the `Api` class with the `Mock` class in `main.dart` and import the mock file.

```dart
import 'data/mock/relationship_repository_mock.dart';
```

## Server address

The server runs with `python src/app.py` on port 80. The defaults are in `core/api_config.dart`: `http://localhost` for Chrome web and `http://10.0.2.2` for the Android emulator. For a Windows app, iOS simulator or real phone, set `--dart-define=API_BASE_URL=http://<PC IP>`.

## API table

Dates use `YYYY-MM-DD`. See the routes in `backend/src/app.py` for response shapes.

| App method | Method and path | Parameters |
|---|---|---|
| `getChatrooms` | POST `/messenger-chatrooms` | none |
| `getPeople` | POST `/chatroom-people` | `chatroom_id` |
| `getPersonDetail` | POST `/chatroom-person-detail` | `chatroom_id`, `participant_id`, `start_date`, `end_date` |
| `previewMessenger` | POST `/message-preview` | `content`, `filename` |
| `uploadMessenger` | POST `/message-upload` | `content`, `room_name`, `filename` |
| `getUploadStatus` | GET `/message-upload-status/<jobId>` | none |
| `getGraphBuildStatus` | GET `/indexing-history` | none |
| `getGraph` | GET `/graph-data` | `user_id`, `domain` |
| `getRelationships` | POST `/chatroom-relationships` | `chatroom_id`, `start_date`, `end_date` |
| `getKeywordsByPerson` | POST `/chatroom-keywords-by-person` | `chatroom_id`, `participant_id`, `start_date`, `end_date` |
| `getMonthlyMessageCounts` | POST `/chatroom-person-monthly-stats` | `chatroom_id`, `participant_id` |
| `getDateRange` | POST `/messenger-date-range` | none |
| `getMoods` | POST `/chatroom-mood` | `chatroom_id`, `start_date`, `end_date` |
| `getDailyCounts` | POST `/chatroom-person-daily-stats` | `chatroom_id`, `participant_id`, `month` |
| `getDayMessages` | POST `/chatroom-day-messages` | `chatroom_id`, `date` |
| `getMonthlySummaries` | POST `/chatroom-summaries` | `chatroom_id`, `summarize_unit` |
| `getMonthlyKeywords` | POST `/chatroom-keyword-monthly-stats` | `chatroom_id` |
| `getDailyKeywords` | POST `/chatroom-keyword-daily-stats` | `chatroom_id`, `month` |
| `getKeywordMentioners` | POST `/chatroom-keyword-mentioners` | `chatroom_id`, `date`, `keyword` |
| `uploadPhoto` | POST `/photo-upload` (multipart) | `file`, `name`, `candidates` |
| `matchPhoto` | POST `/photo-match` (multipart) | `file`, `candidates` |
| `getPersonFace` | GET `/person-face` | `name`, `random` |
| `search` | POST `/run-query-async` then GET `/job-status/<jobId>` | `message`, `user_id`, `domain`, `resMethod` |
| `getChatBlock` | POST `/messenger-body-by-ids` | `account`, `mail_id` |

Search polls `/job-status/<jobId>` until `status` is `done`. It searches all indexed chatrooms.

## Troubleshooting

| Symptom | Check |
|---|---|
| Data does not load | Server is running and `indexed` is true in `/messenger-chatrooms` |
| Emulator connection refused | The address is `10.0.2.2` |
| Broken Korean text | The body is read with `utf8.decode(res.bodyBytes)` |
| CORS error on web | `CORS(app)` on the server |
