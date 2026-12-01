# 대화가 줄 중간에서 잘리지 않게 GraphRAG 분할 방식을 바꾸는 파일이다.
# This file patches GraphRAG chunking to keep message lines whole.

# 단어가 잘리면 잘못된 엔티티 발생
# PYTHONPATH에 있으면 자동 실행되므로 파일 이름 변경 불가
import logging

logger = logging.getLogger(__name__)


# 줄 단위로 묶어 청크 생성
def _split_text_line_aware(text, chunk_size, chunk_overlap, encode, decode):
    if not text:
        return []

    lines = text.splitlines(keepends=True)
    if not lines:
        return []

    line_token_counts = [len(encode(line)) for line in lines]
    n_lines = len(lines)

    chunks = []
    start = 0
    while start < n_lines:
        # 한 줄이 너무 길면 토큰 단위로 분할
        if line_token_counts[start] > chunk_size:
            oversized_tokens = encode(lines[start])
            sub_start = 0
            while sub_start < len(oversized_tokens):
                sub_end = min(sub_start + chunk_size, len(oversized_tokens))
                chunks.append(decode(list(oversized_tokens[sub_start:sub_end])))
                if sub_end == len(oversized_tokens):
                    break
                sub_start += chunk_size - chunk_overlap
            start += 1
            continue

        cur_tokens = 0
        end = start
        while end < n_lines:
            lt = line_token_counts[end]
            if lt > chunk_size:
                break  # 긴 줄은 따로 처리
            if cur_tokens + lt > chunk_size and end > start:
                break
            cur_tokens += lt
            end += 1

        chunk_text = "".join(lines[start:end])
        chunks.append(chunk_text)

        if end >= n_lines:
            break

        # 겹치는 토큰만큼 줄 단위로 되돌아감
        back = end
        overlap_tokens = 0
        while back > start and overlap_tokens < chunk_overlap:
            back -= 1
            overlap_tokens += line_token_counts[back]

        next_start = back if back > start else end  # 무한루프 방지
        start = next_start

    return chunks


# tokens 분할 방식 교체
def install():
    try:
        from graphrag_chunking.chunker import Chunker
        from graphrag_chunking.chunker_factory import register_chunker
        from graphrag_chunking.create_chunk_results import create_chunk_results
    except ImportError as e:
        logger.warning("[line_aware_chunker] graphrag_chunking import 실패, 패치 미적용: %s", e)
        return

    # 줄 경계를 지키는 분할기
    class LineAwareTokenChunker(Chunker):

        # 분할 설정 저장
        def __init__(self, size, overlap, encode, decode, **kwargs):
            self._size = size
            self._overlap = overlap
            self._encode = encode
            self._decode = decode

        # 텍스트를 청크로 분할
        def chunk(self, text, transform=None):
            chunks = _split_text_line_aware(
                text,
                chunk_size=self._size,
                chunk_overlap=self._overlap,
                encode=self._encode,
                decode=self._decode,
            )
            return create_chunk_results(chunks, transform=transform, encode=self._encode)

    register_chunker("tokens", LineAwareTokenChunker)
    logger.info("[line_aware_chunker] 'tokens' 청킹 전략을 LineAwareTokenChunker로 교체 완료")
    print("[line_aware_chunker] 'tokens' 청킹 전략을 LineAwareTokenChunker로 교체 완료")


install()
