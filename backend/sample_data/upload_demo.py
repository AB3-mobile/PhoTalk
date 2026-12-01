# 샘플 대화를 서버에 올리고 인덱싱을 기다리는 파일이다.
# This file uploads the sample chat and waits for indexing.

# 실행: python sample_data/upload_demo.py [append 또는 rewrite]
# 서버를 먼저 켜야 함
import json
import sys
import time
import urllib.request
from pathlib import Path

BASE = "http://localhost"  # 서버 주소
text = (Path(__file__).parent / "demo_chat.txt").read_text(encoding="utf-8")


# 서버 API 호출
def call(path, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(BASE + path, data=data, headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read())


mode = sys.argv[1] if len(sys.argv) > 1 else "append"  # 기본값 append
res = call("/message-upload", {"content": text, "room_name": "데모 동아리방", "filename": "demo_chat.txt", "sync_mode": mode})
print("업로드 시작:", res)
job = res["jobId"]
while True:
    st = call(f"/message-upload-status/{job}")
    print(st.get("status"), st.get("message"))
    if st.get("status") in ("done", "error"):
        print(json.dumps(st, ensure_ascii=False, indent=2)[:1500])
        sys.exit(0 if st.get("status") == "done" else 1)
    time.sleep(5)
