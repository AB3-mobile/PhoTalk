# sample_data

[English](#english)

테스트용 **가짜** 카카오톡 대화 내보내기 파일이다. 실제 사람/대화와 무관하다.

- `demo_chat.txt`: 3명(민지/준호/서연)이 스터디·프로젝트 일정을 이야기하는 14일치 대화.
- `upload_demo.py`: 위 대화를 실행 중인 서버에 올리는 스크립트.
- `people/`: 위 3명의 테스트용 인물 사진 (사진 업로드·얼굴 매칭 시험용). 사용법은 [people/README.md](people/README.md).
- `upload_people.py`: `people/` 사진을 이름과 함께 서버에 올리고 얼굴이 저장됐는지 확인하는 스크립트.

## 사용법

서버(`python src/app.py`)가 켜진 상태에서 `backend` 폴더에서 실행한다.

```
python sample_data/upload_demo.py
```

업로드는 바로 끝나지만 인덱싱(그래프, 요약, 관계, 아바타 생성)은 서버에서 계속 진행된다. 서버 터미널에 `[JOB][pipeline] SUCCESS` 가 뜨면 끝난 것이다.

## 결과 확인

대화방 목록 (`indexed: true`, 참여자 3명이면 성공):
```
curl -s -X POST http://localhost/messenger-chatrooms -H "Content-Type: application/json" -d "{}"
```

질문 검색은 Git Bash의 curl은 한글 본문이 깨질 수 있어 파이썬으로 보낸다. `rid` 에는 위 목록의 `chatroom_id` 를 넣는다.
```
python - <<'EOF'
import json, time, urllib.request
B = "http://localhost"
def post(p, b):
    r = urllib.request.Request(B + p, json.dumps(b).encode("utf-8"), {"Content-Type": "application/json"})
    return json.loads(urllib.request.urlopen(r).read())
rid = "여기에_chatroom_id"
job = post("/run-query-async", {"message": "스터디는 언제 어디서 하기로 했어?", "user_id": rid, "domain": "messenger", "resMethod": "local", "resType": "text"})["jobId"]
while True:
    s = json.loads(urllib.request.urlopen(B + "/job-status/" + job).read())
    if s["status"] in ("done", "error"):
        print(s["status"]); print(s["result"]); break
    time.sleep(2)
EOF
```

생성된 아바타 이미지는 `user_data/messenger/<chatroom_id>/graphrag/parquet/output/statics/chatroom_avatars/` 에 있다.

## 주의

- 같은 대화방을 다시 올리면 새 대화만 추가하고, 새 대화가 없으면 전체를 다시 인덱싱한다. 항상 덮어쓰려면 `python sample_data/upload_demo.py rewrite`로 실행한다.

# English

Fake KakaoTalk chat data and upload scripts for testing. The people and conversations are not real.

- `demo_chat.txt`: 14 days of chat between 3 people about study and project schedules
- `upload_demo.py`: uploads the chat to a running server
- `people/`: test photos of the 3 people. See [people/README.md](people/README.md)
- `upload_people.py`: uploads the photos with names and checks the saved faces

Run from `backend` while the server is on.

```
python sample_data/upload_demo.py
```

The upload finishes quickly, but indexing continues on the server. The server terminal shows `[JOB][pipeline] SUCCESS` when indexing is done. Check the chatroom list with the command below. It succeeded if `indexed` is `true` and there are 3 participants.

```
curl -s -X POST http://localhost/messenger-chatrooms -H "Content-Type: application/json" -d "{}"
```

To test a question from the command line, use the Python snippet in the Korean section and replace `rid` with a `chatroom_id` from the list. Avatar images are saved in `user_data/messenger/<chatroom_id>/graphrag/parquet/output/statics/chatroom_avatars/`.

Uploading the same chatroom again adds only new messages, and re-indexes everything if there are none. Use `python sample_data/upload_demo.py rewrite` to always overwrite.
