import uuid
from pathlib import Path


UPLOAD_DIR = Path(__file__).resolve().parent.parent / "uploads"
MAX_UPLOAD_SIZE = 10 * 1024 * 1024
ALLOWED_IMAGE_TYPES = {
    "image/jpeg": (".jpg", lambda data: data.startswith(b"\xff\xd8\xff")),
    "image/png": (".png", lambda data: data.startswith(b"\x89PNG\r\n\x1a\n")),
    "image/webp": (
        ".webp",
        lambda data: len(data) >= 12
        and data.startswith(b"RIFF")
        and data[8:12] == b"WEBP",
    ),
    "image/gif": (
        ".gif",
        lambda data: data.startswith((b"GIF87a", b"GIF89a")),
    ),
}


class InvalidImageUpload(ValueError):
    def __init__(self, status_code: int, detail: str) -> None:
        super().__init__(detail)
        self.status_code = status_code
        self.detail = detail


def store_cover_image(content: bytes, content_type: str) -> tuple[str, str]:
    image = ALLOWED_IMAGE_TYPES.get(content_type)
    if image is None:
        raise InvalidImageUpload(
            415,
            "Format gambar yang didukung: JPEG, PNG, WebP, dan GIF.",
        )
    if len(content) > MAX_UPLOAD_SIZE:
        raise InvalidImageUpload(413, "Ukuran gambar maksimal 10 MiB.")

    extension, signature_check = image
    if not content or not signature_check(content):
        raise InvalidImageUpload(
            422,
            "Isi file tidak sesuai dengan format gambar yang dipilih.",
        )

    UPLOAD_DIR.mkdir(parents=True, exist_ok=True)
    filename = f"{uuid.uuid4().hex}{extension}"
    (UPLOAD_DIR / filename).write_bytes(content)
    return f"/uploads/{filename}", filename
