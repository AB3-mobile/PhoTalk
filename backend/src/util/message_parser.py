# 카카오톡 대화 파일을 읽어 메시지와 블록으로 바꾸는 파일이다.
# This file parses KakaoTalk exports into messages and blocks.

import re
import hashlib
import datetime

from config.settings import MAIL_BLOCK_SEP

# 긴 하루 대화는 블록을 나눠 저장
MESSAGE_MAX_MESSAGES_PER_BLOCK = 400

# 모바일 형식: 2024년 1월 1일 오후 3:20, 홍길동 : 내용
_MOBILE_MSG_RE = re.compile(
    r'^(?P<y>\d{4})년\s*(?P<mo>\d{1,2})월\s*(?P<d>\d{1,2})일\s+(?P<ap>오전|오후)\s*(?P<h>\d{1,2}):(?P<mi>\d{2}),\s*(?P<name>.+?)\s*:\s*(?P<msg>.*)$'
)
# 모바일 대체 형식: 2024. 1. 1. 오후 3:20, 홍길동 : 내용
_MOBILE_MSG_ALT_RE = re.compile(
    r'^(?P<y>\d{4})\.\s*(?P<mo>\d{1,2})\.\s*(?P<d>\d{1,2})\.\s+(?P<ap>오전|오후)\s*(?P<h>\d{1,2}):(?P<mi>\d{2}),\s*(?P<name>.+?)\s*:\s*(?P<msg>.*)$'
)
# 모바일 입장, 퇴장 등 시스템 메시지
_MOBILE_SYS_RE = re.compile(
    r'^(?P<y>\d{4})년\s*(?P<mo>\d{1,2})월\s*(?P<d>\d{1,2})일\s+(?P<ap>오전|오후)\s*(?P<h>\d{1,2}):(?P<mi>\d{2}):\s*(?P<msg>.*)$'
)
# PC 형식: [홍길동] [오후 3:20] 내용, 날짜는 구분선에만 표시
_PC_MSG_RE = re.compile(
    r'^\[(?P<name>.+?)\]\s*\[(?P<ap>오전|오후)\s*(?P<h>\d{1,2}):(?P<mi>\d{2})\]\s*(?P<msg>.*)$'
)
# PC 날짜 구분선
_DATE_SEP_RE = re.compile(
    r'^-+\s*(?P<y>\d{4})년\s*(?P<mo>\d{1,2})월\s*(?P<d>\d{1,2})일.*-+$'
)
# 대시 없는 모바일 날짜 줄
_BARE_DATE_SEP_RE = re.compile(
    r'^(?P<y>\d{4})년\s*(?P<mo>\d{1,2})월\s*(?P<d>\d{1,2})일\s*(?:월요일|화요일|수요일|목요일|금요일|토요일|일요일)?\s*$'
)
# 첫 줄에서 방 이름 추출용
_ROOM_NAME_HINT_RE = re.compile(r'카카오톡\s*대화\s*[:：]?\s*(?P<name>.+)')


# 오전, 오후 시각을 24시간제로 변환
def _to_24h(ap: str, h) -> int:
    h = int(h)
    if ap == "오후" and h != 12:
        return h + 12
    if ap == "오전" and h == 12:
        return 0
    return h


# 모바일과 PC 형식을 메시지 목록으로 변환
def parse_message_export(raw_text: str) -> list[dict]:
    messages: list[dict] = []
    current_date = None  # PC 형식의 현재 날짜

    for raw_line in raw_text.splitlines():
        line = raw_line.rstrip()
        if not line.strip():
            continue

        m = _DATE_SEP_RE.match(line) or _BARE_DATE_SEP_RE.match(line)
        if m:
            current_date = datetime.date(int(m.group("y")), int(m.group("mo")), int(m.group("d")))
            continue

        m = _MOBILE_MSG_RE.match(line) or _MOBILE_MSG_ALT_RE.match(line)
        if m:
            dt = datetime.datetime(
                int(m.group("y")), int(m.group("mo")), int(m.group("d")),
                _to_24h(m.group("ap"), m.group("h")), int(m.group("mi")),
            )
            current_date = dt.date()
            messages.append({"dt": dt, "sender": m.group("name").strip(), "text": m.group("msg"), "is_system": False})
            continue

        m = _MOBILE_SYS_RE.match(line)
        if m:
            dt = datetime.datetime(
                int(m.group("y")), int(m.group("mo")), int(m.group("d")),
                _to_24h(m.group("ap"), m.group("h")), int(m.group("mi")),
            )
            current_date = dt.date()
            messages.append({"dt": dt, "sender": None, "text": m.group("msg"), "is_system": True})
            continue

        m = _PC_MSG_RE.match(line)
        if m and current_date:
            dt = datetime.datetime(
                current_date.year, current_date.month, current_date.day,
                _to_24h(m.group("ap"), m.group("h")), int(m.group("mi")),
            )
            messages.append({"dt": dt, "sender": m.group("name").strip(), "text": m.group("msg"), "is_system": False})
            continue

        # 패턴에 없는 줄은 직전 메시지에 이어 붙임
        if messages:
            messages[-1]["text"] += "\n" + line

    return messages


# 방 이름 추출, 실패 시 fallback 반환
def guess_room_name(raw_text: str, fallback: str) -> str:
    for line in raw_text.splitlines()[:5]:
        line = line.strip()
        if not line:
            continue
        m = _ROOM_NAME_HINT_RE.search(line)
        if m and m.group("name").strip():
            return m.group("name").strip()
        break  # 첫 번째 내용 줄만 확인
    return fallback


# 날짜별로 묶어 인덱싱용 블록 생성
def build_message_blocks(messages: list[dict], room_name: str, max_per_block: int = MESSAGE_MAX_MESSAGES_PER_BLOCK) -> list[str]:
    if not messages:
        return []

    ordered = sorted(messages, key=lambda m: m["dt"])

    groups: dict[datetime.date, list[dict]] = {}
    for msg in ordered:
        groups.setdefault(msg["dt"].date(), []).append(msg)

    blocks = []
    block_index = 0
    for date in sorted(groups.keys()):
        day_messages = groups[date]
        for chunk_start in range(0, len(day_messages), max_per_block):
            chunk = day_messages[chunk_start:chunk_start + max_per_block]
            block_index += 1
            chunk_seq = chunk_start // max_per_block + 1
            mail_id = f"{date.isoformat()}_{chunk_seq:02d}"

            participants = []
            seen = set()
            for msg in chunk:
                if msg["is_system"] or not msg["sender"]:
                    continue
                if msg["sender"] not in seen:
                    seen.add(msg["sender"])
                    participants.append(msg["sender"])

            body_lines = []
            for msg in chunk:
                time_str = msg["dt"].strftime("%H:%M")
                if msg["is_system"]:
                    body_lines.append(f"{time_str} [알림] {msg['text']}")
                else:
                    body_lines.append(f"{time_str} {msg['sender']}: {msg['text']}")

            block_text = "\n".join([
                MAIL_BLOCK_SEP,
                f"[대화 {block_index}]",
                "",
                f"ID: {mail_id}",
                f"채팅방: {room_name}",
                f"날짜: {date.isoformat()}",
                "참여자: " + (", ".join(participants) if participants else "알 수 없음"),
                "",
                "[대화 내용]",
                "\n".join(body_lines),
                MAIL_BLOCK_SEP,
            ])
            blocks.append(block_text)

    return blocks


# 방 이름을 해시해 고정 길이 ID 생성
def build_room_id(room_name: str) -> str:
    normalized = (room_name or "").strip()
    return hashlib.sha1(normalized.encode("utf-8")).hexdigest()
