# 앱이 호출하는 API와 업로드, 인덱싱, 질의를 담당하는 Flask 서버 파일이다.
# This file is the Flask server handling the APIs, uploads, indexing and queries.

import datetime
import os
import re
import subprocess
import time
import sys
import json
import threading
import uuid
import openai  
import base64
import requests
import shutil
import zlib
import traceback
import urllib.parse
from dotenv import load_dotenv
from flask import (
    Flask,
    request,
    jsonify,
    send_from_directory,
    Response,
    stream_with_context
)
from flask_cors import CORS

# 작업 상태 관리와 설정
from util.jobs.job_store import *
from config.settings import *

# 그래프 인덱싱 파이프라인
from util.jobs.job_run_graphrag import (
    start_graph_pipeline_background,
    start_graph_update_pipeline_background
)

from util.user_path import UserPaths, list_accounts, list_indexed_user_ids, set_account_room_name
from util.file_manager import (
    _sanitize_filename
)
from util.database.db_writer import (
    save_query_to_db,
)
from util.database.chatroom_reader import (
    list_indexed_chatrooms,
    get_messenger_date_range,
    get_chatroom_sync_stats,
    get_chatroom_name,
    get_chatroom_people,
    get_chatroom_people_stats,
    get_chatroom_relationships,
    get_chatroom_relationship_stats,
    get_chatroom_person_detail,
    get_chatroom_mood,
    get_chatroom_keywords_by_person,
    get_chatroom_keyword_stats,
    get_chatroom_monthly_message_stats,
    get_chatroom_keyword_monthly_stats,
    get_chatroom_keyword_daily_stats,
    get_chatroom_keyword_mentioners,
    get_chatroom_person_monthly_stats,
    get_chatroom_person_daily_stats,
    get_chatroom_day_messages,
    get_chatroom_summaries,
)
from util.avatar_generator import (
    get_cached_chatroom_people_avatars,
)
from util.sse_broadcaster import (
    subscribe,
    unsubscribe,
    broadcast
)
from config.db import get_db_connection
from util.face_embedder import UnsupportedImageError
from util.database.photo_db_writer import save_photo, match_photo, get_photo_thumbnail, get_person_face_crop
from util.graphrag import (
    _run_graphrag,
    _is_index_ready
)
from util.graphrag_query import _classify_query_method

# 계정의 인덱싱 완료 여부 확인
def _index_ready(paths) -> bool:
    return _is_index_ready(paths)

# domain 값 확인, 없으면 messenger, 미지원 값이면 None
def _parse_domain(value):
    domain = (value or "messenger").strip().lower()
    return domain if domain == "messenger" else None
from util.mail_data_manager import (
    _read_latest_text,
    _extract_message_ids,
    _split_mail_blocks,
    _extract_mail_id_from_block,
    _renumber_mail_blocks,
    _extract_block_for_sort,
    _build_mail_csv
)
from util.file_manager import _delete_incremental_files
from util.message_parser import (
    parse_message_export,
    build_message_blocks,
    guess_room_name,
    build_room_id,
)
# 환경변수 로드
load_dotenv("src/parquet/.env")

# 사용 중인 RAG 엔진 출력
print("=" * 60)
print(f"[RAG_ENGINE] 서버가 사용할 RAG 엔진: {RAG_ENGINE.upper()}")
print("=" * 60)

# Flask 앱 초기화
app = Flask(__name__)
CORS(app)

# 한글 출력 오류 방지
if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
if hasattr(sys.stderr, "reconfigure"):
    sys.stderr.reconfigure(encoding="utf-8", errors="replace")

# 질의를 백그라운드 작업으로 등록하고 jobId 반환
@app.route('/run-query-async', methods=['POST'])
def run_query_async():
    data = request.json or {}

    print("[DEBUG] content_type =", request.content_type)
    print("[DEBUG] raw body =", request.data)
    print("[DEBUG] parsed data =", data)

    if data is None:
        return jsonify({'error': 'JSON 본문을 읽지 못했습니다.'}), 400

    message = request.json.get('message', '')
    resMethod = request.json.get('resMethod', 'local')
    resType = request.json.get('resType', 'text')
    user_id = data.get('user_id', '').strip()
    domain = _parse_domain(data.get('domain'))

    if domain is None:
        return jsonify({'error': '지원하지 않는 domain입니다.'}), 400

    if not str(message).strip():
        return jsonify({'error': 'message가 비어있습니다.'}), 400

    if not user_id:
        return jsonify({'error': 'user_id가 비어있습니다.'}), 400

    print("[DEBUG] message =", repr(message))
    print("[DEBUG] user_id =", repr(user_id))

    job_id = str(uuid.uuid4())[:8]
    create_job(job_id, job_type="query")
    update_job(job_id, status="pending", result=None, resType=resType)

    # 질의 실행 후 작업 상태 갱신
    def _worker():
        try:
            env = os.environ.copy()
            env["USER_ID"] = user_id

            # 도메인의 인덱싱된 대화방 전체를 대상으로 연합 검색
            accounts_paths = [UserPaths(BASE_DIR, uid, domain) for uid in list_indexed_user_ids(BASE_DIR, domain)]

            # 인덱싱된 방이 없으면 요청한 user_id 사용
            if not accounts_paths:
                accounts_paths = [UserPaths(BASE_DIR, user_id, domain)]

            fallback_paths = accounts_paths[0]

            answer = None
            source_ids = []
            if answer is None:
                full_message = message + " 영어 말고 한국어로 답변해줘."

                if True:
                    from util.graphrag_query import run_graphrag_query, run_federated_local_search, run_federated_global_search
                    resMethod = _classify_query_method(message)
                    print(f"[QUERY] RAG_ENGINE=graphrag mode={resMethod}")

                    if len(accounts_paths) == 1:
                        # 방이 하나면 단일 검색
                        try:
                            answer, source_ids = run_graphrag_query(full_message, message, fallback_paths, method=resMethod)
                        except Exception as e2:
                            print(f"[ENGINE] API 실패, CLI fallback: {e2}")
                            answer = _run_graphrag(full_message, resMethod, message, fallback_paths, resType)
                    elif resMethod == "local":
                        try:
                            answer, source_ids = run_federated_local_search(full_message, message, accounts_paths, primary_user_id=user_id)
                        except Exception as e:
                            print(f"[ENGINE] 연합 검색 실패, 선택된 계정으로 폴백: {e}")
                            try:
                                answer, source_ids = run_graphrag_query(full_message, message, fallback_paths, method=resMethod)
                            except Exception as e2:
                                print(f"[ENGINE] API 실패, CLI fallback: {e2}")
                                answer = _run_graphrag(full_message, resMethod, message, fallback_paths, resType)
                    else:
                        try:
                            answer, source_ids = run_federated_global_search(full_message, message, accounts_paths, primary_user_id=user_id)
                        except Exception as e:
                            print(f"[ENGINE] 연합 글로벌 검색 실패, 선택된 계정으로 폴백: {e}")
                            try:
                                answer, source_ids = run_graphrag_query(full_message, message, fallback_paths, method=resMethod)  # 객체 호출 방식
                            except Exception as e2:
                                # API 실패 시 CLI 방식으로 전환
                                print(f"[ENGINE] API 실패, CLI fallback: {e2}")
                                answer = _run_graphrag(full_message, resMethod, message, fallback_paths, resType)

            result = answer
            update_job(job_id, status="done", result=result, source_ids=source_ids)

        except Exception as e:
            update_job(job_id, status="error", result=str(e))

    threading.Thread(target=_worker, daemon=True).start()
    return jsonify({"jobId": job_id})

# 작업의 상태, 진행률, 결과 반환
@app.route('/job-status/<job_id>', methods=['GET'])
def job_status(job_id):
    job = get_job(job_id)
    if not job:
        return jsonify({"status": "not_found"}), 404

    if job["status"] == "done" and job["resType"].lower() == "calendar":
        try:
            return jsonify({"status": "done", "data": json.loads(job["result"])})
        except Exception:
            return jsonify({"status": "done", "data": {"events": []}})

    return jsonify({
        "status": job["status"],
        "progress": job.get("progress", 0),
        "message": job.get("message", ""),
        "result": job["result"] or "",
        "source_ids": job.get("source_ids") or [],
    })

# 인덱싱 진행 상황을 SSE로 전달, 15초마다 연결 유지
@app.route("/indexing-stream", methods=["GET"])
def indexing_stream():
    q = subscribe()

    # 구독 큐의 이벤트를 SSE 형식으로 전송
    @stream_with_context
    def generate():
        try:
            while True:
                try:
                    data = q.get(timeout=15)
                    yield f"data: {json.dumps(data, ensure_ascii=False)}\n\n"
                except Exception:
                    yield ": keepalive\n\n"
        finally:
            unsubscribe(q)

    return Response(generate(), content_type="text/event-stream",
                    headers={
                        "Cache-Control": "no-cache",
                        "X-Accel-Buffering": "no",
                        "Connection": "keep-alive",
                        "ngrok-skip-browser-warning": "true",
                    })

# 최근 작업 상태 최대 20개를 최신순 반환
@app.route("/indexing-history", methods=["GET"])
def indexing_history():
    all_jobs = get_all_jobs()
    sorted_jobs = sorted(all_jobs.values(), key=lambda j: j.get("created_at", 0), reverse=True)[:20]
    events = []
    for job in sorted_jobs:
        events.append({
            "type": job.get("status", "idle"),
            "job_id": job.get("job_id"),
            "progress": job.get("progress", 0),
            "message": job.get("message", ""),
        })
    return jsonify(events)

# 질의를 바로 처리해 답변 반환, 단일 계정 대상
@app.route('/run-query', methods=['POST'])
def run_query():
    data = request.json or {}
    message = data.get('message', '')
    resMethod = data.get('resMethod', 'local')
    resType = data.get('resType', 'text')
    user_id = (data.get('user_id') or '').strip().lower()

    print(f'message: {message}')
    print(f'resMethod: {resMethod}')
    print(f'resType: {resType}')

    if not str(message).strip():
        return jsonify({'error': 'message가 비어있습니다.'}), 400
    if not user_id:
        return jsonify({'error': 'user_id가 비어있습니다.'}), 400

    paths = UserPaths(BASE_DIR, user_id, "messenger")
    message += " 영어 말고 한국어로 답변해줘."

    try:
        print(f"[QUERY] GraphRAG mode={resMethod}")
        answer = _run_graphrag(message, resMethod, message, paths, resType)
    except Exception as e:
        return jsonify({'error': str(e)}), 500

    return jsonify({'result': answer})

# 대화 텍스트를 저장하고 인덱싱 시작
@app.route("/upload", methods=["POST"])
def upload():
    # 데이터 수신
    data = request.json or {}
    filename = data.get("filename") or f"mail_{int(time.time())}.txt"
    mail_platform = (data.get("mail_platform") or "gmail").strip().lower()
    content = data.get("content") or ""
    attachments = data.get("attachment") or []
    requested_mode = data.get("syncmode", "append")
    user_id = (data.get("user_id") or "").strip().lower()
    domain = _parse_domain(data.get("domain"))

    if domain is None:
        return jsonify({"ok": False, "error": "지원하지 않는 domain입니다."}), 400

    paths = UserPaths(BASE_DIR, user_id, domain)

    if not str(content).strip():
        return jsonify({"ok": False, "error": "content가 비어있습니다."}), 400
    if not user_id:
        return jsonify({"ok": False, "error": "user_id가 비어있습니다."}), 400

    print("user_id =", user_id)

    # 기존 인덱스 없는 append는 rewrite로 전환
    fallback_to_rewrite = False
    sync_mode = requested_mode

    if requested_mode == "append" and not _index_ready(paths):
        print("[UPLOAD] index not ready -> fallback to rewrite")
        sync_mode = "rewrite"
        fallback_to_rewrite = True

    # 저장 폴더 준비
    os.makedirs(paths.MAIL_DIR, exist_ok=True)

    if sync_mode == "rewrite":
        # 이전 데이터가 남으면 중복 처리되어 새 대화 누락 발생
        # 기존 파일 전부 삭제
        if os.path.exists(paths.MAIL_DIR):
            for fname in os.listdir(paths.MAIL_DIR):
                fpath = os.path.join(paths.MAIL_DIR, fname)
                try:
                    if os.path.isfile(fpath):
                        os.remove(fpath)
                except Exception as e:
                    print(f"[CLEAN] 파일 삭제 실패 (무시): {fpath} / {e}")

            print(f"[CLEAN] input 폴더 초기화 완료: {paths.MAIL_DIR}")
        if os.path.exists(paths.ATTACHMENT_DIR):
            shutil.rmtree(paths.ATTACHMENT_DIR)
            print(f"[CLEAN] attachment 폴더 초기화 완료: {paths.ATTACHMENT_DIR}")

        # 벡터 인덱스 삭제
        if RAG_ENGINE == "graphrag":
            lancedb_dir = os.path.join(paths.GRAPHRAG_ROOT, "output", "lancedb")
            if os.path.exists(lancedb_dir):
                shutil.rmtree(lancedb_dir)
                print(f"[CLEAN] lancedb 벡터 인덱스 초기화 완료: {lancedb_dir}")

        # 인덱스 준비 상태 파일 삭제
        ready_marker_path = os.path.join(paths.GRAPHRAG_ROOT, "output", "stats.json")
        if os.path.exists(ready_marker_path):
            try:
                os.remove(ready_marker_path)
                print(f"[CLEAN] 인덱스 준비 마커 삭제 완료 (rewrite 시작): {ready_marker_path}")
            except Exception as e:
                print(f"[CLEAN] 인덱스 준비 마커 삭제 실패 (무시): {e}")

    # 원본 텍스트 저장, append 모드만 해당
    if sync_mode != "rewrite":
        file_path = os.path.join(paths.MAIL_DIR, filename)
        with open(file_path, "w", encoding="utf-8") as f:
            f.write(content)

    extracted_count = 0
    failed_attachments = []


    print(f"[UPLOAD] Received filename: {filename}")
    print(f"[UPLOAD] Content length: {len(content)}")
    print(f"[UPLOAD] Attachment count received: {len(attachments)}")
    print(f"[UPLOAD] Attachment extracted count: {extracted_count}")
    print(f"[UPLOAD] Requested mode: {requested_mode}")
    print(f"[UPLOAD] Actual mode: {sync_mode}")
    print("[UPLOAD] cwd:", os.getcwd())

    added_count  = 0
    skipped_count = 0
    saved_mail_path = ""

    # rewrite는 새로 쓰고 append는 기존 내용에 합침
    # ID로 중복 확인
    if sync_mode == "rewrite":
        existing_text = ""
        existing_ids  = set()
    else:
        existing_text = _read_latest_text(paths)
        existing_ids  = _extract_message_ids(existing_text)

    # 가장 최근 날짜는 새 내용으로 덮어씀
    overwrite_ids = set()
    if domain == "messenger" and existing_ids:
        dated_ids = [i for i in existing_ids if re.match(r"^\d{4}-\d{2}-\d{2}", i)]
        if dated_ids:
            latest_date = max(i[:10] for i in dated_ids)
            overwrite_ids = {i for i in dated_ids if i.startswith(latest_date)}

    new_blocks    = _split_mail_blocks(content)
    append_blocks = []

    for block in new_blocks:
        msg_id = _extract_mail_id_from_block(block)
        if not msg_id:
            skipped_count += 1
            continue
        if msg_id in existing_ids and msg_id not in overwrite_ids:
            skipped_count += 1
            continue
        append_blocks.append(block.strip())
        existing_ids.add(msg_id)

    # 새 블록이 들어온 ID만 교체
    if overwrite_ids:
        replaced_ids = {_extract_mail_id_from_block(b) for b in append_blocks}
        overwrite_ids &= replaced_ids

    added_count = len(append_blocks)

    if sync_mode == "rewrite":
        _delete_incremental_files(paths)

    if append_blocks:
        append_blocks.sort(key=_extract_block_for_sort)  # 오래된 대화가 위
        inc_content = "\n\n".join(append_blocks).strip() + "\n"
        if sync_mode == "rewrite":
            with open(paths.MAIL_LATEST_PATH, "w", encoding="utf-8") as f:
                f.write(_renumber_mail_blocks(inc_content))
        else:
            existing_lines = existing_text.splitlines()
            existing_clean = "\n".join(existing_lines).lstrip("\n")
            # 덮어쓸 날짜의 기존 블록 제거
            if overwrite_ids:
                kept_blocks = [
                    b for b in _split_mail_blocks(existing_clean)
                    if _extract_mail_id_from_block(b) not in overwrite_ids
                ]
                existing_clean = "\n\n".join(b.strip() for b in kept_blocks).strip()
            updated_content = inc_content + "\n" + existing_clean
            with open(paths.MAIL_LATEST_PATH, "w", encoding="utf-8") as f:
                f.write(_renumber_mail_blocks(updated_content.strip()))

        saved_mail_path = paths.MAIL_LATEST_PATH

        # 새로 추가된 ID 수집
        new_ids = set()
        for block in append_blocks:
            mid = _extract_mail_id_from_block(block)
            if mid:
                new_ids.add(mid)

    else:
        saved_mail_path = ""
        new_ids = set()

    print("[UPLOAD] added:", added_count)
    print("[UPLOAD] skipped:", skipped_count)
    if saved_mail_path:
        print("[UPLOAD] saved mail path:", os.path.abspath(saved_mail_path))

    # GraphRAG 파이프라인 실행
    graph_job_id = str(uuid.uuid4())[:8]

    if sync_mode == "rewrite":
        create_job(graph_job_id, job_type="index")
        update_job(graph_job_id, message="업로드 완료, 그래프 파이프라인 시작")
    else:
        create_job(graph_job_id, job_type="update")
        update_job(graph_job_id, message="업로드 완료, 그래프 업데이트 파이프라인 시작")

    env = os.environ.copy()
    env["PYTHONUNBUFFERED"] = "1"

    if sync_mode == "rewrite":
        update_dir = os.path.join(paths.GRAPHRAG_ROOT, "update_output")
        if os.path.exists(update_dir):
            shutil.rmtree(update_dir)
            print(f"[CLEAN] update_output 삭제 완료: {update_dir}")

        # CSV 작성이 끝난 뒤 GraphRAG 시작
        _build_mail_csv(paths)
        final_text = _read_latest_text(paths)
        total_mail_count = len([b for b in _split_mail_blocks(final_text) if _extract_mail_id_from_block(b)])
        print(f"[INDEX] RAG_ENGINE={RAG_ENGINE} 로 전체 인덱싱(rewrite) 시작 job_id={graph_job_id}")
        start_graph_pipeline_background(graph_job_id, paths, env, added_count=total_mail_count, mail_platform=mail_platform)

    else:
        # 새 대화만 증분 업데이트
        if new_ids:
            csv_path = _build_mail_csv(paths, mode="append", new_ids=new_ids)
            if csv_path:
                print(f"[INDEX] RAG_ENGINE={RAG_ENGINE} 로 증분 업데이트 시작 job_id={graph_job_id}")
                start_graph_update_pipeline_background(graph_job_id, paths, env)
            else:
                update_job(graph_job_id, status="done", message="CSV 없음, 업데이트 생략")
                print("[UPLOAD] CSV 생성 실패 → graphrag update 생략")
        else:
            # 추가할 대화가 없으면 전체 재인덱싱
            print("[UPLOAD] new_ids 없음 → 증분할 새 메일 없음, 전체 재인덱싱으로 전환")
            update_job(graph_job_id, message="증분 대상 없음 → 전체 재인덱싱으로 전환")

            _build_mail_csv(paths)
            final_text = _read_latest_text(paths)
            total_mail_count = len([b for b in _split_mail_blocks(final_text) if _extract_mail_id_from_block(b)])
            print(f"[INDEX] RAG_ENGINE={RAG_ENGINE} 로 전체 인덱싱(rewrite, 증분 폴백) 시작 job_id={graph_job_id}")
            start_graph_pipeline_background(graph_job_id, paths, env, added_count=total_mail_count, mail_platform=mail_platform)
            sync_mode = "rewrite"  # 응답에도 rewrite로 표시
            fallback_to_rewrite = True

    return jsonify({
        "ok": True,
        "requested_mode": requested_mode,
        "job_id": graph_job_id,
        "actual_mode": sync_mode,
        "fallback_to_rewrite": fallback_to_rewrite,
        "latest_path": os.path.abspath(paths.MAIL_LATEST_PATH),
        "saved_mail_path": os.path.abspath(saved_mail_path) if saved_mail_path else "",
        "attachment_dir": os.path.abspath(paths.ATTACHMENT_DIR),
        "content_length": len(content),
        "added_count": added_count,
        "skipped_count": skipped_count,
        "attachment_received_count": len(attachments),
        "attachment_extracted_count": extracted_count,
        "failed_attachments": failed_attachments,
    })

# 그래프 시각화용 JSON 반환, 없으면 빈 그래프
@app.route("/graph-data", methods=["GET", "OPTIONS"])
def graph_data():
    if request.method == "OPTIONS":
        return "", 200

    user_id = (request.args.get("user_id") or "").strip().lower()
    domain = _parse_domain(request.args.get("domain"))

    if domain is None:
        return jsonify({"ok": False, "error": "지원하지 않는 domain입니다."}), 400

    if not user_id:
        return jsonify({"ok": False, "error": "user_id가 비어있습니다."}), 400

    paths = UserPaths(BASE_DIR, user_id, domain)

    graph_json_path = paths.GRAPH_JSON_PATH

    if not os.path.exists(graph_json_path):
        return jsonify({"nodes": [], "edges": [], "error": "graph json not found"}), 200

    try:
        with open(graph_json_path, "rb") as f:
            raw = f.read().rstrip(b'\x00')  # 비정상 종료로 생긴 null 바이트 제거
        data = json.loads(raw.decode("utf-8"))
        print(f"[GRAPH-DATA] 반환: {len(data.get('nodes', []))} 노드")
        return jsonify(data)
    except Exception as e:
        print(f"[GRAPH-DATA] 에러: {e}")
        return jsonify({"nodes": [], "edges": [], "error": str(e)}), 500


# 참여자 아바타 이미지 반환
@app.route("/chatroom-person-avatar-image/<chatroom_id>/<filename>")
def chatroom_person_avatar_image(chatroom_id, filename):
    paths = UserPaths(BASE_DIR, chatroom_id, "messenger")
    return send_from_directory(paths.MESSAGE_AVATAR_IMAGES_DIR, filename)


# 기간 요약 삽화 이미지 반환
@app.route("/message-summary-image/<chatroom_id>/<filename>")
def message_summary_image(chatroom_id, filename):
    paths = UserPaths(BASE_DIR, chatroom_id, "messenger")
    return send_from_directory(paths.MESSAGE_SUMMARY_IMAGES_DIR, filename)


# 단톡방 목록 반환
@app.route("/messenger-chatrooms", methods=["POST"])
def send_messenger_chatrooms():
    data = request.json or {}
    start_date = (data.get("start_date") or "").strip() or None
    end_date   = (data.get("end_date") or "").strip() or None
    chatrooms = list_indexed_chatrooms(BASE_DIR, start_date, end_date)
    return jsonify({"data": {"chatrooms": chatrooms}})

# 전체 대화의 첫 날짜와 마지막 날짜 반환
@app.route("/messenger-date-range", methods=["POST"])
def send_messenger_date_range():
    return jsonify({"data": get_messenger_date_range(BASE_DIR)})

# 방의 최근 인덱싱 정보 반환
@app.route("/chatroom-sync-stats", methods=["POST"])
def send_chatroom_sync_stats():
    data = request.json or {}
    chatroom_id = data.get("chatroom_id", "").strip()

    if not chatroom_id:
        return jsonify({"error": "chatroom_id is required"}), 400

    return jsonify({
        "chatroom_id": chatroom_id,
        "data": get_chatroom_sync_stats(chatroom_id),
    })

# 방 이름 반환
@app.route("/chatroom-name", methods=["POST"])
def send_chatroom_name():
    data = request.json or {}
    chatroom_id = data.get("chatroom_id", "").strip()
    if not chatroom_id:
        return jsonify({"error": "chatroom_id is required"}), 400

    chatroom_name = get_chatroom_name(chatroom_id)
    if chatroom_name is None:
        return jsonify({"error": "chatroom not found"}), 404

    return jsonify({
        "chatroom_id": chatroom_id,
        "data": {"chatroom_name": chatroom_name},
    })

# 방 참여자 목록 반환
@app.route("/chatroom-people", methods=["POST"])
def send_chatroom_people():
    data = request.json or {}
    chatroom_id = data.get("chatroom_id", "").strip()

    if not chatroom_id:
        return jsonify({"error": "chatroom_id is required"}), 400

    people = get_chatroom_people(chatroom_id)
    if people is None:
        return jsonify({"error": "chatroom not found"}), 404

    paths = UserPaths(BASE_DIR, chatroom_id, "messenger")
    avatar_map = get_cached_chatroom_people_avatars(paths)
    for p in people:
        p["avatar_url"] = avatar_map.get(p["participant_id"])

    return jsonify({
        "chatroom_id": chatroom_id,
        "data": {"people": people},
    })

# 관계 종류별 개수와 순위 반환
@app.route("/chatroom-relationship-stats", methods=["POST"])
def send_chatroom_relationship_stats():
    data = request.json or {}
    chatroom_id = data.get("chatroom_id", "").strip()

    if not chatroom_id:
        return jsonify({"error": "chatroom_id is required"}), 400

    stats = get_chatroom_relationship_stats(chatroom_id)
    if stats is None:
        return jsonify({"error": "chatroom not found"}), 404

    return jsonify({
        "chatroom_id": chatroom_id,
        "data": stats,
    })

# 기간 안에 활동한 참여자 사이의 관계 반환
@app.route("/chatroom-relationships", methods=["POST"])
def send_chatroom_relationships():
    data = request.json or {}
    chatroom_id = data.get("chatroom_id", "").strip()
    start_date  = data.get("start_date", "").strip()
    end_date    = data.get("end_date", "").strip()

    if not chatroom_id:
        return jsonify({"error": "chatroom_id is required"}), 400
    if not start_date or not end_date:
        return jsonify({"error": "start_date and end_date are required"}), 400

    # 활동 참여자 이름 목록 필요
    people = get_chatroom_people_stats(chatroom_id, start_date, end_date)
    if people is None:
        return jsonify({"error": "chatroom not found"}), 404

    paths = UserPaths(BASE_DIR, chatroom_id, "messenger")
    active_names = {p["name"] for p in people}
    relationships = get_chatroom_relationships(paths, active_names)

    return jsonify({
        "chatroom_id": chatroom_id,
        "start_date":  start_date,
        "end_date":    end_date,
        "data": {
            "relationships": relationships,
        },
    })

# 참여자 설명, 메시지 수, 아바타 반환
@app.route("/chatroom-person-detail", methods=["POST"])
def send_chatroom_person_detail():
    data = request.json or {}
    chatroom_id    = data.get("chatroom_id", "").strip()
    participant_id = data.get("participant_id", "").strip() or None
    start_date     = data.get("start_date", "").strip()
    end_date       = data.get("end_date", "").strip()

    if not chatroom_id:
        return jsonify({"error": "chatroom_id is required"}), 400
    if not start_date or not end_date:
        return jsonify({"error": "start_date and end_date are required"}), 400

    people = get_chatroom_person_detail(chatroom_id, start_date, end_date, participant_id)
    if people is None:
        if participant_id:
            return jsonify({"error": "person not found"}), 404
        return jsonify({"error": "chatroom not found"}), 404

    paths = UserPaths(BASE_DIR, chatroom_id, "messenger")
    avatar_map = get_cached_chatroom_people_avatars(paths)
    for p in people:
        p["avatar_url"] = avatar_map.get(p["participant_id"])

    return jsonify({
        "chatroom_id":    chatroom_id,
        "participant_id": participant_id,
        "start_date":     start_date,
        "end_date":       end_date,
        "data": {
            "people": people,
        },
    })

# 월별, 연별 분위기 점수와 설명 반환
@app.route("/chatroom-mood", methods=["POST"])
def send_chatroom_mood():
    data = request.json or {}
    chatroom_id = data.get("chatroom_id", "").strip()
    start_date  = data.get("start_date", "").strip()
    end_date    = data.get("end_date", "").strip()

    if not chatroom_id:
        return jsonify({"error": "chatroom_id is required"}), 400
    if not start_date or not end_date:
        return jsonify({"error": "start_date and end_date are required"}), 400

    mood = get_chatroom_mood(chatroom_id, start_date, end_date)
    if mood is None:
        return jsonify({"error": "chatroom not found"}), 404

    return jsonify({
        "chatroom_id": chatroom_id,
        "start_date":  start_date,
        "end_date":    end_date,
        "data": mood,
    })

# 참여자의 키워드별 언급 수 반환
@app.route("/chatroom-keywords-by-person", methods=["POST"])
def send_chatroom_keywords_by_person():
    data = request.json or {}
    chatroom_id    = data.get("chatroom_id", "").strip()
    participant_id = data.get("participant_id", "").strip()
    start_date     = data.get("start_date", "").strip()
    end_date       = data.get("end_date", "").strip()

    if not chatroom_id:
        return jsonify({"error": "chatroom_id is required"}), 400
    if not participant_id:
        return jsonify({"error": "participant_id is required"}), 400
    if not start_date or not end_date:
        return jsonify({"error": "start_date and end_date are required"}), 400

    keywords = get_chatroom_keywords_by_person(chatroom_id, start_date, end_date, participant_id)
    if keywords is None:
        return jsonify({"error": "chatroom not found"}), 404
    if keywords is False:
        return jsonify({"error": "person not found"}), 404

    return jsonify({
        "chatroom_id":    chatroom_id,
        "participant_id": participant_id,
        "start_date":     start_date,
        "end_date":       end_date,
        "data": {
            "keywords": keywords,
        },
    })

# 방 전체의 키워드 순위 반환
@app.route("/chatroom-keyword-stats", methods=["POST"])
def send_chatroom_keyword_stats():
    data = request.json or {}
    chatroom_id = data.get("chatroom_id", "").strip()

    if not chatroom_id:
        return jsonify({"error": "chatroom_id is required"}), 400

    stats = get_chatroom_keyword_stats(chatroom_id)
    if stats is None:
        return jsonify({"error": "chatroom not found"}), 404

    return jsonify({
        "chatroom_id": chatroom_id,
        "data": stats,
    })

# 방의 월별 메시지 수 반환
@app.route("/chatroom-monthly-message-stats", methods=["POST"])
def send_chatroom_monthly_message_stats():
    data = request.json or {}
    chatroom_id = data.get("chatroom_id", "").strip()

    if not chatroom_id:
        return jsonify({"error": "chatroom_id is required"}), 400

    stats = get_chatroom_monthly_message_stats(chatroom_id)
    if stats is None:
        return jsonify({"error": "chatroom not found"}), 404

    return jsonify({
        "chatroom_id": chatroom_id,
        "data": {"monthly": stats},
    })

# 방의 월별 키워드 반환
@app.route("/chatroom-keyword-monthly-stats", methods=["POST"])
def send_chatroom_keyword_monthly_stats():
    data = request.json or {}
    chatroom_id = data.get("chatroom_id", "").strip()
    start_date  = (data.get("start_date") or "").strip() or None
    end_date    = (data.get("end_date") or "").strip() or None

    if not chatroom_id:
        return jsonify({"error": "chatroom_id is required"}), 400

    stats = get_chatroom_keyword_monthly_stats(chatroom_id, start_date, end_date)
    if stats is None:
        return jsonify({"error": "chatroom not found"}), 404

    return jsonify({
        "chatroom_id": chatroom_id,
        "data": stats,
    })

# 특정 월의 날짜별 키워드 반환
@app.route("/chatroom-keyword-daily-stats", methods=["POST"])
def send_chatroom_keyword_daily_stats():
    data = request.json or {}
    chatroom_id = data.get("chatroom_id", "").strip()
    month       = data.get("month", "").strip()

    if not chatroom_id:
        return jsonify({"error": "chatroom_id is required"}), 400
    if not month:
        return jsonify({"error": "month is required"}), 400

    stats = get_chatroom_keyword_daily_stats(chatroom_id, month)
    if stats is None:
        return jsonify({"error": "chatroom not found"}), 404

    return jsonify({
        "chatroom_id": chatroom_id,
        "month":       month,
        "data": stats,
    })

# 특정 날짜에 키워드를 언급한 참여자 반환
@app.route("/chatroom-keyword-mentioners", methods=["POST"])
def send_chatroom_keyword_mentioners():
    data = request.json or {}
    chatroom_id = data.get("chatroom_id", "").strip()
    date        = data.get("date", "").strip()
    keyword     = data.get("keyword", "").strip()

    if not chatroom_id:
        return jsonify({"error": "chatroom_id is required"}), 400
    if not date:
        return jsonify({"error": "date is required"}), 400
    if not keyword:
        return jsonify({"error": "keyword is required"}), 400

    mentioners = get_chatroom_keyword_mentioners(chatroom_id, date, keyword)
    if mentioners is None:
        return jsonify({"error": "chatroom not found"}), 404

    paths = UserPaths(BASE_DIR, chatroom_id, "messenger")
    avatar_map = get_cached_chatroom_people_avatars(paths)
    for m in mentioners:
        m["avatar_url"] = avatar_map.get(m["participant_id"])

    return jsonify({
        "chatroom_id": chatroom_id,
        "date":        date,
        "keyword":     keyword,
        "data": mentioners,
    })

# 참여자의 월별 메시지 수 반환
@app.route("/chatroom-person-monthly-stats", methods=["POST"])
def send_chatroom_person_monthly_stats():
    data = request.json or {}
    chatroom_id    = data.get("chatroom_id", "").strip()
    participant_id = data.get("participant_id", "").strip()
    start_date     = (data.get("start_date") or "").strip() or None
    end_date       = (data.get("end_date") or "").strip() or None

    if not chatroom_id:
        return jsonify({"error": "chatroom_id is required"}), 400
    if not participant_id:
        return jsonify({"error": "participant_id is required"}), 400

    stats = get_chatroom_person_monthly_stats(chatroom_id, participant_id, start_date, end_date)
    if stats is None:
        return jsonify({"error": "chatroom not found"}), 404
    if stats is False:
        return jsonify({"error": "person not found"}), 404

    return jsonify({
        "chatroom_id":    chatroom_id,
        "participant_id": participant_id,
        "data": stats,
    })

# 참여자의 날짜별 메시지 수 반환
@app.route("/chatroom-person-daily-stats", methods=["POST"])
def send_chatroom_person_daily_stats():
    data = request.json or {}
    chatroom_id    = data.get("chatroom_id", "").strip()
    participant_id = data.get("participant_id", "").strip()
    month          = data.get("month", "").strip()

    if not chatroom_id:
        return jsonify({"error": "chatroom_id is required"}), 400
    if not participant_id:
        return jsonify({"error": "participant_id is required"}), 400
    if not month:
        return jsonify({"error": "month is required"}), 400

    stats = get_chatroom_person_daily_stats(chatroom_id, participant_id, month)
    if stats is None:
        return jsonify({"error": "chatroom not found"}), 404
    if stats is False:
        return jsonify({"error": "person not found"}), 404

    return jsonify({
        "chatroom_id":    chatroom_id,
        "participant_id": participant_id,
        "month":          month,
        "data": stats,
    })

# 하루 대화 원문을 시간순 반환
@app.route("/chatroom-day-messages", methods=["POST"])
def send_chatroom_day_messages():
    data = request.json or {}
    chatroom_id = data.get("chatroom_id", "").strip()
    date        = data.get("date", "").strip()

    if not chatroom_id:
        return jsonify({"error": "chatroom_id is required"}), 400
    if not date:
        return jsonify({"error": "date is required"}), 400

    messages = get_chatroom_day_messages(BASE_DIR, chatroom_id, date)
    if messages is None:
        return jsonify({"error": "chatroom not found"}), 404

    return jsonify({
        "chatroom_id": chatroom_id,
        "date":        date,
        "data": {"messages": messages},
    })

# 월별, 연별 요약과 주요 인물 반환
@app.route("/chatroom-summaries", methods=["POST"])
def send_chatroom_summaries():
    data = request.json or {}
    chatroom_id    = data.get("chatroom_id", "").strip()
    summarize_unit = data.get("summarize_unit", "").strip()

    if not chatroom_id:
        return jsonify({"error": "chatroom_id is required"}), 400
    if summarize_unit not in ("monthly", "yearly"):
        return jsonify({"error": "summarize_unit must be 'monthly' or 'yearly'"}), 400

    summaries = get_chatroom_summaries(chatroom_id, summarize_unit)
    if summaries is None:
        return jsonify({"error": "chatroom not found"}), 404

    people = get_chatroom_people(chatroom_id) or []
    people_map = {p["name"]: p for p in people}

    for s in summaries:
        s["contacts"] = [
            {
                "person_name": name,
                "description": people_map.get(name, {}).get("description"),
                "short_bio":    people_map.get(name, {}).get("short_bio"),
            }
            for name in s["contacts"]
        ]

    return jsonify({
        "chatroom_id":    chatroom_id,
        "summarize_unit": summarize_unit,
        "data": {
            "summaries": summaries,
        },
    })


# 블록 ID에 해당하는 대화 원문 반환
# 통계 DB에 없는 방도 있어 parquet을 직접 읽음
@app.route("/messenger-body-by-ids", methods=["POST"])
def send_messenger_body_by_ids():
    from util.message_statics import _parse_message_blocks_from_parquet

    data = request.json or {}
    # account가 null로 오는 경우 대비
    account = (data.get("account") or "").strip()
    mail_id = (data.get("mail_id") or "").strip()  # 블록 ID, 2022-08-21_01 형식

    if not account:
        return jsonify({"error": "account is required"}), 400
    if not mail_id:
        return jsonify({"error": "mail_id is required"}), 400

    paths = UserPaths(BASE_DIR, account, "messenger")
    blocks = _parse_message_blocks_from_parquet(paths)
    block = next((b for b in blocks if b.get("block_id") == mail_id), None)
    if block is None:
        return jsonify({"error": "대화를 찾을 수 없습니다."}), 404

    return jsonify({
        "id": mail_id,
        "account": account,
        "room_name": block.get("chatroom_name") or account,
        "date": block.get("block_date") or "",
        "messages": block.get("messages") or [],
    })


# 카카오톡 대화 업로드와 인덱싱 작업 시작
@app.route("/message-upload", methods=["POST"])
def message_upload():
    data = request.json or {}
    raw_text = data.get("content") or ""
    room_name_input = (data.get("room_name") or "").strip()
    sync_mode = data.get("sync_mode") or "append"
    filename_hint = (data.get("filename") or "").strip()

    if not raw_text.strip():
        return jsonify({"ok": False, "error": "대화 내용이 비어있습니다."}), 400

    room_name = room_name_input or guess_room_name(raw_text, filename_hint or "카카오톡 대화")
    room_id = build_room_id(room_name)

    # 인덱싱 전에 방 이름 저장
    try:
        set_account_room_name(UserPaths(BASE_DIR, room_id, "messenger"), room_name)
    except Exception as e:
        print(f"[WARN] set_account_room_name 실패(치명적이지 않음): {e}")

    job_id = str(uuid.uuid4())[:8]
    create_job(job_id, job_type="message_upload")

    # 대화를 블록으로 변환해 업로드 처리
    def _worker():
        update_job(job_id, status="running", message="카카오톡 대화 파싱 중")
        broadcast({"type": "progress", "job_id": job_id, "message": "카카오톡 대화 파싱 중"})

        try:
            messages = parse_message_export(raw_text)
            blocks = build_message_blocks(messages, room_name)
        except Exception as e:
            traceback.print_exc()
            update_job(job_id, status="error", message="실패", error=f"파싱 중 오류: {e}")
            broadcast({"type": "failed", "job_id": job_id, "message": f"파싱 중 오류: {e}"})
            return

        if not blocks:
            result = {"ok": True, "added_count": 0, "skipped_count": 0, "message": "파싱된 대화가 없습니다.", "room_id": room_id}
            update_job(job_id, status="done", message="완료", result=result)
            broadcast({"type": "done", "job_id": job_id, "message": "완료", "result": result})
            return

        content = "\n\n".join(blocks).strip() + "\n"
        filename = f"message_{datetime.datetime.now().strftime('%Y-%m-%d_%H%M%S')}.txt"

        update_job(job_id, message="파싱한 대화 저장/인덱싱 준비 중")
        broadcast({"type": "progress", "job_id": job_id, "message": "파싱한 대화 저장/인덱싱 준비 중"})

        try:
            with app.test_request_context(
                "/upload", method="POST",
                json={
                    "filename": filename,
                    "content": content,
                    "attachment": [],
                    "syncmode": sync_mode,
                    "user_id": room_id,
                    "mail_platform": "message",
                    "domain": "messenger",
                },
                content_type="application/json",
            ):
                result = upload()
        except Exception as e:
            traceback.print_exc()
            update_job(job_id, status="error", message="실패", error=f"업로드 처리 중 오류: {e}")
            broadcast({"type": "failed", "job_id": job_id, "message": f"업로드 처리 중 오류: {e}"})
            return

        body, status_code = result if isinstance(result, tuple) else (result, 200)
        try:
            body_data = body.get_json()
        except Exception:
            body_data = None

        if status_code >= 400 or not body_data:
            error_msg = (body_data or {}).get("error", "업로드 처리 실패")
            update_job(job_id, status="error", message="실패", error=error_msg)
            broadcast({"type": "failed", "job_id": job_id, "message": error_msg})
            return

        body_data["room_id"] = room_id
        body_data["room_name"] = room_name
        update_job(job_id, status="done", message="완료", result=body_data)
        broadcast({"type": "done", "job_id": job_id, "message": "완료", "result": body_data})

    threading.Thread(target=_worker, daemon=True).start()
    return jsonify({"ok": True, "jobId": job_id, "room_id": room_id, "room_name": room_name})

# 업로드 작업 상태 반환
@app.route('/message-upload-status/<job_id>', methods=['GET'])
def message_upload_status(job_id):
    job = get_job(job_id)
    if not job:
        return jsonify({"status": "not_found"}), 404

    return jsonify({
        "status": job["status"],
        "message": job.get("message", ""),
        "result": job.get("result"),
        "error": job.get("error"),
    })

# 저장 없이 방 이름, 참여자, 기간 미리보기
@app.route("/message-preview", methods=["POST"])
def message_preview():
    data = request.json or {}
    raw_text = data.get("content") or ""
    filename_hint = (data.get("filename") or "").strip()

    if not raw_text.strip():
        return jsonify({"ok": False, "error": "대화 내용이 비어있습니다."}), 400

    try:
        messages = [m for m in parse_message_export(raw_text) if not m.get("is_system")]
    except Exception as e:
        return jsonify({"ok": False, "error": f"파싱 중 오류: {e}"}), 400

    counts = {}
    for m in messages:
        counts[m["sender"]] = counts.get(m["sender"], 0) + 1
    dates = [m["dt"].date() for m in messages]

    return jsonify({
        "ok": True,
        "data": {
            "room_name": guess_room_name(raw_text, filename_hint or "카카오톡 대화"),
            "message_count": len(messages),
            "participants": [{"name": k, "message_count": v} for k, v in counts.items()],
            "start_date": min(dates).isoformat() if dates else None,
            "end_date": max(dates).isoformat() if dates else None,
        },
    })

# 계정 또는 대화방 목록 반환
@app.route("/accounts", methods=["GET"])
def accounts_route():
    domain = _parse_domain(request.args.get("domain"))

    if domain is None:
        return jsonify({"error": "지원하지 않는 domain입니다."}), 400

    return jsonify({"accounts": list_accounts(BASE_DIR, domain)})


# 요청의 파일 읽기, 없으면 None
def _read_upload_file():
    f = request.files.get("file")
    return f.read() if f else None

# 매칭 후보 이름 목록 읽기, 없으면 제한 없음
# 반복 필드와 JSON 배열 모두 허용
def _read_candidates():
    if "candidates" not in request.form:
        return None
    names = []
    for raw in request.form.getlist("candidates"):
        raw = (raw or "").strip()
        if raw.startswith("["):
            try:
                names.extend(str(n) for n in json.loads(raw))
                continue
            except ValueError:
                pass
        names.append(raw)
    return names

# 사진을 저장하고 얼굴과 이름 연결
@app.route("/photo-upload", methods=["POST"])
def photo_upload():
    data = _read_upload_file()
    if not data:
        return jsonify({"ok": False, "error": "file이 없습니다."}), 400
    try:
        result = save_photo(data, request.form.get("name"), _read_candidates())
    except UnsupportedImageError as e:
        return jsonify({"ok": False, "error": str(e)}), 400
    except Exception as e:
        traceback.print_exc()
        return jsonify({"ok": False, "error": f"사진 저장 실패: {e}"}), 500
    return jsonify({"ok": True, **result})

# 저장 없이 사진 속 얼굴 매칭
@app.route("/photo-match", methods=["POST"])
def photo_match():
    data = _read_upload_file()
    if not data:
        return jsonify({"ok": False, "error": "file이 없습니다."}), 400
    try:
        result = match_photo(data, _read_candidates())
    except UnsupportedImageError as e:
        return jsonify({"ok": False, "error": str(e)}), 400
    except Exception as e:
        traceback.print_exc()
        return jsonify({"ok": False, "error": f"매칭 실패: {e}"}), 500
    return jsonify({"ok": True, **result})

# 사진 썸네일 반환
@app.route("/photo-thumbnail/<photo_id>", methods=["GET"])
def photo_thumbnail(photo_id):
    thumb = get_photo_thumbnail(photo_id)
    if thumb is None:
        return jsonify({"error": "사진이 없습니다."}), 404
    return Response(thumb, mimetype="image/jpeg")

# 이름에 해당하는 얼굴 사진 반환
@app.route("/person-face", methods=["GET"])
def person_face():
    try:
        random_pick = request.args.get("random") == "1"
        face = get_person_face_crop(request.args.get("name"), random_pick)
    except Exception as e:
        traceback.print_exc()
        return jsonify({"error": f"얼굴 이미지 생성 실패: {e}"}), 500
    if face is None:
        return jsonify({"error": "이 이름으로 저장된 얼굴이 없습니다."}), 404
    # 랜덤 요청은 캐시 안 함
    cache = "no-store" if random_pick else "max-age=300"
    return Response(face, mimetype="image/jpeg", headers={"Cache-Control": cache})


if __name__ == '__main__':
    app.run(host='0.0.0.0', port=80, debug=False)
