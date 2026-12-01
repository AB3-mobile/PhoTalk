# 인덱싱 진행 상황을 구독자에게 전달하는 파일이다.
# This file broadcasts the indexing progress to the subscribers.

import threading
import queue
import json

_queues: list[queue.Queue] = []
_lock = threading.Lock()


# 구독 큐 생성과 등록
def subscribe() -> queue.Queue:
    q: queue.Queue = queue.Queue(maxsize=30)
    with _lock:
        _queues.append(q)
    return q


# 구독 해제
def unsubscribe(q: queue.Queue) -> None:
    with _lock:
        if q in _queues:
            _queues.remove(q)


# 모든 구독자에게 전송, 가득 찬 큐는 제거
def broadcast(data: dict) -> None:
    with _lock:
        dead = []
        for q in _queues:
            try:
                q.put_nowait(data)
            except queue.Full:
                dead.append(q)
        for q in dead:
            _queues.remove(q)
