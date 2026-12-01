# database

[English](#english)

DB에 결과를 저장하고 화면에 필요한 데이터를 조회하는 폴더다. DB 접속은 [src/config/db.py](../../config/db.py)의 `get_db_connection()`을 사용한다.

| 파일 | 역할 |
|---|---|
| `db_writer.py` | 사용자 ID, 인덱싱 비용, 질의 기록 저장 |
| `chatroom_db_writer.py` | 대화방 인덱싱 결과 저장 |
| `chatroom_reader.py` | 대화방, 참여자, 관계, 키워드, 분위기, 대화, 요약 조회 |
| `photo_db_writer.py` | 사진 저장, 얼굴 매칭 |

- `db_writer.collect_indexing_stats`는 GraphRAG 캐시 폴더 구조를 기준으로 비용을 계산한다.
- 테이블 정의는 [db/schema.sql](../../../db/schema.sql)에 있다.
- 저장 함수는 주로 [jobs](../jobs/README.md)의 파이프라인에서 호출한다.

# English

This folder saves results to the database and reads the data the screens need. All access goes through `get_db_connection()` in [src/config/db.py](../../config/db.py).

| File | Role |
|---|---|
| `db_writer.py` | Saves user IDs, indexing cost and query logs |
| `chatroom_db_writer.py` | Saves chatroom indexing results |
| `chatroom_reader.py` | Reads chatrooms, participants, relationships, keywords, mood, messages and summaries |
| `photo_db_writer.py` | Saves photos and matches faces |

- `db_writer.collect_indexing_stats` calculates cost from the GraphRAG cache folder layout.
- Tables are defined in [db/schema.sql](../../../db/schema.sql).
- The save functions are mainly called by the pipeline in [jobs](../jobs/README.md).
