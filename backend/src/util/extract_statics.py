# LLM 키워드 추출과 문장 검사 기능을 담은 파일이다.
# This file provides LLM keyword extraction and sentence checks.

import os
import re
import json
import time
import threading
import traceback
from datetime import datetime
from dotenv import load_dotenv
from openai import OpenAI
# 작업 상태 관리
from util.jobs.job_store import *

# 환경변수 로드
load_dotenv("src/parquet/.env")

client = OpenAI(
    api_key=os.getenv("LLM_API_KEY"),
)

# 타이머 시작
def start_timer():
    return {
        "started_at": datetime.now(),
        "start_perf": time.perf_counter()
    }

# 타이머 종료와 경과 시간 계산
def end_timer(timer):
    ended_at = datetime.now().replace(microsecond=0)
    elapsed_sec = time.perf_counter() - timer["start_perf"]

    return {
        "started_at": timer["started_at"],
        "ended_at": ended_at,
        "elapsed_sec": round(elapsed_sec, 2)
    }

# 초를 시:분:초 형식으로 변환
def format_elapsed_time(seconds: float) -> str:
    hours = int(seconds // 3600)
    minutes = int((seconds % 3600) // 60)
    secs = seconds % 60  # 소수 포함

    return f"{hours:02d}:{minutes:02d}:{secs:05.2f}"



# LLM으로 핵심 키워드 추출
def extract_keywords_with_llm(body: str) -> list[str]:
    body = body.strip()
    if not body:
        return []

    body = body[:2000]

    prompt = f"""
다음 메일 본문에서 핵심 키워드를 최대 3개만 추출하세요.

조건:
- 한국어 명사 위주
- 중복 금지
- 너무 일반적인 단어(예: 내용, 경우, 사람) 제외
- JSON 배열로만 출력
- 내용에서 핵심적인 단어만
- 예시: ["보안", "계정", "액세스"]

메일 본문:
{body}
"""

    try:
        response = client.chat.completions.create(
            model=os.getenv("SUB_TASK_CHAT_MODEL"),
            messages=[
                {"role": "system", "content": "당신은 텍스트에서 핵심 키워드를 추출하는 AI입니다."},
                {"role": "user", "content": prompt}
            ]
        )

        result_text = response.choices[0].message.content.strip()

        if result_text.startswith("```"):
            result_text = re.sub(r"^```(?:json)?\s*", "", result_text)
            result_text = re.sub(r"\s*```$", "", result_text)

        keywords = json.loads(result_text)

        if not isinstance(keywords, list):
            print("[LLM DEBUG] list가 아님")
            return []

        cleaned = []
        for kw in keywords:
            if isinstance(kw, str):
                kw = kw.strip()
                if kw and kw not in cleaned:
                    cleaned.append(kw)

        return cleaned[:5]

    except Exception as e:
        print(f"[LLM ERROR] 키워드 추출 실패: {e}")
        return []





# 영어와 한자 혼용 검사용 패턴
# 영어는 도메인과 이름 형태만 허용
_DOMAIN_RE = re.compile(r'[a-zA-Z0-9-]+(?:\.[a-zA-Z0-9-]+)*\.(?:com|net|org|co\.kr|kr|io|ai)', re.IGNORECASE)
_LATIN_WORD_RE = re.compile(r'[A-Za-z][A-Za-z0-9]*')
_HAN_CHAR_RE = re.compile(r'[\u4e00-\u9fff\u3400-\u4dbf\uf900-\ufaff]')
# 존댓말 끝맺음 패턴
_POLITE_ENDING_RE = re.compile(r'니다\.?\s*$')


# 허용하지 않는 외국어가 있으면 사유 반환
def _has_disallowed_foreign_text(text: str):
    if not text:
        return None
    text_wo_domains = _DOMAIN_RE.sub('', text)
    for word in _LATIN_WORD_RE.findall(text_wo_domains):
        if any(ch.isupper() for ch in word) or any(ch.isdigit() for ch in word):
            continue
        return f"허용되지 않는 영어 단어 포함: {word!r}"
    if _HAN_CHAR_RE.search(text):
        return "한자(중국어 문자) 포함"
    return None


# 깨끗한 한국어 존댓말 문장인지 확인
def _is_clean_korean_polite_sentence(text: str) -> bool:
    if not text:
        return False
    if _has_disallowed_foreign_text(text) is not None:
        return False
    if not _POLITE_ENDING_RE.search(text):
        return False
    return True


# 여러 작업을 병렬 실행, 오류 발생 시 전달
def _run_and_join(jobs):
    errors = []
    # 작업 실행과 오류 수집
    def _wrap(fn, args):
        try:
            fn(*args)
        except Exception as e:
            errors.append(e)
    threads = [threading.Thread(target=_wrap, args=(fn, args)) for fn, args in jobs]
    for t in threads: t.start()
    for t in threads: t.join()
    if errors:
        raise errors[0]
