# 설정과 템플릿으로 GraphRAG 프롬프트를 만드는 파일이다.
# This file renders the GraphRAG prompts from configs and templates.

import json
from jinja2 import Environment, FileSystemLoader, StrictUndefined
from pathlib import Path

# 프롬프트와 설정 파일 생성기
class PromptTemplate:
    WORKFLOW_NAMES = {
        "extract_graph", "summarize_descriptions", "summarize_attachment", "extract_claims", "community_reports", "local_search", "global_search"
    }
    NESTED_WORKFLOWS = {
        "global_search" : ["map", "reduce", "knowledge"]
    }

    # 경로 설정과 템플릿 환경 생성
    def __init__(self, domain: str):
        self.domain = domain
        self.config_path = Path(__file__).parent/"configs"/f"{domain}.json"
        self.output_dir = Path(__file__).parent.parent/"rendered"/domain

        if not self.config_path.exists():
            raise FileNotFoundError(f"config not found: {self.config_path}")

        self.env = Environment(loader=FileSystemLoader(str(Path(__file__).parent/"prompts")), trim_blocks=True, lstrip_blocks=True, undefined=StrictUndefined,)

    # 출력 폴더 생성
    def _ensure_output_dir(self) -> Path:
        self.output_dir.mkdir(parents=True, exist_ok=True)
        return self.output_dir

    # 프롬프트 하나 생성
    def _render_one_prompt(self, name: str, context: dict, prompts_dir: Path): 
        template = self.env.get_template(f"{name}.j2")
        rendered = template.render(**context)

        output_path = prompts_dir/f"{name}.txt"
        output_path.write_text(rendered, encoding="utf-8")
        print(f"[render] {output_path}")

    # 설정 파일 생성
    def _render_settings(self, config: dict): 
        template = self.env.get_template("settings.j2")
        rendered = template.render(**config) 

        output_dir =  self._ensure_output_dir()
        output_path = output_dir/f"settings.yaml"
        output_path.write_text(rendered, encoding="utf-8")
        print(f"[render] {output_path}")

    # 작업별 프롬프트와 설정 파일 생성
    def render(self):
        with open(self.config_path, encoding="utf-8") as file:
            config = json.load(file)

        # 작업 공통 값
        shared = {k: v for k, v in config.items() if k not in self.WORKFLOW_NAMES}  

        prompts_dir = self._ensure_output_dir()/"prompts"
        prompts_dir.mkdir(parents=True, exist_ok=True)

        for workflow in self.WORKFLOW_NAMES:
            value = config.get(workflow)
            if value is None:
                print(f"[skip] {self.domain}: {workflow} not configured")
                continue

            if workflow in self.NESTED_WORKFLOWS:  # 하위 구조가 있는 작업
                for sub in  self.NESTED_WORKFLOWS[workflow]:
                    sub_value = value.get(sub)
                    if sub_value is None:
                        print(f"[skip] {self.domain}: {workflow}.{sub} not configured")
                        continue
                    self._render_one_prompt(f"{workflow}_{sub}", {**shared, **sub_value}, prompts_dir)
            else:
                self._render_one_prompt(workflow, {**shared, **value}, prompts_dir)

        self._render_settings(config)

# 변경된 도메인만 다시 생성
def render_all_prompts():
    configs_dir = Path(__file__).parent/"configs"
    templates_dir = Path(__file__).parent/"prompts"
    rendered_dir = Path(__file__).parent.parent/"rendered"

    template_mtime = max((p.stat().st_mtime for p in templates_dir.glob("*.j2")), default=0)

    for config_path in configs_dir.glob("*.json"):
        domain = config_path.stem
        settings_path = rendered_dir/domain/"settings.yaml"
        source_mtime = max(config_path.stat().st_mtime, template_mtime)

        if settings_path.exists() and settings_path.stat().st_mtime >= source_mtime:
            print(f"[skip] {domain}: up to date")
            continue

        PromptTemplate(domain).render()


if __name__ == "__main__":
    render_all_prompts()
