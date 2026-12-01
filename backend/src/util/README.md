# util

[English](#english)

`app.py`가 호출하는 서버 로직이 모여 있는 폴더다. 메신저 대화를 파싱하고 GraphRAG로 인덱싱과 질의를 하며, 통계와 사진 정보를 만든다.

## 하위 폴더

| 폴더 | 역할 |
|---|---|
| [database/](database/README.md) | MySQL 읽기와 쓰기 |
| [jobs/](jobs/README.md) | 백그라운드 작업과 인덱싱 파이프라인 |

## 대화 파싱

| 파일 | 역할 |
|---|---|
| `message_parser.py` | 카카오톡 대화 파일을 메시지와 블록으로 변환, 대화방 ID 생성 |
| `mail_data_manager.py` | 대화 블록 분할, CSV 변환 |

## GraphRAG

| 파일 | 역할 |
|---|---|
| `graphrag.py` | GraphRAG CLI 질의 실행, 인덱싱 완료 확인 |
| `graphrag_engine.py` | 대화방별 검색 엔진 생성과 캐시 |
| `graphrag_query.py` | 단일, 여러 대화방 질의와 근거 정리 |
| `graphrag_progress.py` | 인덱싱 진행률 계산 |

## 통계

| 파일 | 역할 |
|---|---|
| `message_statics.py` | 참여자 프로필, 키워드 통계 |
| `message_mood.py` | 월별, 연별 분위기 점수 |
| `message_summary.py` | 월별, 연별 요약 |
| `extract_statics.py` | LLM 키워드 추출, 문장 검사 |

## 사진

| 파일 | 역할 |
|---|---|
| `avatar_generator.py` | 참여자 아바타 이미지 생성 |
| `face_embedder.py` | 사진에서 얼굴 검출, 얼굴 벡터 생성 |

## 공통

| 파일 | 역할 |
|---|---|
| `user_path.py` | 대화방별 파일 경로와 정보 관리 |
| `file_manager.py` | 파일 이름 정리, 업로드 파일 삭제 |
| `sse_broadcaster.py` | 인덱싱 진행 상황 전달 |

# English

This folder holds the server logic called by `app.py`. It parses messenger chats, indexes and queries them with GraphRAG, and produces statistics and photo data.

| Folder or file | Role |
|---|---|
| [database/](database/README.md) | MySQL reads and writes |
| [jobs/](jobs/README.md) | Background jobs and the indexing pipeline |
| `message_parser.py` | Turns KakaoTalk exports into messages and blocks, builds room IDs |
| `mail_data_manager.py` | Splits chat blocks and converts them to CSV |
| `graphrag.py` | Runs GraphRAG CLI queries and checks indexing completion |
| `graphrag_engine.py` | Creates and caches search engines per chatroom |
| `graphrag_query.py` | Answers queries over one or more chatrooms and collects sources |
| `graphrag_progress.py` | Calculates indexing progress |
| `message_statics.py` | Participant profiles and keyword statistics |
| `message_mood.py` | Monthly and yearly mood scores |
| `message_summary.py` | Monthly and yearly summaries |
| `extract_statics.py` | LLM keyword extraction and sentence checks |
| `avatar_generator.py` | Generates participant avatar images |
| `face_embedder.py` | Detects faces in photos and builds face vectors |
| `user_path.py` | File paths and information per chatroom |
| `file_manager.py` | Cleans file names and deletes uploaded files |
| `sse_broadcaster.py` | Sends indexing progress to subscribers |
