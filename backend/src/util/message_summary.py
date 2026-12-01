# 대화의 월별, 연별 요약을 만드는 파일이다.
# This file generates monthly and yearly conversation summaries.

import os
import json
import datetime
import openai
from concurrent.futures import ThreadPoolExecutor, as_completed
from dotenv import load_dotenv
from util.message_statics import _parse_message_blocks_from_parquet
from util.database.chatroom_db_writer import save_message_summarize_to_db

load_dotenv("src/parquet/.env")


# 모델 입력 길이 초과 방지
_MAX_SUMMARY_INPUT_CHARS = 24000


# LLM으로 기간 요약과 참여자 추출
def _summarize_with_llm(text, period_label, contacts):
    if len(text) > _MAX_SUMMARY_INPUT_CHARS:
        print(f"[message_summary] 입력이 너무 길어서 잘라냄 ({period_label}): {len(text)}자 → {_MAX_SUMMARY_INPUT_CHARS}자")
        text = text[:_MAX_SUMMARY_INPUT_CHARS]

    client = openai.OpenAI(
        api_key=os.environ.get("LLM_API_KEY"),
    )
    last_error = None
    for attempt in range(1, 4):
        try:
            response = client.chat.completions.create(
                model=os.getenv("SUB_TASK_CHAT_MODEL"),
                response_format={"type": "json_object"},
                messages=[
                    {
                        "role": "system",
                        "content": (
                            "주어진 채팅 대화 목록을 분석하여 아래 JSON 형식으로만 응답하세요.\n"
                            "{\n"
                            '  "summary": "해당 기간의 주요 대화 내용을 3~5문장으로 한국어 요약( ~입니다. 어미로 통일)",\n'
                            '  "contacts": ["요약 내용과 관련된 대화 참여자 이름 목록"]\n'
                            "}\n"
                            "contacts는 아래 제공된 참여자 목록 중에서만 골라주세요."
                        )
                    },
                    {
                        "role": "user",
                        "content": f"[{period_label}] 참여자 목록: {contacts}\n\n대화 목록:\n\n{text}"
                    }
                ],
                max_completion_tokens=1000 
            )
            result = json.loads(response.choices[0].message.content)
            return {
                "summary":  result.get("summary", ""),
                "contacts": result.get("contacts", []),
            }
        except Exception as e:
            last_error = e
            print(f"[message_summary] LLM 오류 ({period_label}, {attempt}/3번째 시도): {e}")

    print(f"[message_summary] {period_label} 요약 {attempt}번 모두 실패, 빈 값으로 대체: {last_error}")
    return {"summary": "", "contacts": []}


# 월별, 연별 요약 생성과 저장
def generate_message_summaries(paths):
    blocks = _parse_message_blocks_from_parquet(paths)
    if not blocks:
        print("[message_summary] 요약할 대화 블록 없음")
        return

    entries = []
    for block in blocks:
        if not block["block_date"]:
            continue
        try:
            date = datetime.datetime.strptime(block["block_date"], "%Y-%m-%d")
        except Exception:
            continue

        lines = []
        contacts = set()
        for msg in block["messages"]:
            if msg["is_system"] or not msg["sender"]:
                continue
            lines.append(f"{msg['time']} {msg['sender']}: {msg['text']}")
            contacts.add(msg["sender"])

        if not lines:
            continue

        entries.append({
            "date": date,
            "year": date.strftime("%Y"),
            "month": date.strftime("%Y-%m"),
            "text": "\n".join(lines)[:1500],
            "contacts": contacts,
        })

    if not entries:
        print("[message_summary] 요약할 대화 없음")
        return

    entries.sort(key=lambda x: x["date"])

    monthly_groups = {}
    yearly_groups = {}
    for e in entries:
        monthly_groups.setdefault(e["month"], []).append(e)
        yearly_groups.setdefault(e["year"], []).append(e)

    # 날짜별 대화를 하나로 합침
    def _build_text(group):
        return "\n\n".join(f"날짜: {e['date'].strftime('%Y-%m-%d')}\n{e['text']}" for e in group)

    # 참여자 이름 수집
    def _collect_contacts(group):
        names = set()
        for e in group:
            names |= e["contacts"]
        return sorted(names)

    # 기간 하나 요약
    def _summarize_group(kind, period, group):
        print(f"[message_summary] {kind} 요약 중: {period} ({len(group)}개 블록)")
        return kind, period, _summarize_with_llm(_build_text(group), period, _collect_contacts(group))

    # 연도 요약에 필요해 월별 요약 먼저 생성
    monthly_summaries = {}
    with ThreadPoolExecutor(max_workers=min(len(monthly_groups), 15)) as executor:
        futures = [executor.submit(_summarize_group, "monthly", month, group) for month, group in monthly_groups.items()]
        for future in as_completed(futures):
            _, period, summary = future.result()
            monthly_summaries[period] = summary

    # 월별 요약을 모아 연도 입력 생성
    def _build_yearly_text(year):
        months_in_year = sorted(m for m in monthly_summaries if m.startswith(f"{year}-"))
        parts = [
            f"{m}: {monthly_summaries[m].get('summary')}"
            for m in months_in_year
            if monthly_summaries[m].get("summary")
        ]
        return "\n".join(parts)

    # 연도 참여자 수집
    def _collect_yearly_contacts(year):
        names = set()
        for m, summary in monthly_summaries.items():
            if m.startswith(f"{year}-"):
                names |= set(summary.get("contacts") or [])
        # 월별 참여자가 없으면 원본에서 수집
        return sorted(names) if names else _collect_contacts(yearly_groups.get(year, []))

    # 월별 요약 기반 연도 요약
    def _summarize_year(year):
        text = _build_yearly_text(year)
        if not text:
            # 월별 요약이 없으면 원본 대화 사용
            text = _build_text(yearly_groups[year])
        print(f"[message_summary] yearly 요약 중: {year} (월별 요약 {len(text.splitlines())}개월 기반)")
        return year, _summarize_with_llm(text, year, _collect_yearly_contacts(year))

    # 월별 완료 후 연도별 요약 생성
    yearly_summaries = {}
    with ThreadPoolExecutor(max_workers=min(len(yearly_groups), 15)) as executor:
        futures = [executor.submit(_summarize_year, year) for year in yearly_groups]
        for future in as_completed(futures):
            year, summary = future.result()
            yearly_summaries[year] = summary

    result = {
        "generated_at": datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
        "yearly":  yearly_summaries,
        "monthly": monthly_summaries,
    }

    os.makedirs(paths.MAIL_STATICS_PATH, exist_ok=True)
    with open(paths.MESSAGE_SUMMARIES_PATH, "w", encoding="utf-8") as f:
        json.dump(result, f, ensure_ascii=False, indent=2)

    print(f"[message_summary] 저장 완료: {paths.MESSAGE_SUMMARIES_PATH}")

    save_message_summarize_to_db(paths)
