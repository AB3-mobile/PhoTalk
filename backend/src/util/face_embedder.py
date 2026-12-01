# 사진에서 얼굴을 찾고 얼굴 벡터를 만드는 파일이다.
# This file detects faces in photos and creates face embeddings.

import datetime
import hashlib
import io
import os
import sys
import threading
import urllib.request

import cv2
import numpy as np
from PIL import Image, ImageOps, UnidentifiedImageError

try:
    import pillow_heif

    pillow_heif.register_heif_opener()  # HEIC 사진 지원
except ImportError:  # 미설치 시 HEIC만 불가
    pillow_heif = None

# backend 폴더 경로
_BACKEND_DIR = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
MODEL_DIR = os.path.join(_BACKEND_DIR, "models", "face")

# 모델 파일별 다운로드 주소와 해시
_MODELS = {
    "face_detection_yunet_2023mar.onnx": (
        "https://github.com/opencv/opencv_zoo/raw/main/models/face_detection_yunet/face_detection_yunet_2023mar.onnx",
        "8f2383e4dd3cfbb4553ea8718107fc0423210dc964f9f4280604804ed2552fa4",
    ),
    "face_recognition_sface_2021dec.onnx": (
        "https://github.com/opencv/opencv_zoo/raw/main/models/face_recognition_sface/face_recognition_sface_2021dec.onnx",
        "0ba9fbfa01b5270c96627c4ef784da859931e02f04419c829e83484087c34e79",
    ),
}
_DETECTOR_FILE = "face_detection_yunet_2023mar.onnx"
_RECOGNIZER_FILE = "face_recognition_sface_2021dec.onnx"

# DB에 기록하는 모델 이름
EMBED_MODEL = "opencv-sface-2021dec"
EMBED_DIM = 128

# 업로드 허용 이미지 형식
ALLOWED_FORMATS = {
    "JPEG": "image/jpeg",
    "PNG": "image/png",
    "WEBP": "image/webp",
    "BMP": "image/bmp",
    "HEIF": "image/heic",
}
MAX_IMAGE_BYTES = 20 * 1024 * 1024

# 얼굴 검출 기준
_SCORE_THRESHOLD = 0.8
# 검출 시 긴 변 최대 크기
_DETECT_MAX_SIDE = 1280
# 썸네일 긴 변 크기
_THUMB_MAX_SIDE = 320


# 이미지가 아니거나 미지원 형식일 때 발생
class UnsupportedImageError(ValueError):
    """이미지가 아니거나 지원하지 않는 형식일 때"""


# 파일 해시 계산
def _sha256_file(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


# 모델이 없거나 깨졌으면 다운로드 후 경로 반환
def ensure_model(filename: str) -> str:
    url, expected = _MODELS[filename]
    path = os.path.join(MODEL_DIR, filename)
    if os.path.exists(path) and _sha256_file(path) == expected:
        return path

    os.makedirs(MODEL_DIR, exist_ok=True)
    tmp = path + ".part"
    print(f"[face] 모델 다운로드: {filename}")
    urllib.request.urlretrieve(url, tmp)
    actual = _sha256_file(tmp)
    if actual != expected:
        os.remove(tmp)
        raise RuntimeError(f"모델 파일 해시가 다릅니다: {filename} ({actual})")
    os.replace(tmp, path)
    return path


_lock = threading.Lock()
_detector = None
_recognizer = None


# 검출기와 인식기를 한 번만 로드
def _models():
    global _detector, _recognizer
    if _detector is None:
        det_path = ensure_model(_DETECTOR_FILE)
        rec_path = ensure_model(_RECOGNIZER_FILE)
        _detector = cv2.FaceDetectorYN.create(det_path, "", (320, 320), _SCORE_THRESHOLD, 0.3, 5000)
        _recognizer = cv2.FaceRecognizerSF.create(rec_path, "")
    return _detector, _recognizer


# 회전을 보정한 RGB 이미지 열기
def open_image(data: bytes):
    if not data:
        raise UnsupportedImageError("빈 파일입니다.")
    if len(data) > MAX_IMAGE_BYTES:
        raise UnsupportedImageError(f"파일이 너무 큽니다 (최대 {MAX_IMAGE_BYTES // (1024 * 1024)}MB).")
    try:
        img = Image.open(io.BytesIO(data))
        img.load()
    except (UnidentifiedImageError, OSError) as e:
        raise UnsupportedImageError("이미지 파일이 아니거나 읽을 수 없습니다.") from e

    fmt = (img.format or "").upper()
    if fmt not in ALLOWED_FORMATS:
        raise UnsupportedImageError(f"지원하지 않는 형식입니다: {fmt or '알 수 없음'} (JPEG, PNG, WebP, BMP, HEIC만 가능)")

    rgb = ImageOps.exif_transpose(img).convert("RGB")
    return rgb, ALLOWED_FORMATS[fmt], img


# EXIF 촬영일 읽기, 없으면 None
def read_taken_at(img: Image.Image):
    try:
        exif = img.getexif()
        raw = exif.get_ifd(0x8769).get(0x9003) or exif.get(0x0132)
        if not raw:
            return None
        return datetime.datetime.strptime(str(raw).strip("\x00 "), "%Y:%m:%d %H:%M:%S")
    except Exception:
        return None


# JPEG 썸네일 생성
def make_thumbnail(rgb: Image.Image) -> bytes:
    thumb = rgb.copy()
    thumb.thumbnail((_THUMB_MAX_SIDE, _THUMB_MAX_SIDE))
    buf = io.BytesIO()
    thumb.save(buf, format="JPEG", quality=85)
    return buf.getvalue()


# 얼굴 위치와 벡터를 큰 얼굴 순으로 반환
def extract_faces(rgb: Image.Image) -> list:
    bgr = cv2.cvtColor(np.asarray(rgb), cv2.COLOR_RGB2BGR)
    h, w = bgr.shape[:2]
    scale = min(1.0, _DETECT_MAX_SIDE / max(h, w))
    small = cv2.resize(bgr, (round(w * scale), round(h * scale))) if scale < 1.0 else bgr

    with _lock:
        detector, recognizer = _models()
        detector.setInputSize((small.shape[1], small.shape[0]))
        _, dets = detector.detect(small)
        if dets is None:
            return []

        faces = []
        for det in dets:
            aligned = recognizer.alignCrop(small, det)
            vec = recognizer.feature(aligned).flatten().astype(np.float32)
            norm = float(np.linalg.norm(vec))
            if norm == 0:
                continue
            x, y, bw, bh = (det[:4] / scale).tolist()  # 원본 좌표로 변환
            faces.append({
                "bbox": (max(0, round(x)), max(0, round(y)), round(bw), round(bh)),
                "score": float(det[-1]),
                "embedding": vec / norm,
            })

    faces.sort(key=lambda f: f["bbox"][2] * f["bbox"][3], reverse=True)
    return faces


# 벡터를 DB 저장용 바이트로 변환
def embedding_to_bytes(vec: np.ndarray) -> bytes:
    return np.asarray(vec, dtype="<f4").tobytes()


# DB 바이트를 벡터로 변환
def bytes_to_embedding(raw: bytes) -> np.ndarray:
    return np.frombuffer(raw, dtype="<f4")


if __name__ == "__main__":
    # 모델 사전 다운로드: python -m util.face_embedder --download
    if "--download" in sys.argv:
        for name in _MODELS:
            print(ensure_model(name))
    else:
        print("사용법: python -m util.face_embedder --download")
