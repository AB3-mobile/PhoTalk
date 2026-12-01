# 경로와 RAG 엔진 설정을 모아둔 파일이다.
# This file collects the path and RAG engine settings.

import os

# 프로젝트 루트
BASE_DIR = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

# 도메인별 GraphRAG 설정 파일 경로
def GRAPHRAG_SETTINGS_DIR(domain):
    return os.path.join(BASE_DIR, "parquet_template", "rendered", domain, "settings.yaml")

# 도메인별 GraphRAG 프롬프트 폴더 경로
def GRAPHRAG_PROMPTS_DIR(domain):
    return os.path.join(BASE_DIR, "parquet_template", "rendered", domain, "prompts")

# 대화 블록 구분자
MAIL_BLOCK_SEP = "============================================================"

# 사용하는 RAG 엔진
RAG_ENGINE = "graphrag"
