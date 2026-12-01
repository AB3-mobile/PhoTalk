# 비동기 작업의 상태를 메모리에 관리하는 파일이다.
# This file manages the state of asynchronous jobs in memory.

import threading
import time

# 작업 상태 저장소, 서버 재시작 시 초기화
_jobs = {}
# 동시 수정 방지용 잠금
_jobs_lock = threading.Lock()


# 새 작업 등록
def create_job(job_id, job_type="index"):
    with _jobs_lock:
        _jobs[job_id] = {
            "job_id": job_id,
            "job_type": job_type,
            "status": "queued",  # queued, running, done, failed
            "progress": 0,
            "message": "대기 중",
            "result": None,
            "error": None,
            "logs": [],
            "started_at": time.time(),
            "finished_at": None,
        }


# 작업 상태 갱신
def update_job(job_id, **kwargs):
    with _jobs_lock:
        if job_id in _jobs:
            _jobs[job_id].update(kwargs)
        else:
            print(f"[JOB_STORE] update_job failed: unknown job_id={job_id}")


# 작업 로그 추가
def append_job_log(job_id, line):
    with _jobs_lock:
        if job_id in _jobs:
            _jobs[job_id]["logs"].append(line)
            _jobs[job_id]["logs"] = _jobs[job_id]["logs"][-100:]  # 최근 100줄만 유지
        else:
            print(f"[JOB_STORE] append_job_log failed: unknown job_id={job_id}")


# 작업 정보 복사본 반환
def get_job(job_id):
    with _jobs_lock:
        job = _jobs.get(job_id)
        if not job:
            return None
        return dict(job)


# 전체 작업 목록 반환
def get_all_jobs():
    with _jobs_lock:
        return {job_id: dict(job) for job_id, job in _jobs.items()}
