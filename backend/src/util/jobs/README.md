# jobs

[English](#english)

업로드와 인덱싱처럼 오래 걸리는 작업을 백그라운드 스레드로 실행하고 진행 상태를 메모리에 보관하는 폴더다.

| 파일 | 역할 |
|---|---|
| `job_store.py` | 작업 상태 관리. `create_job`, `update_job`, `append_job_log`. 서버를 다시 시작하면 사라진다 |
| `job_run_graphrag.py` | GraphRAG 인덱싱부터 통계, 요약, DB 저장까지 실행 |

`app.py`는 아래 두 함수로 파이프라인을 시작한다.

- `start_graph_pipeline_background`: 처음 인덱싱
- `start_graph_update_pipeline_background`: 추가 대화 반영

상위 폴더는 [util](../README.md), 저장 모듈은 [database](../database/README.md)다.

# English

This folder runs long tasks such as upload and indexing on background threads and keeps their progress in memory.

| File | Role |
|---|---|
| `job_store.py` | Job state: `create_job`, `update_job`, `append_job_log`. Lost when the server restarts |
| `job_run_graphrag.py` | Runs GraphRAG indexing, statistics, summaries and database writes |

`app.py` starts the pipeline with these two functions.

- `start_graph_pipeline_background`: first indexing
- `start_graph_update_pipeline_background`: apply added messages

Parent folder: [util](../README.md). Database modules: [database](../database/README.md).
