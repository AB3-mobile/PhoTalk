# 채팅방 참여자의 아바타 이미지를 생성하는 파일이다.
# This file generates avatar images for chatroom participants.

import os
import base64
import io
import re
import json
import hashlib
import threading
import requests
from collections import Counter
from concurrent.futures import ThreadPoolExecutor, as_completed
from dotenv import load_dotenv
from openai import OpenAI
from PIL import Image, ImageChops
from util.database.chatroom_reader import get_chatroom_people

load_dotenv("src/parquet/.env")

# 텍스트 판단용 LLM
text_client = OpenAI(
    api_key=os.getenv("LLM_API_KEY"),
)
client = text_client

# 이미지 생성 모델
IMAGE_MODEL = os.getenv("IMAGE_MODEL", "gpt-image-2.5-flare")
IMAGE_QUALITY = os.getenv("IMAGE_QUALITY", "low")

_map_lock = threading.Lock()

# 진행 중인 요청은 중복 생성 방지
_in_progress_lock = threading.Lock()
_in_progress = set()

# 본인 아바타는 진행 중인 요청의 완료 대기
_self_avatar_events = {}
_self_avatar_events_lock = threading.Lock()


# 이메일 해시 파일명
def _avatar_filename(email: str) -> str:
    return hashlib.md5(email.strip().lower().encode("utf-8")).hexdigest() + ".png"


# 아바타 주소 목록 읽기
def _load_avatar_map(paths) -> dict:
    if not os.path.exists(paths.MAIL_AVATARS_PATH):
        return {}
    with open(paths.MAIL_AVATARS_PATH, "r", encoding="utf-8") as f:
        return json.load(f)


# 이미지 파일 존재 확인
def _avatar_url_file_exists(paths, url: str) -> bool:
    if not url:
        return False
    filename = url.rstrip("/").rsplit("/", 1)[-1]
    if not filename:
        return False
    return os.path.exists(os.path.join(paths.AVATAR_IMAGES_DIR, filename))


# 아바타 주소 목록 저장
def _save_avatar_map(paths, avatar_map: dict):
    os.makedirs(paths.MAIL_STATICS_PATH, exist_ok=True)
    with open(paths.MAIL_AVATARS_PATH, "w", encoding="utf-8") as f:
        json.dump(avatar_map, f, ensure_ascii=False, indent=2)


# 참여자 ID 해시 파일명
def _chatroom_avatar_filename(participant_id: str) -> str:
    return hashlib.md5(participant_id.strip().encode("utf-8")).hexdigest() + ".png"


# 참여자 아바타 목록 읽기
def _load_chatroom_avatar_map(paths) -> dict:
    if not os.path.exists(paths.MESSAGE_AVATARS_PATH):
        return {}
    with open(paths.MESSAGE_AVATARS_PATH, "r", encoding="utf-8") as f:
        return json.load(f)


# 참여자 아바타 목록 저장
def _save_chatroom_avatar_map(paths, avatar_map: dict):
    os.makedirs(paths.MAIL_STATICS_PATH, exist_ok=True)
    with open(paths.MESSAGE_AVATARS_PATH, "w", encoding="utf-8") as f:
        json.dump(avatar_map, f, ensure_ascii=False, indent=2)


# 설명에서 관계 줄 추출
def _extract_relationship_hint(description: str) -> str:
    if not description:
        return ""
    m = re.search(r"관계:\s*(.+)", description)
    return m.group(1).strip() if m else ""


# 설명에서 말투 줄 추출
def _extract_tone_hint(description: str) -> str:
    if not description:
        return ""
    m = re.search(r"말투:\s*(.+)", description)
    return m.group(1).strip() if m else ""


# 해시로 고르는 외형 속성 목록
_BG_COLORS = [
    ("warm coral pink", "#F4B8B8"), ("sky blue", "#AEDFF7"), ("sage green", "#BFE3C8"),
    ("soft lavender", "#D8C6F0"), ("warm sand", "#F4D9A6"), ("seafoam teal", "#A8E0D8"),
    ("dusty rose", "#F0C4D6"), ("pale sunflower yellow", "#F6E2A0"), ("powder blue", "#C7D9F0"),
    ("muted mint", "#BEEBD9"), ("warm peach", "#F6CBA6"), ("soft periwinkle", "#C9CCF4"),
]
_HAIR_STYLES = [
    "short and neatly combed", "medium-length with a side part", "long and straight reaching the shoulders",
    "long and gently wavy", "tied back in a low ponytail", "a short bob cut",
    "tousled and slightly messy", "tied back in a neat bun", "shoulder-length with bangs",
]
_HAIR_COLORS = ["jet black", "dark brown", "warm chestnut brown", "soft ash brown"]
_ACCESSORIES = ["no accessories", "simple round glasses", "small stud earrings", "a thin headband", "rectangular glasses"]
_CLOTHING_COLORS = [
    "coral red", "navy blue", "olive green", "mustard yellow", "plum purple",
    "burnt orange", "deep teal", "rose pink", "charcoal gray", "warm brown",
]


# HEX 색상을 RGB로 변환
def _hex_to_rgb(hex_color: str) -> tuple:
    h = hex_color.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


# 같은 사람은 같은 외형이 되도록 선택
def _pick_style_attributes(seed_key: str) -> dict:
    n = int(hashlib.md5((seed_key or "").strip().lower().encode("utf-8")).hexdigest(), 16)
    bg_name, bg_hex = _BG_COLORS[n % len(_BG_COLORS)]
    return {
        "bg_name": bg_name,
        "bg_hex": bg_hex,
        "bg_rgb": _hex_to_rgb(bg_hex),
        "hair_style": _HAIR_STYLES[(n // 7) % len(_HAIR_STYLES)],
        "hair_color": _HAIR_COLORS[(n // 13) % len(_HAIR_COLORS)],
        "accessory": _ACCESSORIES[(n // 29) % len(_ACCESSORIES)],
        "clothing_color": _CLOTHING_COLORS[(n // 41) % len(_CLOTHING_COLORS)],
    }


# LLM으로 이름의 성별 추정
def _infer_gender_presentation(name: str) -> str:
    try:
        result = client.chat.completions.create(
            model=os.getenv("SUB_TASK_CHAT_MODEL"),
            messages=[
                {
                    "role": "system",
                    "content": "주어진 사람 이름만 보고 일반적으로 인지되는 성별을 판단하는 AI입니다. "
                                "이름은 한국어, 영어 등 다양한 언어/문화권에서 올 수 있으니 이름의 언어/문화권에 맞는 "
                                "통상적인 성별 인식 관습을 적용하세요. "
                                "반드시 female, male, unknown 중 하나만 정확히 출력하세요. 판단이 애매하면 unknown.",
                },
                {"role": "user", "content": f"이름: {name}"},
            ]
        )
        answer = result.choices[0].message.content.strip().lower()
        if "female" in answer:
            return "female"
        if "male" in answer:
            return "male"
    except Exception as e:
        print(f"[AVATAR] 성별 추론 실패 ({name}): {e}")
    return "unknown"


# 유명 브랜드는 도메인 고정
_KNOWN_BRAND_DOMAINS = {
    "instagram": "instagram.com", "pinterest": "pinterest.com", "google": "google.com",
    "google play": "google.com", "mcafee": "mcafee.com", "twitter": "x.com", "x": "x.com",
    "discord": "discord.com", "microsoft": "microsoft.com", "xbox": "xbox.com",
    "neo4j": "neo4j.com", "the neo4j team": "neo4j.com", "facebook": "facebook.com",
    "linkedin": "linkedin.com", "naver": "naver.com", "kakao": "kakaocorp.com",
    "amazon": "amazon.com", "apple": "apple.com", "netflix": "netflix.com",
    "youtube": "youtube.com", "spotify": "spotify.com", "slack": "slack.com",
    "zoom": "zoom.us", "adobe": "adobe.com", "dropbox": "dropbox.com",
    "paypal": "paypal.com", "ebay": "ebay.com", "samsung": "samsung.com",
    "lg": "lg.com", "steam": "steampowered.com", "playstation": "playstation.com",
    "nintendo": "nintendo.com", "airbnb": "airbnb.com", "uber": "uber.com",
    "github": "github.com", "figma": "figma.com", "notion": "notion.so",
}


# 기업 자동발송 계정 판별
def _classify_sender(name: str, domain: str) -> str | None:
    known = _KNOWN_BRAND_DOMAINS.get((name or "").strip().lower())
    if known:
        return known
    try:
        result = client.chat.completions.create(
            model=os.getenv("SUB_TASK_CHAT_MODEL"),
            messages=[
                {
                    "role": "system",
                    "content": (
                        "이메일 발신자 정보를 보고 이것이 실제로 존재하는 기업/서비스가 보낸 "
                        "자동 발송 계정(알림, 뉴스레터, 영수증, 마케팅 메일 등)인지 판단하는 AI입니다. "
                        "표시 이름이 유명 기업/서비스 이름과 일치하면, 이메일 도메인이 발송대행사 "
                        "도메인(예: sendgrid.net, mailgun.org, amazonses.com 등)이라서 그 기업의 "
                        "공식 도메인과 달라 보여도 표시 이름을 우선 신뢰해 그 기업으로 판단하세요. "
                        "실제로 존재하는 기업/서비스라면 그 기업의 공식 웹사이트 도메인만 "
                        "(예: google.com) 정확히 출력하세요. 실제 사람 개인 계정이거나 "
                        "어느 기업인지 확실하지 않으면 정확히 'PERSON'이라고만 출력하세요."
                    ),
                },
                {"role": "user", "content": f"표시 이름: {name}\n이메일 도메인: {domain}"},
            ]
        )
        answer = (result.choices[0].message.content or "").strip()
        if not answer or answer.upper() == "PERSON":
            return None
        m = re.search(r"[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}", answer)
        return m.group(0).lower() if m else None
    except Exception as e:
        print(f"[AVATAR] 기업 판별 실패 ({name}): {e}")
        return None


# 로고의 도형 영역 마스크 생성
def _logo_content_mask(logo: Image.Image) -> Image.Image:
    alpha = logo.split()[-1]
    if alpha.getextrema()[0] < 250:  # 투명 배경은 알파 기준
        return alpha.point(lambda a: 255 if a >= 32 else 0)
    rgb = logo.convert("RGB")
    diff = ImageChops.difference(rgb, Image.new("RGB", rgb.size, (255, 255, 255))).convert("L")
    return diff.point(lambda d: 255 if d >= 24 else 0)


# 로고 여백 제거
def _trim_logo_padding(logo: Image.Image) -> tuple[Image.Image, Image.Image] | tuple[None, None]:
    w, h = logo.size
    mask = _logo_content_mask(logo)
    bbox = mask.getbbox()
    if not bbox:
        return logo, mask
    # 과도한 잘림 방지
    pad = max(1, round(max(w, h) * 0.01))
    left, top, right, bottom = bbox
    bbox = (max(0, left - pad), max(0, top - pad), min(w, right + pad), min(h, bottom + pad))
    return logo.crop(bbox), mask.crop(bbox)


# 단색 로고의 배경색 추출
def _logo_badge_color(logo: Image.Image, mask: Image.Image) -> tuple[int, int, int] | None:
    rgb = logo.convert("RGB")
    pixels = list(rgb.getdata())
    mask_data = list(mask.getdata())
    content = [px for px, m in zip(pixels, mask_data) if m]
    if not content:
        return None

    fill_ratio = len(content) / (logo.width * logo.height)
    if fill_ratio >= 0.68:
        # 이미 배지 형태면 그대로 사용
        return None

    # 한 색이 대부분이면 단색 로고
    buckets = Counter((r // 32, g // 32, b // 32) for r, g, b in content)
    top_bucket, top_count = buckets.most_common(1)[0]
    if top_count / len(content) < 0.75:
        # 다색 로고는 그대로 사용
        return None

    top_pixels = [
        px for px, m in zip(pixels, mask_data)
        if m and (px[0] // 32, px[1] // 32, px[2] // 32) == top_bucket
    ]
    r = sum(p[0] for p in top_pixels) // len(top_pixels)
    g = sum(p[1] for p in top_pixels) // len(top_pixels)
    b = sum(p[2] for p in top_pixels) // len(top_pixels)
    return (r, g, b)


# 로고를 정사각형에 맞춤
def _pad_logo_square(image_bytes: bytes, canvas_size: int = 512) -> bytes:
    logo = Image.open(io.BytesIO(image_bytes)).convert("RGBA")
    logo, mask = _trim_logo_padding(logo)
    badge_color = _logo_badge_color(logo, mask)

    if badge_color is not None:
        white_glyph = Image.new("RGBA", logo.size, (255, 255, 255, 255))
        white_glyph.putalpha(mask)
        logo = white_glyph
        bg_rgba = badge_color + (255,)
    else:
        bg_rgba = (255, 255, 255, 255)

    # 작은 이미지가 뭉개지지 않도록 확대 배율 제한
    scale = min(max(canvas_size / logo.width, canvas_size / logo.height), 6.0)
    new_size = (max(1, round(logo.width * scale)), max(1, round(logo.height * scale)))
    logo = logo.resize(new_size, Image.LANCZOS)
    canvas = Image.new("RGBA", (canvas_size, canvas_size), bg_rgba)
    x, y = (canvas_size - logo.width) // 2, (canvas_size - logo.height) // 2
    canvas.paste(logo, (x, y), logo)
    out = io.BytesIO()
    canvas.convert("RGB").save(out, format="PNG")
    return out.getvalue()


_BRAND_LOGOS_DIR = os.path.join(os.path.dirname(__file__), "brand_logos")

# 화질이 낮은 브랜드는 준비한 이미지 사용
_HARDCODED_LOGO_FILES = {
    "pinterest.com": "pinterest.png",
    "mcafee.com": "mcafee.png",
    "neo4j.com": "neo4j.png",
}


# 준비한 로고를 여백만 두고 배치
def _place_hardcoded_logo(image_bytes: bytes, canvas_size: int = 512) -> bytes:
    logo = Image.open(io.BytesIO(image_bytes)).convert("RGBA")
    logo, _ = _trim_logo_padding(logo)
    target = int(canvas_size * 0.68)
    scale = min(target / max(logo.width, logo.height), 6.0)
    new_size = (max(1, round(logo.width * scale)), max(1, round(logo.height * scale)))
    logo = logo.resize(new_size, Image.LANCZOS)
    canvas = Image.new("RGBA", (canvas_size, canvas_size), (255, 255, 255, 255))
    x, y = (canvas_size - logo.width) // 2, (canvas_size - logo.height) // 2
    canvas.paste(logo, (x, y), logo)
    out = io.BytesIO()
    canvas.convert("RGB").save(out, format="PNG")
    return out.getvalue()


# 기업 로고 가져오기, 실패 시 None
def _fetch_company_logo(domain: str) -> bytes | None:
    hardcoded = _HARDCODED_LOGO_FILES.get(domain)
    if hardcoded:
        filepath = os.path.join(_BRAND_LOGOS_DIR, hardcoded)
        if os.path.exists(filepath):
            with open(filepath, "rb") as f:
                return _place_hardcoded_logo(f.read())

    for url in (
        f"https://logo.clearbit.com/{domain}?size=256",
        f"https://www.google.com/s2/favicons?sz=256&domain={domain}",
    ):
        try:
            res = requests.get(url, timeout=8)
            if res.status_code == 200 and res.content and len(res.content) > 200:
                return _pad_logo_square(res.content)
        except Exception as e:
            print(f"[AVATAR] 로고 요청 실패 ({url}): {e}")
    return None


# 관계 힌트를 영어로 번역
def _translate_hint_to_english(hint: str) -> str:
    try:
        result = text_client.chat.completions.create(
            model=os.getenv("SUB_TASK_CHAT_MODEL"),
            messages=[
                {
                    "role": "system",
                    "content": "다음 한 줄짜리 관계 설명을 이미지 생성 프롬프트에 넣을 수 있도록 "
                                "간결한 영어 한 문장으로 번역하세요. 번역 결과 외의 다른 말은 절대 하지 마세요.",
                },
                {"role": "user", "content": hint},
            ]
        )
        return (result.choices[0].message.content or "").strip()
    except Exception as e:
        print(f"[AVATAR] 관계 힌트 번역 실패: {e}")
        return ""


# 아바타 생성 프롬프트 작성
def _build_avatar_prompt(name: str, relationship_hint: str = "", seed_key: str = "") -> str:
    context_block = ""
    if relationship_hint:
        translated_hint = _translate_hint_to_english(relationship_hint[:200])
        if translated_hint:
            context_block = f"""

[Persona context — style inspiration only, never literal]
A short note about this person's relationship to the user: "{translated_hint}"
Use this ONLY as soft inspiration for clothing style and mood (e.g. business-casual for a colleague, relaxed casual for a friend/family member). Never depict any text, objects, logos, or literal scenes from this note."""

    attrs = _pick_style_attributes(seed_key or name)
    gender = _infer_gender_presentation(name)
    gender_line = {
        "female": "Depict this person with a clearly feminine gender presentation.",
        "male": "Depict this person with a clearly masculine gender presentation.",
        "unknown": "This person's gender is ambiguous from their name — depict them with a gender-neutral, androgynous presentation.",
    }[gender]

    return f"""You are the illustration engine for a unified corporate contact-avatar system, in the visual language of products like Slack, Notion, or Linear's default member avatars. Every avatar you generate must look like it belongs to the exact same icon set — consistent style, consistent rules, every time. Each person in this set must look like a clearly distinct individual, not a reused default template.

[Hard rule — read first, applies to the whole image]
The ENTIRE image outside the person's head/hair/shoulders must be a single pure flat solid color ({attrs['bg_name']}, hex {attrs['bg_hex']}) — perfectly flat, uniform, edge-to-edge, corner-to-corner, with zero variation. Do NOT draw a picture frame, border, mat/matting, vignette, spotlight, or a circular/oval disc of any other color or shade behind the person. Nothing decorative behind or around the subject, ever — just the one flat color.

[Subject]
A single friendly portrait of one person whose given name is "{name}". {gender_line}{context_block}

[Individual appearance — follow exactly, these make this avatar visually distinct from everyone else in the set]
- Hair: {attrs['hair_color']}, styled {attrs['hair_style']}.
- Accessory: {attrs['accessory']}.
- Clothing: a flat, solid {attrs['clothing_color']} top.
- Background: pure flat {attrs['bg_name']} (hex {attrs['bg_hex']}) filling the entire canvas edge-to-edge behind the person. Completely uniform, no gradient, no vignette, no texture, no shape, no glow, no spotlight. Absolutely NO circular disc, badge, frame, or any shape of a different shade behind the person — the background must be one single flat rectangle of this color, corner to corner.

[Art direction]
- Flat vector illustration, modern corporate-avatar style: clean geometric shapes, confident outlines of uniform stroke width. No gradients, no soft shading, no drop shadows, no textures, no glossy highlights anywhere in the image.
- The face must read clearly even at very small sizes (this renders as a ~40px circular icon): simple but expressive eyes, nose, and a warm closed-mouth smile. Never leave the face blank or featureless.

[Framing & composition]
- The face must look directly at the viewer: a straight-on, frontal head-on pose with both eyes looking straight ahead into the camera. Do NOT draw a 3/4 turned angle, side profile, or head tilted/turned away — the nose must point straight forward at the center of the image, perfectly symmetrical left-to-right.
- Close-up, centered, symmetrical portrait, zoomed in so the face is the clear focal point — tighter than a standard shoulders-up photo, more like a close-up headshot. Still keep a small margin of empty space above the hair and on both sides so the hairstyle silhouette isn't cropped.
- The entire head, the full hairstyle silhouette, and both ears must be completely visible. The head should occupy roughly 70-80% of the image height — the face should read as large and prominent, not small within a wide shot.
- The shoulders and clothing should extend all the way down and bleed off the bottom edge of the canvas, with NO background visible below the body — only the head/hair area needs top and side margin, the torso should fill edge-to-edge at the bottom like a standard cropped profile-picture avatar.

[Technical constraints]
- Square canvas, 1:1 aspect ratio.
- No text, no logos, no watermarks, no signatures, no UI chrome, no photorealism, no 3D rendering, no anime style.
- No border, no frame, no outline, no card edge of any kind around the outer edge of the canvas — the background color must reach all four edges directly.""".strip()


# 인물만 잘라 단색 배경에 배치
def _normalize_composition(image_bytes: bytes, bg_rgb: tuple, min_top: float = 0.02, min_side: float = 0.03) -> bytes:
    rgba = Image.open(io.BytesIO(image_bytes)).convert("RGBA")
    subject = rgba.convert("RGB")
    orig_w, orig_h = subject.size
    alpha = rgba.split()[-1]

    # 가장자리 번짐 방지를 위해 알파 이진화
    alpha = alpha.point(lambda p: 255 if p > 80 else 0)

    r, g, b = subject.split()
    cutout = Image.merge("RGBA", (r, g, b, alpha))

    bbox = alpha.getbbox()
    canvas = Image.new("RGBA", (orig_w, orig_h), bg_rgb + (255,))

    if not bbox:
        # 인물을 못 찾으면 원본 반환
        return image_bytes

    left, top, right, bottom = bbox
    content_w, content_h = right - left, bottom - top
    if content_w <= 0 or content_h <= 0:
        return image_bytes

    cropped = cutout.crop(bbox)

    scale = (orig_h * (1 - min_top)) / content_h
    max_w = orig_w * (1 - 2 * min_side)
    if content_w * scale > max_w:
        scale = max_w / content_w

    new_w, new_h = max(1, round(content_w * scale)), max(1, round(content_h * scale))
    resized = cropped.resize((new_w, new_h), Image.LANCZOS)

    canvas.alpha_composite(resized, ((orig_w - new_w) // 2, orig_h - new_h))

    out = io.BytesIO()
    canvas.convert("RGB").save(out, format="PNG")
    return out.getvalue()


# 아바타 이미지 생성
def generate_avatar_image_bytes(name: str, relationship_hint: str = "", seed_key: str = "") -> bytes:
    attrs = _pick_style_attributes(seed_key or name)
    prompt = _build_avatar_prompt(name, relationship_hint, seed_key)
    response = text_client.images.generate(
        model=IMAGE_MODEL,
        prompt=prompt,
        size="1024x1024",
        quality=IMAGE_QUALITY,
        background="transparent",
        output_format="png",
    )
    raw_bytes = base64.b64decode(response.data[0].b64_json)
    return _normalize_composition(raw_bytes, attrs["bg_rgb"])


_SELF_AVATAR_KEY = "__self__"


# 본인 아바타를 한 번만 생성
def generate_self_avatar(paths, name: str) -> str:
    avatar_map = _load_avatar_map(paths)
    cached = avatar_map.get(_SELF_AVATAR_KEY)
    if cached and _avatar_url_file_exists(paths, cached):
        return cached

    lock_key = (paths.USER_ID, _SELF_AVATAR_KEY)
    with _self_avatar_events_lock:
        event = _self_avatar_events.get(lock_key)
        is_owner = event is None
        if is_owner:
            event = threading.Event()
            _self_avatar_events[lock_key] = event

    if not is_owner:
        # 다른 요청이 생성 중이면 결과 대기
        event.wait(timeout=240)
        return _load_avatar_map(paths).get(_SELF_AVATAR_KEY) or cached

    try:
        os.makedirs(paths.AVATAR_IMAGES_DIR, exist_ok=True)
        image_bytes = generate_avatar_image_bytes(name or "나", "", paths.USER_ID + ":self")
        filename = _avatar_filename(_SELF_AVATAR_KEY + ":" + paths.USER_ID)
        filepath = os.path.join(paths.AVATAR_IMAGES_DIR, filename)
        with open(filepath, "wb") as f:
            f.write(image_bytes)
        url = f"/person-avatar-image/{paths.USER_ID}/{filename}"
        with _map_lock:
            latest = _load_avatar_map(paths)
            latest[_SELF_AVATAR_KEY] = url
            _save_avatar_map(paths, latest)
        return url
    finally:
        with _self_avatar_events_lock:
            _self_avatar_events.pop(lock_key, None)
        event.set()




# 저장된 참여자 아바타 반환
def get_cached_chatroom_people_avatars(paths) -> dict:
    return _load_chatroom_avatar_map(paths)


# 아바타 없는 참여자만 생성
def generate_chatroom_people_avatars_batch(paths) -> dict:
    people = get_chatroom_people(paths.USER_ID)
    if not people:
        return {}

    os.makedirs(paths.MESSAGE_AVATAR_IMAGES_DIR, exist_ok=True)
    avatar_map = _load_chatroom_avatar_map(paths)

    targets = []
    seen = set()
    for p in people:
        participant_id = (p.get("participant_id") or "").strip()
        name = (p.get("name") or "").strip()
        if not participant_id or not name or participant_id in seen:
            continue
        seen.add(participant_id)
        if participant_id not in avatar_map:
            tone_hint = _extract_tone_hint(p.get("description") or "")
            targets.append((participant_id, name, tone_hint))

    # 참여자 한 명의 아바타 생성
    def _generate_one(participant_id, name, tone_hint):
        try:
            image_bytes = generate_avatar_image_bytes(name, tone_hint, participant_id)

            filename = _chatroom_avatar_filename(participant_id)
            filepath = os.path.join(paths.MESSAGE_AVATAR_IMAGES_DIR, filename)
            with open(filepath, "wb") as f:
                f.write(image_bytes)
            url = f"/chatroom-person-avatar-image/{paths.USER_ID}/{filename}"
            with _map_lock:
                avatar_map[participant_id] = url
                _save_chatroom_avatar_map(paths, avatar_map)
            print(f"[AVATAR] 참여자 아바타 생성 완료: {participant_id} ({name})")
            return participant_id, url
        except Exception as e:
            print(f"[AVATAR] 참여자 아바타 생성 실패 ({participant_id}): {e}")
            return participant_id, None

    if targets:
        with ThreadPoolExecutor(max_workers=min(len(targets), 3)) as executor:
            futures = [executor.submit(_generate_one, pid, name, hint) for pid, name, hint in targets]
            for future in as_completed(futures):
                future.result()

    return {pid: avatar_map[pid] for pid in seen if pid in avatar_map}
