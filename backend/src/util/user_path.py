# 계정별 파일 경로와 계정 정보를 관리하는 파일이다.
# This file manages the file paths and information of each account.

import re,os
import json
import shutil
from config.settings import GRAPHRAG_SETTINGS_DIR, GRAPHRAG_PROMPTS_DIR, RAG_ENGINE

# 계정 폴더의 정보 파일 이름
ACCOUNT_META_FILENAME = "account.json"

# 해시 부분만 폴더명으로 사용
_MSG_ROOM_ID_RE = re.compile(r"\[msg_([0-9a-f]{8})\]\s*$")

# 계정 ID를 안전한 폴더명으로 변환
def _mail_to_dir_name(user_id: str) -> str:
    m = _MSG_ROOM_ID_RE.search(user_id)
    if m:
        return f"msg_{m.group(1)}"
    s = user_id.strip().lower()
    s = s.replace("@", "_at_")
    s = s.replace(".", "_")
    s = s.replace("+", "_plus_")
    s = re.sub(r"[^a-z0-9_]", "_", s)
    return s

# 계정의 모든 파일 경로 모음
class UserPaths:
    # 경로 계산과 계정 정보 파일 생성
    def __init__(self, base_dir: str, user_id: str, domain: str):
        self.BASE_DIR = base_dir
        self.USER_ID = user_id
        self.DOMAIN = domain

        dir_name = _mail_to_dir_name(user_id)

        # 도메인 아래에 계정 폴더 배치
        self.USER_ROOT = os.path.join(base_dir, "user_data", domain, dir_name)

        # GraphRAG 데이터 위치
        self.DOMAIN_ROOT = os.path.join(self.USER_ROOT, "graphrag")     
        self.GRAPHRAG_ROOT = os.path.join(self.DOMAIN_ROOT, "parquet")

        self.USER_GRAPH_SETTINGS_PATH = os.path.join(self.GRAPHRAG_ROOT, "settings.yaml")
        self.USER_GRAPH_PROMPTS_PATH = os.path.join(self.GRAPHRAG_ROOT, "prompts")

        self.GRAPH_JSON_PATH = os.path.join(self.DOMAIN_ROOT, "json", "graph_data.json")
        self.GRAPH_BUILD_SCRIPT = os.path.join(base_dir, "src", "graphrag_parquet2json.py")

        # 원본 대화와 첨부파일 위치
        self.MAIL_DIR = os.path.join(self.GRAPHRAG_ROOT, "input")

        self.MAIL_LATEST_PATH = os.path.join(self.MAIL_DIR, "latest.txt")
        self.ATTACHMENT_DIR = os.path.join(self.MAIL_DIR, "attachments")

        self.PARQUET_DIR = os.path.join(self.DOMAIN_ROOT, "parquet", "output")  # parquet 저장 폴더
        self.ENTITIES_PATH = os.path.join(self.PARQUET_DIR, "entities.parquet")  # 엔티티 목록
        self.RELATIONSHIPS_PATH = os.path.join(self.PARQUET_DIR, "relationships.parquet")  # 관계 목록
        self.COMMUNITIES_PATH = os.path.join(self.PARQUET_DIR, "communities.parquet")  # 커뮤니티 정보

        # 통계, 요약, 아바타 저장 위치
        self.MAIL_STATICS_PATH = os.path.join(self.PARQUET_DIR, "statics")
        self.MAIL_CONTACTS_PATH = os.path.join(self.MAIL_STATICS_PATH, "mail_contact_stats.json")
        self.MAIL_KEYWORDS_PATH  = os.path.join(self.MAIL_STATICS_PATH, "mail_keyword_stats.json")
        self.MAIL_SUMMARIES_PATH = os.path.join(self.MAIL_STATICS_PATH, "mail_summaries.json")
        self.MAIL_SUMMARY_IMAGES_DIR = os.path.join(self.MAIL_STATICS_PATH, "mail_summary_images")
        self.MAIL_PHOTOS_PATH    = os.path.join(self.MAIL_STATICS_PATH, "contact_photos.json")
        self.MAIL_AVATARS_PATH  = os.path.join(self.MAIL_STATICS_PATH, "person_avatars.json")
        self.AVATAR_IMAGES_DIR  = os.path.join(self.MAIL_STATICS_PATH, "avatars")
        self.MAIL_MESSAGE_CACHE_PATH = os.path.join(self.MAIL_STATICS_PATH, "mail_message_cache.json")
        self.CHATROOM_PEOPLE_MESSAGES_PATH = os.path.join(self.MAIL_STATICS_PATH, "chatroom_people_messages.json")
        self.MESSAGE_KEYWORDS_PATH = os.path.join(self.MAIL_STATICS_PATH, "message_keyword_stats.json")
        self.MESSAGE_SUMMARIES_PATH = os.path.join(self.MAIL_STATICS_PATH, "message_summaries.json")
        self.MESSAGE_SUMMARY_IMAGES_DIR = os.path.join(self.MAIL_STATICS_PATH, "message_summary_images")
        self.MESSAGE_MOOD_PATH = os.path.join(self.MAIL_STATICS_PATH, "message_mood.json")
        self.MESSAGE_AVATARS_PATH = os.path.join(self.MAIL_STATICS_PATH, "chatroom_people_avatars.json")
        self.MESSAGE_AVATAR_IMAGES_DIR = os.path.join(self.MAIL_STATICS_PATH, "chatroom_avatars")
        self.UPDATE_DIR = os.path.join(self.GRAPHRAG_ROOT, "update_output")
        self.ACCOUNT_META_PATH = os.path.join(self.USER_ROOT, ACCOUNT_META_FILENAME)
        _ensure_account_meta(self)

# 계정 정보 파일이 없으면 생성
def _ensure_account_meta(paths: "UserPaths"):
    if os.path.exists(paths.ACCOUNT_META_PATH):
        return
    try:
        os.makedirs(paths.USER_ROOT, exist_ok=True)
        with open(paths.ACCOUNT_META_PATH, "w", encoding="utf-8") as f:
            json.dump({"user_id": paths.USER_ID}, f, ensure_ascii=False)
    except OSError:
        pass

# 채팅방 이름 저장, 인덱싱 전 표시용
def set_account_room_name(paths: "UserPaths", room_name: str):
    if not room_name:
        return
    try:
        os.makedirs(paths.USER_ROOT, exist_ok=True)
        meta = {}
        if os.path.exists(paths.ACCOUNT_META_PATH):
            try:
                with open(paths.ACCOUNT_META_PATH, "r", encoding="utf-8") as f:
                    meta = json.load(f)
            except (OSError, json.JSONDecodeError):
                meta = {}
        meta["user_id"] = paths.USER_ID
        meta["room_name"] = room_name
        with open(paths.ACCOUNT_META_PATH, "w", encoding="utf-8") as f:
            json.dump(meta, f, ensure_ascii=False)
    except OSError:
        pass

# 계정의 인덱싱 완료 여부 확인
def _account_indexed(paths) -> bool:
    from util.graphrag import _is_index_ready
    return _is_index_ready(paths)

# 폴더 안 최신 수정 시각 찾기
def _dir_max_mtime(path: str) -> float:
    if not os.path.isdir(path):
        return 0.0
    latest = 0.0
    try:
        for root, _dirs, files in os.walk(path):
            for fname in files:
                try:
                    mtime = os.path.getmtime(os.path.join(root, fname))
                    if mtime > latest:
                        latest = mtime
                except OSError:
                    continue
    except OSError:
        pass
    return latest

# 계정의 최근 인덱싱 시각
def _account_indexed_at(paths) -> float:
    return _dir_max_mtime(paths.GRAPHRAG_ROOT)

# 계정 목록을 최근 인덱싱순 반환
def list_accounts(base_dir: str, domain: str = "messenger") -> list[dict]:
    user_data_dir = os.path.join(base_dir, "user_data", domain)
    accounts = []

    if os.path.isdir(user_data_dir):
        for dir_name in sorted(os.listdir(user_data_dir)):
            dir_path = os.path.join(user_data_dir, dir_name)
            if not os.path.isdir(dir_path):
                continue

            meta_path = os.path.join(dir_path, ACCOUNT_META_FILENAME)
            user_id = None
            room_name = None
            if os.path.exists(meta_path):
                try:
                    with open(meta_path, "r", encoding="utf-8") as f:
                        meta = json.load(f)
                        user_id = (meta.get("user_id") or "").strip()
                        room_name = (meta.get("room_name") or "").strip() or None
                except (OSError, json.JSONDecodeError):
                    user_id = None

            if not user_id:
                user_id = dir_name.replace("_at_", "@", 1).replace("_", ".")

            paths = UserPaths(base_dir, user_id, domain)
            accounts.append({
                "user_id": user_id,
                "indexed": _account_indexed(paths),
                "indexed_at": _account_indexed_at(paths),
                "room_name": room_name,
            })

    accounts.sort(key=lambda a: a["indexed_at"], reverse=True)

    return accounts

# 인덱싱된 계정 ID 목록
def list_indexed_user_ids(base_dir: str, domain: str = "messenger") -> list[str]:
    return [a["user_id"] for a in list_accounts(base_dir, domain) if a["indexed"]]

# 공용 설정과 프롬프트를 계정 폴더에 복사
def user_graphrag_init(paths):
    domain = paths.DOMAIN

    # parquet 폴더 생성
    os.makedirs(paths.GRAPHRAG_ROOT, exist_ok=True)

    # 공용 템플릿 확인
    if not os.path.exists(GRAPHRAG_SETTINGS_DIR(domain)):
        raise FileNotFoundError(
            f"[ERROR] {domain} 공용 settings.yaml 없음: {GRAPHRAG_SETTINGS_DIR(domain)}"
        )
    if not os.path.exists(GRAPHRAG_PROMPTS_DIR(domain)):
        raise FileNotFoundError(
            f"[ERROR] {domain} 공용 prompts 폴더 없음: {GRAPHRAG_PROMPTS_DIR(domain)}"
        )

    # 최신 설정 파일 덮어쓰기
    shutil.copy2(GRAPHRAG_SETTINGS_DIR(domain), paths.USER_GRAPH_SETTINGS_PATH)
    print(f"[INIT] settings.yaml 복사/덮어쓰기 완료 → {paths.USER_GRAPH_SETTINGS_PATH}")

    # 최신 프롬프트 덮어쓰기
    shutil.copytree(
        GRAPHRAG_PROMPTS_DIR(domain),
        paths.USER_GRAPH_PROMPTS_PATH,
        dirs_exist_ok=True
    )
