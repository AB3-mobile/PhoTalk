# 계정별 GraphRAG 검색 엔진을 만들고 캐시하는 파일이다.
# This file builds and caches the GraphRAG search engines per account.

import os
from pathlib import Path
import openai
import threading
# 캐시 동시 접근 방지용 잠금
_cache_lock = threading.Lock()
from graphrag.config.load_config import load_config
from graphrag.query.context_builder.entity_extraction import EntityVectorStoreKey
from graphrag.query.indexer_adapters import (
    read_indexer_entities,
    read_indexer_relationships,
    read_indexer_reports,
    read_indexer_text_units,
    read_indexer_communities,
)
from graphrag.query.structured_search.local_search.mixed_context import LocalSearchMixedContext
from graphrag.query.structured_search.local_search.search import LocalSearch
from graphrag_vectors.lancedb import LanceDBVectorStore
from collections.abc import AsyncGenerator
from graphrag.query.structured_search.global_search.community_context import GlobalCommunityContext
from graphrag.query.structured_search.global_search.search import GlobalSearch
from graphrag_llm.tokenizer import create_tokenizer
from graphrag_llm.config import TokenizerConfig

# OpenAI 채팅 모델 연결, 토큰 사용량 누적
class DirectOpenAIChatModel:
    # 클라이언트와 토큰 카운터 초기화
    def __init__(self, api_key: str, model: str, api_base: str | None = None):
        self._client = openai.AsyncOpenAI(api_key=api_key, base_url=api_base) if api_base else openai.AsyncOpenAI(api_key=api_key)
        self._model = model
        self._input_tokens = 0
        self._output_tokens = 0

    # 누적 토큰 사용량 반환 후 초기화
    def consume_usage(self) -> dict:
        result = {
            "model_name": self._model,
            "input_tokens": self._input_tokens,
            "output_tokens": self._output_tokens,
        }
        self._input_tokens = 0
        self._output_tokens = 0
        return result

    # 채팅 응답 생성과 토큰 누적
    async def completion_async(self, *, messages, stream: bool = False, **kwargs):
        params = dict(kwargs)
        # JSON 모드 옵션 변환
        if params.pop("response_format_json_object", False):
            params["response_format"] = {"type": "json_object"}

        if stream:
            return self._stream_completion(messages, params)

        response = await self._client.chat.completions.create(
            model=self._model,
            messages=messages,
            stream=False,
            **params,
        )
        if response.usage:
            self._input_tokens += response.usage.prompt_tokens
            self._output_tokens += response.usage.completion_tokens
        return response

    # 응답을 조각 단위로 전달
    async def _stream_completion(self, messages, params: dict) -> AsyncGenerator:
        stream = await self._client.chat.completions.create(
            model=self._model,
            messages=messages,
            stream=True,
            stream_options={"include_usage": True},
            **params,
        )
        async for chunk in stream:
            if chunk.usage:
                self._input_tokens += chunk.usage.prompt_tokens
                self._output_tokens += chunk.usage.completion_tokens
            if chunk.choices:
                yield chunk

# OpenAI 임베딩 모델 연결
class DirectOpenAIEmbedder:
    # 클라이언트와 모델 초기화
    def __init__(self, api_key: str, model: str, api_base: str | None = None):
        self._client = openai.OpenAI(api_key=api_key, base_url=api_base) if api_base else openai.OpenAI(api_key=api_key)
        self._model = model

    # 입력 문장 임베딩
    def embedding(self, *, input: list[str], **kwargs) -> "_EmbeddingResponse":
        response = self._client.embeddings.create(
            input=input,
            model=self._model
        )
        return _EmbeddingResponse([d.embedding for d in response.data])


# 임베딩 결과 형식 맞춤
class _EmbeddingResponse:
    # 벡터 목록 저장
    def __init__(self, embeddings: list[list[float]]):
        self._embeddings = embeddings

    # 전체 벡터 반환
    @property
    def embeddings(self) -> list[list[float]]:
        return self._embeddings

    # 첫 번째 벡터 반환, 없으면 빈 목록
    @property
    def first_embedding(self) -> list[float]:
        return self._embeddings[0] if self._embeddings else []

# 계정별 엔진 캐시
_engine_cache: dict = {}

# 인덱스 갱신 감지용 파일 수정 시각
def _get_output_mtime(output_dir: str) -> float:
    p = os.path.join(output_dir, "entities.parquet")
    return os.path.getmtime(p) if os.path.exists(p) else 0.0

# 로컬 검색 엔진 생성
def _build_local_engine(output_dir: str, graphrag_root: str) -> tuple[LocalSearch, "DirectOpenAIChatModel"]:
    import pandas as pd
    lancedb_uri = os.path.join(output_dir, "lancedb")
    # 설정 파일 읽기
    config = load_config(Path(graphrag_root))

    ls_config = config.local_search
    llm_config = config.completion_models["default_chat_model"]
    emb_config = config.embedding_models[ls_config.embedding_model_id]

    # 답변 생성 모델
    model = DirectOpenAIChatModel(
        api_key=os.environ["LLM_API_KEY"],
        model=llm_config.model,
        api_base=getattr(llm_config, "api_base", None),
    )
    text_embedder = DirectOpenAIEmbedder(
        api_key=emb_config.api_key,
        model=emb_config.model,
        api_base=getattr(emb_config, "api_base", None),
    )

    tokenizer = create_tokenizer(TokenizerConfig(type="tiktoken", encoding_name=config.chunking.encoding_model))

    # 인덱싱 결과 parquet 읽기
    entity_df    = pd.read_parquet(os.path.join(output_dir, "entities.parquet"))
    community_df = pd.read_parquet(os.path.join(output_dir, "communities.parquet"))
    relation_df  = pd.read_parquet(os.path.join(output_dir, "relationships.parquet"))
    report_df    = pd.read_parquet(os.path.join(output_dir, "community_reports.parquet"))
    text_unit_df = pd.read_parquet(os.path.join(output_dir, "text_units.parquet"))

    best_level = int(community_df['level'].value_counts().idxmax())
    # GraphRAG 객체로 변환
    entities      = read_indexer_entities(entity_df, community_df, community_level=best_level)
    relationships = read_indexer_relationships(relation_df)
    reports       = read_indexer_reports(report_df, community_df, community_level=best_level)
    text_units    = read_indexer_text_units(text_unit_df)

    # 벡터 저장소 연결
    description_embedding_store = LanceDBVectorStore(
        db_uri=lancedb_uri,
        index_name="entity_description",
        vector_size=config.vector_store.vector_size,
    )
    description_embedding_store.connect()

    # LLM에 넘길 문맥 생성기
    context_builder = LocalSearchMixedContext(
        entities=entities,
        entity_text_embeddings=description_embedding_store,
        text_embedder=text_embedder,
        text_units=text_units,
        community_reports=reports,
        relationships=relationships,
        covariates=None,
        tokenizer=tokenizer,
        embedding_vectorstore_key=EntityVectorStoreKey.ID,
    )

    prompt_path = os.path.join(graphrag_root, "prompts", "local_search.txt")
    with open(prompt_path, "r", encoding="utf-8") as f:
        system_prompt = f.read()

    # 로컬 검색 엔진
    engine = LocalSearch(
        model=model,
        context_builder=context_builder,
        tokenizer=tokenizer,
        system_prompt=system_prompt,
        model_params=dict(llm_config.call_args),
        context_builder_params={
            "text_unit_prop": ls_config.text_unit_prop,
            "community_prop": ls_config.community_prop,
            "top_k_mapped_entities": ls_config.top_k_entities,
            "top_k_relationships": ls_config.top_k_relationships,
            "max_context_tokens": ls_config.max_context_tokens,
            "include_entity_rank": True,
            "include_relationship_weight": True,
        },
        # 개조식 답변 형식 지정
        response_type="a concise breakdown organized as short markdown bullet points, one distinct point per line — avoid long flowing paragraphs",
    )
    return engine, model

# 글로벌 검색 엔진 생성
def _build_global_engine(output_dir: str, graphrag_root: str) -> tuple[GlobalSearch, "DirectOpenAIChatModel"]:
    import pandas as pd
    config = load_config(Path(graphrag_root))

    llm_config = config.completion_models["default_chat_model"]
    gs_config  = config.global_search

    model = DirectOpenAIChatModel(
        api_key=os.environ["LLM_API_KEY"],
        model=llm_config.model,
        api_base=getattr(llm_config, "api_base", None),
    )
    tokenizer = create_tokenizer(TokenizerConfig(type="tiktoken", encoding_name=config.chunking.encoding_model))

    # 커뮤니티 보고서와 엔티티만 사용
    entity_df    = pd.read_parquet(os.path.join(output_dir, "entities.parquet"))
    community_df = pd.read_parquet(os.path.join(output_dir, "communities.parquet"))
    report_df    = pd.read_parquet(os.path.join(output_dir, "community_reports.parquet"))

    # 전체 흐름 파악을 위해 가장 낮은 레벨 선택
    best_level = 0
    print(f"[ENGINE] global community_level 자동 선택: {best_level}")

    entities = read_indexer_entities(entity_df, community_df, community_level=best_level)
    reports  = read_indexer_reports(report_df, community_df, community_level=best_level)
    communities = read_indexer_communities(community_df, report_df)

    # 커뮤니티 보고서 문맥 생성기
    context_builder = GlobalCommunityContext(
        entities=entities,
        communities=communities,
        community_reports=reports,
        tokenizer=tokenizer,
    )

    prompts_dir = os.path.join(graphrag_root, "prompts")
    with open(os.path.join(prompts_dir, "global_search_map.txt"), "r", encoding="utf-8") as f:
        map_prompt = f.read()
    with open(os.path.join(prompts_dir, "global_search_reduce.txt"), "r", encoding="utf-8") as f:
        reduce_prompt = f.read()

    engine = GlobalSearch(
        model=model,
        context_builder=context_builder,
        tokenizer=tokenizer,
        map_system_prompt=map_prompt,  # 보고서별 요약용
        reduce_system_prompt=reduce_prompt,  # 요약을 합쳐 최종 답변 생성
        json_mode=False,
        map_llm_params=dict(llm_config.call_args),
        reduce_llm_params=dict(llm_config.call_args),
        max_data_tokens=gs_config.data_max_tokens,
        concurrent_coroutines=config.concurrent_requests,
        context_builder_params={
            "max_context_tokens": gs_config.max_context_tokens,
            "use_community_summary": False,
            "include_community_rank": True,
            "community_weight_name": "occurrence weight",
        },
        # 답변 형식 지정
        response_type=(
            "번호가 매겨진 순서 리스트(1, 2, 3...)로 작성한다. 항목 사이는 실제 줄바꿈으로 구분하고, "
            "한 줄에 여러 항목을 \" - \"로 이어붙이지 않는다. 각 항목은 반드시 아래 두 줄로만 구성한다:\n"
            "주제: <그 주제를 한 줄로 요약한 제목>\n"
            "내용: <그 주제에 대한 설명을 두세 문장으로 서술>\n"
            "제목/날짜/계정/채팅방/ID 같은 다른 필드는 추가하지 않는다. "
            "서두 문장부터 리스트 항목 전부까지 존댓말(-습니다/-입니다)로 일관되게 작성하고 반말은 쓰지 않는다. "
            "마크다운 굵게(**)나 헤더(#) 기호는 쓰지 않는다. "
            "항목은 중요도(importance score/rank)가 높은 순서로 배치한다."
        ),
    )
    return engine, model

# 계정별 엔진 반환, 인덱스가 바뀌면 새로 생성
def get_engines(user_id: str, output_dir: str, graphrag_root: str) -> tuple[LocalSearch, GlobalSearch]:
    mtime = _get_output_mtime(output_dir)

    # 인덱스가 없는 경우 대비
    if mtime == 0.0:
        raise RuntimeError(f"인덱스가 아직 생성되지 않았습니다: {output_dir}")

    with _cache_lock:
        cached = _engine_cache.get(user_id)

        if cached and cached["mtime"] == mtime:
            return cached["local"], cached["global"]

    # 엔진 생성은 잠금 밖에서 실행
    # 잠금 안에서 만들면 연합 검색이 순차 실행됨
    print(f"[ENGINE] 빌드 시작: {user_id}")
    local_engine,  local_model  = _build_local_engine(output_dir, graphrag_root)
    global_engine, global_model = _build_global_engine(output_dir, graphrag_root)

    with _cache_lock:
        _engine_cache[user_id] = {
            "local":         local_engine,
            "global":        global_engine,
            "local_model":   local_model,
            "global_model":  global_model,
            "mtime":         mtime,
        }
    print(f"[ENGINE] 빌드 완료: {user_id}")
    return local_engine, global_engine


# 누적 토큰 사용량 반환 후 초기화
def get_and_reset_usage(user_id: str, method: str) -> dict:
    with _cache_lock:
        cached = _engine_cache.get(user_id)
        if not cached:
            return {"model_name": None, "input_tokens": 0, "output_tokens": 0}
        key = "local_model" if method == "local" else "global_model"
        model: DirectOpenAIChatModel = cached[key]
        return model.consume_usage()
