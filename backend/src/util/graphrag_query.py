# 단일 계정과 여러 계정의 질의에 답하고 근거를 정리하는 파일이다.
# This file answers single and multi account queries and collects the evidence.

import os
import re
import json
import asyncio
import traceback
import threading
import time
import openai
from dotenv import load_dotenv

from util.graphrag_engine import get_engines, get_and_reset_usage
from util.database.db_writer import save_query_to_db
from config.settings import MAIL_BLOCK_SEP

load_dotenv("src/parquet/.env")

# 연합 검색 기록을 한 건으로 저장
def _save_federated_query(accounts_paths: list, primary_user_id: str, original_message: str,
                           elapsed: float, method: str, answer: str, refer_accounts: list = None):
    total_input = 0
    total_output = 0
    model_name = None
    for paths in accounts_paths:
        usage = get_and_reset_usage(paths.USER_ID, method)
        total_input += usage["input_tokens"]
        total_output += usage["output_tokens"]
        if not model_name and usage["model_name"]:
            model_name = usage["model_name"]

    # 근거 계정이 불확실하면 비워둠
    refer_kg = json.dumps(refer_accounts) if refer_accounts else None

    try:
        save_query_to_db(
            primary_user_id, original_message, elapsed, method,
            model_name=model_name,
            input_tokens=total_input,
            output_tokens=total_output,
            answer=answer,
            refer_kg=refer_kg,
        )
    except Exception as e:
        print(f"[WARN] 연합 검색 query DB 저장 실패 (무시): {e}")

# 메일 ID별 발신인 목록 읽기
def _load_account_sender_map(paths) -> dict:
    try:
        with open(paths.MAIL_LATEST_PATH, "r", encoding="utf-8") as f:
            text = f.read()
    except OSError:
        return {}
    sender_map = {}
    for block in text.split(MAIL_BLOCK_SEP):
        id_m = re.search(r'^\[ID\]\s*(.+?)\s*$', block, re.MULTILINE)
        sender_m = re.search(r'^\[발신인\]\s*(.+?)\s*$', block, re.MULTILINE)
        if id_m and sender_m:
            sender_map[id_m.group(1).strip().lower()] = sender_m.group(1).strip()
    return sender_map

# ID 끝의 문장부호 제거
def _strip_id_punct(mail_id: str) -> str:
    return mail_id.strip(']),.;:》」』')

# ID 뒤에 붙은 한글 조사까지 제외
_ID_TOKEN_RE = r'ID:\s*([A-Za-z0-9@._-]+)'

# 순번처럼 짧은 숫자는 ID에서 제외
def _is_plausible_mail_id(mail_id: str) -> bool:
    return not (mail_id.isdigit() and len(mail_id) <= 6)

# 목표 답변 형식의 항목 패턴
# 라벨 이름 대신 위치로 구분
_STRUCTURED_ITEM_RE = re.compile(
    r'^\d+\.\s*[^\n:]+:.*?\n'
    r'[ \t]*날짜:.*?\n'
    r'[ \t]*[^\n:]+:.*?\n'
    r'[ \t]*내용:.*?\n'
    r'(?P<idline>[ \t]*ID:\s*(?P<id>[A-Za-z0-9@._-]+)[ \t]*\n?)',
    re.MULTILINE,
)

# 형식에 맞는 답변에서 ID 줄을 지우고 근거 목록 반환
# 형식이 다르면 None
def _format_structured_answer(answer: str, account_resolver) -> tuple:
    matches = list(_STRUCTURED_ITEM_RE.finditer(answer))
    if not matches:
        return None, []

    source_ids = []
    out = answer
    # 위치가 밀리지 않도록 뒤에서부터 제거
    for m in reversed(matches):
        block_id = _strip_id_punct(m.group('id'))
        account = account_resolver(block_id)
        source_ids.append({"id": block_id, "account": account})
        start, end = m.span('idline')
        out = out[:start] + out[end:]
    source_ids.reverse()  # 답변 순서로 복원

    out = re.sub(r'\*+|#+', '', out).strip()
    return out, source_ids

# 가장 긴 공통 문자열 길이 계산
def _longest_common_substring_len(a: str, b: str) -> int:
    if not a or not b:
        return 0
    prev = [0] * (len(b) + 1)
    best = 0
    for i in range(1, len(a) + 1):
        curr = [0] * (len(b) + 1)
        for j in range(1, len(b) + 1):
            if a[i - 1] == b[j - 1]:
                curr[j] = prev[j - 1] + 1
                if curr[j] > best:
                    best = curr[j]
        prev = curr
    return best

# 제목의 회신, 전달 표시 제거
def _strip_reply_forward_prefix(subject: str) -> str:
    s = subject.strip()
    while True:
        stripped = re.sub(r'^\s*(fw|fwd|re|회신|전달)\s*[:：]\s*', '', s, flags=re.IGNORECASE)
        if stripped == s:
            return s
        s = stripped

# 답변 앞에 반복된 질문 제거
def _strip_echoed_question(answer: str) -> str:
    return re.sub(r'^>.*\n+', '', answer)

# 다로 끝나는 문장을 존댓말로 변환
_DA_ENDING_RE = re.compile(r'([\uac00-\ud7a3])다\.')

# 존댓말 어미 선택
def _convert_da_ending_to_polite(match: "re.Match") -> str:
    prev = match.group(1)
    if prev == '니':  # 이미 존댓말
        return match.group(0)
    code = ord(prev) - 0xAC00
    final = code % 28
    medial = (code // 28) % 21
    initial = code // (28 * 21)
    if final in (0, 4):
        new_char = chr(0xAC00 + (initial * 21 + medial) * 28 + 17)
        return f"{new_char}니다."
    return f"{prev}습니다."

# 전체 답변 존댓말 변환, 인용문 제외
def _apply_polite_form(text: str) -> str:
    quotes = []

    # 인용문을 보관해 변환에서 제외
    def _stash_quote(m):
        quotes.append(m.group(0))
        return f"\x00{len(quotes) - 1}\x00"

    stashed = re.sub(r'[“"]([^”"]*)[”"]', _stash_quote, text)
    converted = _DA_ENDING_RE.sub(_convert_da_ending_to_polite, stashed)
    return re.sub(r'\x00(\d+)\x00', lambda m: quotes[int(m.group(1))], converted)

# 소제목 줄 강조
def _wrap_heading_lines(text: str) -> str:
    lines = text.split('\n')
    result = []
    for i, line in enumerate(lines):
        stripped = line.strip()
        prev_blank = i == 0 or not lines[i - 1].strip()
        next_blank = i == len(lines) - 1 or not lines[i + 1].strip()
        has_following_content = any(l.strip() for l in lines[i + 1:])
        is_heading = (
            stripped
            and len(stripped) <= 20
            and not re.search(r'[.?!]$', stripped)
            and not re.match(r'^[-*]\s', stripped)
            and not re.match(r'^\d{4}-\d{2}-\d{2}', stripped)
            and prev_blank and next_blank and has_following_content
        )
        result.append(f"<{stripped}>" if is_heading else line)
    return '\n'.join(result)

# 화면 표시용 답변 정리
def strip_ids_for_display(text: str) -> str:
    # 한 줄에 이어진 필드 줄바꿈
    text = re.sub(r'(?<=\S)[ \t]*[—–][ \t]*(?=제목\s*:)', '\n- ', text)
    text = re.sub(r'(?<=\S)[ \t]*[—–][ \t]*(?=(날짜|내용)\s*:)', '\n', text)
    # 줄 앞 대시를 하이픈으로 통일
    text = re.sub(r'^[—–][ \t]*', '- ', text, flags=re.MULTILINE)
    text = re.sub(r'(?<!\n) - (?=\S)', '\n- ', text)
    # 날짜 뒤에 공백이 있을 때만 줄바꿈
    text = re.sub(r'(날짜:\s*\d{4}-\d{2}-\d{2})[ \t]+(?=\S)', r'\1\n', text)
    # ID, 계정, 채팅방 줄 제거
    text = re.sub(r'^[ \t]*\[?[ \t]*[-*]?[ \t]*(ID|계정|채팅방):\s*[^\s\]]+\]?[ \t]*\n?', '', text, flags=re.MULTILINE)
    text = re.sub(r'\[?(ID|계정|채팅방):\s*[^\s\]]+\]?', '', text)
    # 근거 안내 문구 제거
    text = re.sub(r'^[ \t]*[-*]?[ \t]*해당[^\n]*(블록|정보)[^\n]*같습니다\.?[ \t]*\n?', '', text, flags=re.MULTILINE)
    text = re.sub(r'^[ \t]*(?:\d+[.)]|[-*])[ \t]*$', '', text, flags=re.MULTILINE)
    # 짝 없는 대괄호 제거
    text = re.sub(r'[\[\]]', '', text)
    text = re.sub(r'[ \t]+\n', '\n', text)
    text = re.sub(r'\n{3,}', '\n\n', text).strip()
    text = _apply_polite_form(text)
    text = _wrap_heading_lines(text)
    return text

# 단일 계정 검색 후 답변과 근거 반환
def run_graphrag_query(message: str, original_message: str, paths, method: str = "local") -> tuple[str, list]:
    start_time = time.time()
    result_container = {"result": None, "error": None}  # 스레드 간 결과 공유

    # 별도 스레드에서 비동기 검색 실행
    def _run():
        loop = asyncio.new_event_loop()
        asyncio.set_event_loop(loop)
        try:
            # 검색, 답변 정리, 근거 추출
            async def _search():
                output_dir = os.path.join(paths.GRAPHRAG_ROOT, "output")
                local_engine, global_engine = get_engines(paths.USER_ID, output_dir, paths.GRAPHRAG_ROOT)
                engine = local_engine if method == "local" else global_engine
                result = await engine.search(message)
                answer = result.response
                answer = _strip_echoed_question(answer)
                answer = re.sub(r'\[Data:.*?\]|\[데이터:.*?\]', '', answer)  # 출처 태그 제거
                answer = re.sub(r'\*+|#+', '', answer)  # 마크다운 기호 제거
                answer = answer.strip()

                # 목표 형식이면 그대로 사용
                display_answer, source_ids = _format_structured_answer(answer, lambda _bid: paths.USER_ID)
                if display_answer is not None:
                    return display_answer, source_ids

                # 1차 답변에 적힌 ID 사용
                found = [_strip_id_punct(m) for m in re.findall(_ID_TOKEN_RE, answer)]
                found = [m for m in found if _is_plausible_mail_id(m)]

                # 2차 답변과 제목이 겹치는 항목만 사용
                ctx = result.context_text
                if isinstance(ctx, list):
                    ctx = '\n'.join(ctx)
                ctx_blocks = re.split(r'\n(?=\[ID\])', ctx) if isinstance(ctx, str) else []

                if not found:
                    for block in ctx_blocks:
                        id_m = re.search(r'^\[ID\]\s*(.+?)\s*$', block, re.MULTILINE)
                        subj_m = re.search(r'^\[제목\]\s*(.+?)\s*$', block, re.MULTILINE)
                        if not id_m or not subj_m:
                            continue
                        mail_id = _strip_id_punct(id_m.group(1))
                        if not _is_plausible_mail_id(mail_id) or mail_id in found:
                            continue
                        subject = _strip_reply_forward_prefix(subj_m.group(1))
                        if len(subject) < 2:
                            continue
                        overlap = _longest_common_substring_len(subject, answer)
                        if overlap >= max(4, len(subject) * 0.4):
                            found.append(mail_id)

                # 3차 답변과 본문 대조
                # 우연한 일치를 막기 위해 20자 기준
                if not found:
                    for block in ctx_blocks:
                        id_m = re.search(r'^\[ID\]\s*(.+?)\s*$', block, re.MULTILINE)
                        body_m = re.search(r'\[메일 본문\]\n(.*)', block, re.DOTALL)
                        if not id_m or not body_m:
                            continue
                        mail_id = _strip_id_punct(id_m.group(1))
                        if not _is_plausible_mail_id(mail_id) or mail_id in found:
                            continue
                        body = body_m.group(1).strip()
                        if len(body) < 10:
                            continue
                        overlap = _longest_common_substring_len(body, answer)
                        if overlap >= 20:
                            found.append(mail_id)

                # 4차 부정 답변이 아니면 가장 관련 높은 1건 사용
                if not found and ctx_blocks:
                    negative_patterns = [
                        '찾을 수 없', '찾지 못', '없습니다', '없어요', '없네요',
                        '확인되지 않', '관련된 메일이 없', '해당하는 메일이 없', '알 수 없',
                    ]
                    if not any(p in answer for p in negative_patterns):
                        for block in ctx_blocks:
                            id_m = re.search(r'^\[ID\]\s*(.+?)\s*$', block, re.MULTILINE)
                            if not id_m:
                                continue
                            mail_id = _strip_id_punct(id_m.group(1))
                            if _is_plausible_mail_id(mail_id):
                                found.append(mail_id)
                            break

                # 순서를 유지하며 중복 제거
                seen = set()
                source_ids = []
                for id in found:
                    if id not in seen:
                        seen.add(id)
                        source_ids.append({"id": id, "account": paths.USER_ID})

                display_answer = strip_ids_for_display(answer)

                return display_answer, source_ids

            result_container["result"] = loop.run_until_complete(_search())

        except Exception as e:
            traceback.print_exc()
            result_container["error"] = e
        finally:
            loop.close()

    t = threading.Thread(target=_run, daemon=True)
    t.start()
    t.join(timeout=120)  # 120초 초과 시 CLI 방식으로 전환

    if t.is_alive():
        raise RuntimeError("graphrag 검색 타임아웃 (120초)")

    if result_container["error"]:
        raise result_container["error"]

    elapsed = time.time() - start_time
    print(f"[ENGINE] 검색 완료: {elapsed:.2f}초")
    answer, source_ids = result_container["result"]
    print(f"[ENGINE] 답변: {answer}")
    print(f"[ENGINE] source_ids: {source_ids}")
    try:
        usage = get_and_reset_usage(paths.USER_ID, method)
        save_query_to_db(
            paths.USER_ID, original_message, elapsed, method,
            model_name=usage["model_name"],
            input_tokens=usage["input_tokens"],
            output_tokens=usage["output_tokens"],
            answer=answer,
        )
    except Exception as e:
        print(f"[WARN] query DB 저장 실패 (무시): {e}")
    return answer, source_ids

# 여러 계정의 문맥을 합쳐 답변 한 번 생성
def run_federated_local_search(message: str, original_message: str, accounts_paths: list,
                                primary_user_id: str = None, per_account_max_tokens: int = 3000) -> tuple[str, list]:
    start_time = time.time()
    result_container = {"result": None, "error": None}

    # 별도 스레드에서 연합 로컬 검색
    def _run():
        loop = asyncio.new_event_loop()
        asyncio.set_event_loop(loop)
        try:
            # 계정별 문맥 수집 후 답변과 근거 생성
            async def _search():
                # 계정별 엔진 동시 로드
                async def _load_engine(paths):
                    try:
                        output_dir = os.path.join(paths.GRAPHRAG_ROOT, "output")
                        local_engine, _ = await asyncio.to_thread(
                            get_engines, paths.USER_ID, output_dir, paths.GRAPHRAG_ROOT
                        )
                        return paths, local_engine
                    except Exception as e:
                        print(f"[FEDERATED] {paths.USER_ID} 엔진 로드 실패, 스킵: {e}")
                        return None

                loaded = await asyncio.gather(*[_load_engine(paths) for paths in accounts_paths])
                engines = [item for item in loaded if item is not None]

                if not engines:
                    return "인덱싱된 계정이 없습니다.", []

                # 문맥 조립도 계정별 동시 실행
                async def _build_account_chunk(paths, engine):
                    context_result = await asyncio.to_thread(
                        engine.context_builder.build_context,
                        query=message,
                        **engine.context_builder_params,
                    )
                    chunk_text = context_result.context_chunks
                    if isinstance(chunk_text, list):
                        chunk_text = "\n".join(chunk_text)

                    # 한 계정이 토큰을 독점하지 않도록 상한 설정
                    tokens = engine.tokenizer.encode(chunk_text)
                    if len(tokens) > per_account_max_tokens:
                        chunk_text = engine.tokenizer.decode(tokens[:per_account_max_tokens])

                    # 메신저는 발신인 파일 형식이 달라 ID 목록을 직접 사용
                    if paths.DOMAIN == "messenger":
                        found_ids = re.findall(r'^ID:\s*([A-Za-z0-9@._-]+)', chunk_text, re.MULTILINE)
                        sender_map = {i.lower(): i for i in found_ids}
                    else:
                        sender_map = _load_account_sender_map(paths)
                    used_tokens = min(len(tokens), per_account_max_tokens)
                    print(f"[FEDERATED] {paths.USER_ID}: 컨텍스트 {used_tokens}토큰, 보유 항목 {len(sender_map)}건")

                    return paths.USER_ID, sender_map, f"[계정: {paths.USER_ID}]\n{chunk_text}"

                built = await asyncio.gather(*[
                    _build_account_chunk(paths, engine) for paths, engine in engines
                ])

                combined_chunks = []
                account_sender_maps = {}
                for user_id, sender_map, chunk in built:
                    account_sender_maps[user_id] = sender_map
                    combined_chunks.append(chunk)

                merged_context = "\n\n".join(combined_chunks)

                # 답변의 ID로 원본 ID와 계정 찾기
                def _find_real_id(mail_id: str):
                    key = mail_id.lower()

                    for user_id, smap in account_sender_maps.items():
                        if key in smap:
                            return key, user_id

                    key_local = key.split('@')[0]
                    for user_id, smap in account_sender_maps.items():
                        for real_id in smap:
                            if real_id.split('@')[0] == key_local:
                                return real_id, user_id

                    if len(key) >= 8:
                        for user_id, smap in account_sender_maps.items():
                            for real_id in smap:
                                if real_id.startswith(key) or key.startswith(real_id):
                                    return real_id, user_id

                    # 메신저 ID는 날짜만으로 재시도
                    m = re.match(r'^(\d{4}-\d{2}-\d{2})_', key)
                    if m:
                        date = m.group(1)
                        for user_id, smap in account_sender_maps.items():
                            for real_id in smap:
                                if real_id.startswith(date):
                                    return real_id, user_id

                    return None, None

                # ID가 속한 계정 찾기
                def _resolve_account(mail_id: str):
                    _, user_id = _find_real_id(mail_id)
                    if not user_id:
                        print(f"[FEDERATED] 계정 매칭 실패, 원본 ID: {mail_id!r}")
                    return user_id

                # 답변 설정은 계정이 같아 첫 번째 엔진 사용
                _, first_engine = engines[0]
                search_prompt = first_engine.system_prompt.format(
                    context_data=merged_context,
                    response_type=first_engine.response_type,
                )

                # 도메인별 원본 항목 구성 분기
                domain = engines[0][0].DOMAIN
                if domain == "messenger":
                    search_prompt += (
                        "\n\n추가 지시사항: 위 데이터는 서로 다른 여러 카카오톡 채팅방에서 수집되었으며, "
                        "각 데이터 블록 앞에 [계정: 채팅방이름] 형태로 출처 채팅방이 표시되어 있다. "
                        "질문과 관련된 내용이 여러 채팅방에 걸쳐 있다면 한쪽 채팅방에 치우치지 말고 "
                        "관련 있는 채팅방을 빠짐없이 골고루 다루되, 특정 채팅방에 관련 내용이 없으면 "
                        "그 채팅방은 억지로 언급하지 말고 실제로 관련 있는 내용만으로 답하라. "
                        "원본 데이터의 각 대화 블록은 'ID:'(날짜 기준 블록 식별자), '채팅방:', '참여자:' 필드를 "
                        "갖고 있고, 실제 발화 내용은 '[대화 내용]' 아래 'HH:MM 이름: 메시지' 형태로 적혀있다. "
                        "발화자를 언급할 때는 그 줄의 이름을 그대로 쓰고, 'ID:' 필드의 값을 발화자 이름 "
                        "자리에 쓰지 마라. "
                        "답변은 위에서 지시한 STRUCTURED ANSWER FORMAT(번호 매김 + 메시지/날짜/채팅방/내용/ID "
                        "5개 필드)을 그대로 따른다 — 이 규칙은 그 형식 위에 추가로 적용되는 것이다. "
                        "각 항목의 '채팅방:' 필드에는 그 항목이 실제로 나온 [계정: 채팅방이름] 블록에 표시된 "
                        "채팅방 이름을 정확히 그대로 적어라 — 다른 채팅방 이름을 섞어 쓰지 마라. "
                        "'ID:' 필드에는 그 대화가 속한 블록의 'ID:' 필드 값만 정확히 그대로 옮겨 적어라 — "
                        "계정이나 채팅방 이름을 ID 앞에 덧붙이지 말고, 대화를 1번·2번처럼 나열하는 항목 "
                        "번호를 'ID: 1'처럼 ID로 쓰지도 마라(둘 다 데이터에 없는 값을 지어내는 것이다)."
                    )
                else:
                    search_prompt += (
                        "\n\n추가 지시사항: 위 데이터는 서로 다른 여러 이메일 계정에서 수집되었으며, "
                        "각 데이터 블록 앞에 [계정: 이메일주소] 형태로 출처 계정이 표시되어 있다. "
                        "질문과 관련된 내용이 여러 계정에 걸쳐 있다면 한쪽 계정에 치우치지 말고 "
                        "관련 있는 계정을 빠짐없이 골고루 다루되, 특정 계정에 관련 내용이 없으면 "
                        "그 계정은 억지로 언급하지 말고 실제로 관련 있는 내용만으로 답하라. "
                        "원본 데이터에는 메일마다 '[ID]'와 '[발신인]'이 서로 다른 별개 필드로 있으니 "
                        "절대 혼동하지 말 것 — 발신자를 쓸 때는 반드시 '[발신인]' 필드의 이메일 주소를 쓰고, "
                        "'[ID]' 필드의 값을 발신자 자리에 쓰지 마라. "
                        "답변은 위에서 지시한 STRUCTURED ANSWER FORMAT(번호 매김 + 메시지/날짜/발신인/내용/ID "
                        "5개 필드)을 그대로 따른다 — 이 규칙은 그 형식 위에 추가로 적용되는 것이다. "
                        "'ID:' 필드에는 그 메일의 'ID:' 필드 값만 정확히 그대로 옮겨 적어라 — 계정 이메일 "
                        "주소를 ID 앞에 덧붙이지 말고, 메일을 1번·2번처럼 나열하는 항목 번호를 'ID: 1'처럼 "
                        "ID로 쓰지도 마라(둘 다 데이터에 없는 값을 지어내는 것이다)."
                    )


                messages = [
                    {"role": "system", "content": search_prompt},
                    {"role": "user", "content": message},
                ]

                # 설정의 모델 옵션 전달, 누락 시 답변 반복 발생
                full_response = ""
                response = await first_engine.model.completion_async(
                    messages=messages,
                    stream=True,
                    **first_engine.model_params,
                )
                async for chunk in response:
                    full_response += chunk.choices[0].delta.content or ""

                full_response = _strip_echoed_question(full_response)
                answer = re.sub(r'\[Data:.*?\]|\[데이터:.*?\]', '', full_response)
                answer = re.sub(r'\*+|#+', '', answer)
                answer = answer.strip()

                # 발신인 줄을 실제 값으로 교정
                def _fix_paragraph_sender(p):
                    id_m = re.search(_ID_TOKEN_RE, p)
                    if not id_m:
                        return p
                    real_id, user_id = _find_real_id(_strip_id_punct(id_m.group(1)))
                    if not real_id:
                        return p
                    real_sender = account_sender_maps[user_id].get(real_id)
                    if not real_sender or not re.search(r'발신인:', p):
                        return p
                    return re.sub(r'(발신인:\s*)(.*)$', lambda m: m.group(1) + real_sender, p, count=1, flags=re.MULTILINE)

                answer = '\n\n'.join(_fix_paragraph_sender(p) for p in answer.split('\n\n'))

                # 목표 형식이면 ID로 계정 확인
                display_answer, source_ids = _format_structured_answer(answer, _resolve_account)
                if display_answer is not None:
                    return display_answer, source_ids

                # 형식이 다르면 기존 방식으로 근거 추출
                found = [_strip_id_punct(m) for m in re.findall(_ID_TOKEN_RE, answer)]
                found = [m for m in found if _is_plausible_mail_id(m)]
                seen = set()
                source_ids = []
                for id in found:
                    if id not in seen:
                        seen.add(id)
                        source_ids.append({"id": id, "account": _resolve_account(id)})

                if not source_ids:
                    # ID가 없으면 계정 이름으로 대체
                    valid_accounts = {p.USER_ID.strip().lower(): p.USER_ID for p, _ in engines}
                    cited_accounts = []
                    for m in re.findall(r'계정:\s*(\S+)', answer):
                        real = valid_accounts.get(_strip_id_punct(m).strip().lower())
                        if real:
                            cited_accounts.append(real)
                    source_ids = [{"id": None, "account": acc} for acc in cited_accounts]

                if not source_ids:
                    # 마지막으로 답변에 나온 날짜로 계정 추정
                    mentioned_dates = dict.fromkeys(re.findall(r'\d{4}-\d{2}-\d{2}', answer))
                    seen_ids = set()
                    for date in mentioned_dates:
                        for user_id, smap in account_sender_maps.items():
                            match = next((real_id for real_id in smap if real_id.startswith(date)), None)
                            if match and match not in seen_ids:
                                seen_ids.add(match)
                                source_ids.append({"id": match, "account": user_id})
                                break  # 같은 날짜의 중복 귀속 방지

                display_answer = strip_ids_for_display(answer)

                return display_answer, source_ids

            result_container["result"] = loop.run_until_complete(_search())

        except Exception as e:
            traceback.print_exc()
            result_container["error"] = e
        finally:
            loop.close()

    # 계정이 많을 수 있어 대기 시간 확대
    t = threading.Thread(target=_run, daemon=True)
    t.start()
    t.join(timeout=180)

    if t.is_alive():
        raise RuntimeError("연합 검색 타임아웃 (180초)")

    if result_container["error"]:
        raise result_container["error"]

    elapsed = time.time() - start_time
    answer, source_ids = result_container["result"]
    print(f"[FEDERATED] 검색 완료: {elapsed:.2f}초, 계정 {len(accounts_paths)}개")

    # 실제 인용된 계정만 기록
    referenced = []
    seen_accounts = set()
    for s in source_ids:
        acc = s.get("account")
        if acc and acc not in seen_accounts:
            seen_accounts.add(acc)
            referenced.append(acc)
    _save_federated_query(
        accounts_paths, primary_user_id or accounts_paths[0].USER_ID,
        original_message, elapsed, "local", answer, referenced,
    )
    return answer, source_ids

# 여러 계정의 글로벌 검색 통합
def run_federated_global_search(message: str, original_message: str, accounts_paths: list,
                                 primary_user_id: str = None) -> tuple[str, list]:
    start_time = time.time()
    result_container = {"result": None, "error": None}

    # 별도 스레드에서 연합 글로벌 검색
    def _run():
        loop = asyncio.new_event_loop()
        asyncio.set_event_loop(loop)
        try:
            # 계정별 map 결과를 모아 reduce 한 번 실행
            async def _search():
                # 계정별 엔진 동시 로드
                async def _load_engine(paths):
                    try:
                        output_dir = os.path.join(paths.GRAPHRAG_ROOT, "output")
                        _, global_engine = await asyncio.to_thread(
                            get_engines, paths.USER_ID, output_dir, paths.GRAPHRAG_ROOT
                        )
                        return paths, global_engine
                    except Exception as e:
                        print(f"[FEDERATED-GLOBAL] {paths.USER_ID} 엔진 로드 실패, 스킵: {e}")
                        return None

                loaded = await asyncio.gather(*[_load_engine(paths) for paths in accounts_paths])
                engines = [item for item in loaded if item is not None]

                if not engines:
                    return "인덱싱된 계정이 없습니다.", [], []

                # 계정별 map 동시 실행
                async def _process_account(paths, engine):
                    context_result = await engine.context_builder.build_context(
                        query=message,
                        **engine.context_builder_params,
                    )
                    map_responses = await asyncio.gather(*[
                        engine._map_response_single_batch(
                            context_data=data, query=message,
                            max_length=engine.map_max_length,
                            **engine.map_llm_params,
                        )
                        for data in context_result.context_chunks
                    ])
                    print(f"[FEDERATED-GLOBAL] {paths.USER_ID}: map 배치 {len(map_responses)}개")
                    return map_responses

                account_results = await asyncio.gather(*[
                    _process_account(paths, engine) for paths, engine in engines
                ])
                all_map_responses = [r for responses in account_results for r in responses]

                # 전체 결과를 한 번만 합성
                _, first_engine = engines[0]
                reduce_response = await first_engine._reduce_response(
                    map_responses=all_map_responses,
                    query=message,
                    **first_engine.reduce_llm_params,
                )

                reduce_text = _strip_echoed_question(reduce_response.response)
                answer = re.sub(r'\[Data:.*?\]|\[데이터:.*?\]', '', reduce_text)
                answer = re.sub(r'\*+|#+', '', answer)
                answer = answer.strip()

                # 글로벌 검색은 개별 근거 없음, 참여 계정만 반환
                participated = [paths.USER_ID for paths, _ in engines]
                return answer, [], participated

            result_container["result"] = loop.run_until_complete(_search())

        except Exception as e:
            traceback.print_exc()
            result_container["error"] = e
        finally:
            loop.close()

    t = threading.Thread(target=_run, daemon=True)
    t.start()
    t.join(timeout=240)

    if t.is_alive():
        raise RuntimeError("연합 글로벌 검색 타임아웃 (240초)")

    if result_container["error"]:
        raise result_container["error"]

    elapsed = time.time() - start_time
    answer, source_ids, participated = result_container["result"]
    print(f"[FEDERATED-GLOBAL] 검색 완료: {elapsed:.2f}초, 계정 {len(accounts_paths)}개")
    _save_federated_query(
        accounts_paths, primary_user_id or accounts_paths[0].USER_ID,
        original_message, elapsed, "global", answer, participated,
    )
    return answer, source_ids

# 질문을 local 또는 global로 분류
def _classify_query_method(message: str) -> str:
    prompt = f"""다음 질문이 로컬 검색(특정 메일·인물·날짜·주제)에 적합한지,
                글로벌 검색(전체 경향·요약·패턴·빈도)에 적합한지 판단하라.
                "local" 또는 "global" 중 하나만 반환하라.

                질문: {message}"""

    client = openai.OpenAI(
        api_key=os.environ.get("LLM_API_KEY"),
    )

    res = client.chat.completions.create(
        model=os.getenv("SUB_TASK_CHAT_MODEL"),
        messages=[{"role": "user", "content": prompt}]
    )

    method = res.choices[0].message.content.strip().lower()
    print(f"[CLASSIFY] 질의: {message[:30]} → {method}")
    return method if method in ("local", "global") else "local"
