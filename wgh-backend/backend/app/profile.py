import base64
import binascii
import logging
import unicodedata
from io import BytesIO
from pathlib import Path
from uuid import uuid4

from PIL import Image, ImageOps
from sqlalchemy import select
from sqlalchemy.orm import Session
from strawberry.exceptions import GraphQLError

from app.models import User
from app.moderation import censor
from app.uploads import UPLOAD_DIR

logger = logging.getLogger(__name__)


def _avatar_bytes(photo: str) -> bytes:
    if len(photo) > 240 * 1024:
        raise GraphQLError("Foto terlalu besar. Pilih foto lain.")
    try:
        data = base64.b64decode(photo, validate=True)
        with Image.open(BytesIO(data), formats=["JPEG", "PNG", "WEBP"]) as image:
            if max(image.size) > 2048 or getattr(image, "is_animated", False):
                raise ValueError
            image.load()
            image = ImageOps.exif_transpose(image)
            image.thumbnail((384, 384))
            output = BytesIO()
            image.convert("RGB").save(output, "JPEG", quality=85)
            return output.getvalue()
    except (ValueError, OSError, binascii.Error, Image.DecompressionBombError):
        raise GraphQLError("Pilih foto JPEG, PNG, atau WebP yang valid.") from None


def _remove_photo(path: Path) -> None:
    try:
        path.unlink(missing_ok=True)
    except OSError:
        logger.warning("Could not remove old profile photo %s", path.name)


def save_profile(db: Session, owner: User, name: str, photo: str | None, reset: bool) -> User:
    name = unicodedata.normalize("NFKC", name.strip())
    if not 1 <= len(name) <= 80 or any(unicodedata.category(c) in ("Cc", "Cf") for c in name):
        raise GraphQLError("Gunakan nama tampilan 1–80 karakter tanpa karakter kontrol.")
    if censor(name) != name:
        raise GraphQLError("Nama ini mengandung kata yang tidak diizinkan.")
    if reset and photo is not None:
        raise GraphQLError("Pilih satu tindakan untuk foto profil.")
    content = _avatar_bytes(photo) if photo is not None else None
    user = db.scalars(
        select(User).where(User.id == owner.id).with_for_update()
        .execution_options(populate_existing=True)
    ).one()
    old = user.custom_avatar
    user.display_name = name
    new_path = None
    try:
        if content is not None:
            UPLOAD_DIR.mkdir(parents=True, exist_ok=True)
            new_path = UPLOAD_DIR / f"avatar-{uuid4().hex}.jpg"
            new_path.write_bytes(content)
            user.custom_avatar = f"/uploads/{new_path.name}"
        elif reset:
            user.custom_avatar = None
        db.commit()
    except Exception:
        db.rollback()
        if new_path:
            _remove_photo(new_path)
        raise
    if old and old != user.custom_avatar and old.startswith("/uploads/avatar-"):
        _remove_photo(UPLOAD_DIR / Path(old).name)
    return user
