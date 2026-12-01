# GraphRAG 인덱싱 진행률을 계산하는 파일이다.
# This file calculates the GraphRAG indexing progress.

import re
import os

# 단계별 결과 파일로 진행률과 메시지 계산
def get_stage_progress(output_dir, start_time, reported_progress=0):
    stage_map = [
        ("text_units.parquet",        15, "텍스트 유닛 생성 완료"),
        ("documents.parquet",         25, "문서 처리 완료"),
        ("entities.parquet",          65, "엔티티 추출 완료"),
        ("relationships.parquet",     75, "관계 추출 완료"),
        ("communities.parquet",       82, "커뮤니티 생성 완료"),
        ("community_reports.parquet", 95, "커뮤니티 리포트 생성 완료"),
    ]

    if not os.path.isdir(output_dir):
        return []

    try:
        entries = set(os.listdir(output_dir))
    except OSError:
        return []

    results = []
    for filename, prog, msg in stage_map:
        if prog <= reported_progress:
            continue
        if filename not in entries:
            continue
        try:
            if os.path.getmtime(os.path.join(output_dir, filename)) > start_time:
                results.append((prog, msg))
        except OSError:
            pass

    return results  # 낮은 진행률부터 정렬된 순서
