# GraphRAG 결과를 그래프 시각화용 JSON으로 변환하는 파일이다.
# This file converts GraphRAG results into JSON for graph visualization.

import pandas as pd
import json
import argparse
import os
import re
from config.settings import *
from util.user_path import UserPaths

# Email 설명에서 Subject 값 추출
def _extract_email_subject(description: str) -> str | None:
    m = re.search(r"Subject:\s*(.+?)\s*\|", description)
    return m.group(1).strip() if m and m.group(1).strip() else None

# 설명 앞의 관계 태그를 별도 값으로 분리
_RELATION_TAG_RE = re.compile(r"^\[관계:\s*([^\]]+?)\]\s*")

# 관계 라벨과 태그를 뺀 설명 반환
def _extract_relation_tag(description: str | None) -> tuple[str | None, str | None]:
    if not description:
        return None, description
    m = _RELATION_TAG_RE.match(description)
    if not m:
        return None, description
    return m.group(1).strip(), description[m.end():].strip()

# JSON에 담을 수 있는 값으로 변환
def _convert(val):
    try:
        if pd.isna(val):
            return None

    except Exception:
        pass

    if isinstance(val, float):
        return round(val, 6)  # 소수점 6자리 반올림

    if isinstance(val, (list, dict)):
        return val

    return val

# 노이즈로 볼 빈 이름 목록
_PLACEHOLDER_TITLES = {"NONE", "NULL", "N/A", "없음", "-", ""}

# 관계의 출발, 도착 컬럼명 찾기
def _rel_endpoint_cols(rel_df: pd.DataFrame) -> tuple[str, str]:
    src_col = next((c for c in ["source", "src", "source_id"] if c in rel_df.columns), rel_df.columns[0])
    tgt_col = next((c for c in ["target", "tgt", "target_id"] if c in rel_df.columns), rel_df.columns[1])
    return src_col, tgt_col

# 빈 이름 노드와 고립 노드 제거
def _clean_entities_and_relationships(
    entities_df: pd.DataFrame, rel_df: pd.DataFrame
) -> tuple[pd.DataFrame, pd.DataFrame]:
    title_col = "title" if "title" in entities_df.columns else "name"

    # 공백 제거와 대문자 변환
    def _norm(v) -> str:
        return str(v).strip().upper()

    # 빈 이름 엔티티 제거
    is_placeholder = entities_df[title_col].map(lambda v: _norm(v) in _PLACEHOLDER_TITLES)
    removed_placeholder = entities_df.loc[is_placeholder, title_col].tolist()
    entities_df = entities_df.loc[~is_placeholder].copy()

    src_col, tgt_col = _rel_endpoint_cols(rel_df)

    # 제거한 엔티티의 관계도 삭제
    removed_norm = {_norm(t) for t in removed_placeholder}
    if removed_norm:
        rel_df = rel_df.loc[
            ~(rel_df[src_col].map(_norm).isin(removed_norm) | rel_df[tgt_col].map(_norm).isin(removed_norm))
        ].copy()

    # 연결이 없는 노드 제거
    connected = set(rel_df[src_col].map(_norm)) | set(rel_df[tgt_col].map(_norm))
    is_isolated = ~entities_df[title_col].map(lambda v: _norm(v) in connected)
    removed_isolated = entities_df.loc[is_isolated, title_col].tolist()
    entities_df = entities_df.loc[~is_isolated].copy()

    if removed_placeholder:
        print(f"[정제] 자리표시자 이름(NONE 등) 노드 {len(removed_placeholder)}개 제거")
    if removed_isolated:
        print(f"[정제] 고립 노드(연결된 엣지 없음) {len(removed_isolated)}개 제거")

    return entities_df, rel_df


# 노드 목록 생성
def _build_nodes(entities_df: pd.DataFrame, communities_df: pd.DataFrame | None) -> list[dict]:

    print(f"entities 컬럼: {list(entities_df.columns)}")

    # 엔티티 ID와 커뮤니티 ID 연결
    community_map = {}

    if communities_df is not None:
        print(f"communities 컬럼: {list(communities_df.columns)}")
        if "entity_ids" in communities_df.columns:
            for _, row in communities_df.iterrows():
                cid = str(row.get("community", row.get("id", "")))
                eids = row["entity_ids"]
                if isinstance(eids, list):    
                    for eid in eids:   
                        community_map[str(eid)] = cid

    nodes = []

    for _, row in entities_df.iterrows():

        # 엣지와 맞추기 위해 title을 노드 ID로 사용
        nid = str(row.get("title", row.get("name", row.get("id", _))))
        entity_type = _convert(row.get("entity_type", row.get("type", None)))
        description = _convert(row.get("description", None))

        # Email 노드는 제목을 표시 이름으로 사용
        label = nid
        if str(entity_type).upper() == "EMAIL" and isinstance(description, str):
            subject = _extract_email_subject(description)
            if subject:
                label = subject

        node = {
            "id":                nid,
            "label":             label,  # 화면에 표시할 이름
            "entity_type":       entity_type,
            "description":       description,
            "human_readable_id": _convert(row.get("human_readable_id", None)),
            "source_id":         _convert(row.get("source_id", None)),
            "degree":            _convert(row.get("degree", None)),  # 연결된 엣지 수
            "weight":            _convert(row.get("weight", None)),
            "cluster":           _convert(row.get("cluster", community_map.get(nid, None))),  # 소속 커뮤니티 ID
            "level":             _convert(row.get("level", None)),
        }
        nodes.append(node)

    print(f"노드 {len(nodes)}개 생성")

    return nodes

# 엣지 목록 생성
def _build_edges(rel_df: pd.DataFrame) -> list[dict]:

    print(f"relationships 컬럼: {list(rel_df.columns)}")

    src_col = next((c for c in ["source", "src", "source_id"] if c in rel_df.columns), rel_df.columns[0])
    tgt_col = next((c for c in ["target", "tgt", "target_id"] if c in rel_df.columns), rel_df.columns[1])

    edges = []

    for i, row in rel_df.iterrows():
        relation_label, description = _extract_relation_tag(_convert(row.get("description", None)))
        edge = {
            "source":            str(row[src_col]),
            "target":            str(row[tgt_col]),
            "id":                _convert(row.get("id", str(i))),
            "human_readable_id": _convert(row.get("human_readable_id", None)),
            "description":       description,
            "relation_label":    relation_label,  # 가족, 연인, 친구 등 관계 분류
            "weight":            _convert(row.get("weight", 1.0)),
            "source_id":         _convert(row.get("source_id", None)),
            "level":             _convert(row.get("level", None)),
        }
        edges.append(edge)

    print(f"엣지 {len(edges)}개 생성")

    return edges

# 계정의 parquet을 읽어 JSON 저장
def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--base-dir", required=True)
    parser.add_argument("--user-id", required=True)
    parser.add_argument("--domain", required=True)
    args = parser.parse_args()

    paths = UserPaths(args.base_dir, args.user_id, args.domain)
    print("parquet → JSON 변환 시작\n")

    # 인덱싱 전이면 종료
    if not os.path.exists(paths.ENTITIES_PATH):
        print(f"[ERROR] 파일 없음: {paths.ENTITIES_PATH}")
        return

    if not os.path.exists(paths.RELATIONSHIPS_PATH):
        print(f"[ERROR] 파일 없음: {paths.RELATIONSHIPS_PATH}")
        return

    entities_df = pd.read_parquet(paths.ENTITIES_PATH)
    rel_df = pd.read_parquet(paths.RELATIONSHIPS_PATH)
    # 커뮤니티는 없을 수 있음
    communities_df = None
    if os.path.exists(paths.COMMUNITIES_PATH):
        communities_df = pd.read_parquet(paths.COMMUNITIES_PATH)

    # 원본은 두고 시각화 결과만 정제
    entities_df, rel_df = _clean_entities_and_relationships(entities_df, rel_df)

    print("노드 생성 중...")
    nodes = _build_nodes(entities_df, communities_df)

    print("\n엣지 생성 중...")
    edges = _build_edges(rel_df)

    os.makedirs(os.path.dirname(paths.GRAPH_JSON_PATH), exist_ok=True)

    graph_data = {
        "nodes": nodes,
        "edges": edges,
    }

    with open(paths.GRAPH_JSON_PATH, "w", encoding="utf-8") as f:  # 한글 깨짐 방지
        json.dump(graph_data, f, ensure_ascii=False, indent=2)

    print(f"\n완료")
    print(f"저장 경로 : {paths.GRAPH_JSON_PATH}")
    print(f"노드 수   : {len(nodes)}")
    print(f"엣지 수   : {len(edges)}")

if __name__ == "__main__":
    main()
