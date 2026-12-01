# user_data

[English](#english)

대화방별 수집 원본, 인덱싱 결과, 캐시가 쌓이는 폴더다. 서버를 실행하면 자동으로 채워진다.

```
user_data/
└─ messenger/
   └─ <대화방 dir_name>/
      └─ graphrag/
         └─ parquet/      GraphRAG 작업 폴더 (input, output, settings.yaml)
```

경로 규칙은 [src/util/user_path.py](../src/util/user_path.py)의 `UserPaths`와 `list_accounts()`가 담당한다.

# English

This folder stores the original chats, indexing results and cache per chatroom. The server fills it automatically.

Each chatroom uses `user_data/messenger/<dir_name>/graphrag/parquet/` as its GraphRAG working folder. Path rules are in `UserPaths` and `list_accounts()` of [src/util/user_path.py](../src/util/user_path.py).
