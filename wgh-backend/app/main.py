import logging
import os
import uuid
from contextlib import asynccontextmanager
from pathlib import Path
from typing import Literal

from fastapi import Depends, FastAPI, File, HTTPException, UploadFile, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.admin import setup_admin
from app.auth import (
    create_access_token,
    get_current_user,
    verify_password,
)
from app.database import SessionLocal, get_db, init_database
from app.graphql_api import graphql_router
from app.models import Article, User
from app.schemas import AuthResponse, LoginRequest, UploadOut, UserOut
from app.seeder import seed_database
from app.vector_service import init_vector_store, sync_article

logger = logging.getLogger(__name__)
UPLOAD_DIR = Path(__file__).resolve().parent.parent / "uploads"
UPLOAD_DIR.mkdir(parents=True, exist_ok=True)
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


@asynccontextmanager
async def lifespan(_: FastAPI):
    init_database()
    with SessionLocal() as db:
        seed_database(db)
    init_vector_store()
    with SessionLocal() as db:
        for article in db.scalars(select(Article)).all():
            sync_article(article)
    yield


app = FastAPI(
    title="WGH Entertainment API",
    description="REST authentication and GraphQL article API for WGH Entertainment.",
    version="2.0.0",
    lifespan=lifespan,
)

configured_origins = [
    origin.strip()
    for origin in os.getenv("CORS_ORIGINS", "*").split(",")
    if origin.strip()
]
app.add_middleware(
    CORSMiddleware,
    allow_origins=configured_origins,
    allow_credentials="*" not in configured_origins,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.mount("/uploads", StaticFiles(directory=UPLOAD_DIR), name="uploads")
app.include_router(graphql_router, prefix="/graphql")
setup_admin(app)


def _auth_response(user: User) -> AuthResponse:
    return AuthResponse(
        access_token=create_access_token(user.id),
        user=UserOut.model_validate(user),
    )


@app.get("/", tags=["health"])
def root() -> dict[str, str]:
    return {
        "name": "WGH Entertainment API",
        "status": "ok",
        "graphql": "/graphql",
        "admin": "/admin",
        "health": "/health",
    }


@app.post(
    "/api/v1/auth/login",
    response_model=AuthResponse,
    tags=["auth"],
)
def login(payload: LoginRequest, db: Session = Depends(get_db)) -> AuthResponse:
    user = db.scalar(select(User).where(User.username == payload.username))
    if user is None or not verify_password(payload.password, user.hashed_password):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Username atau password salah.",
            headers={"WWW-Authenticate": "Bearer"},
        )
    return _auth_response(user)


@app.post(
    "/api/v1/auth/demo-login",
    response_model=AuthResponse,
    tags=["auth"],
)
def demo_login(db: Session = Depends(get_db)) -> AuthResponse:
    user = db.scalar(select(User).where(User.username == "loki"))
    if user is None:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Akun demo belum tersedia. Coba lagi setelah startup selesai.",
        )
    return _auth_response(user)


@app.post(
    "/api/v1/upload",
    response_model=UploadOut,
    status_code=status.HTTP_201_CREATED,
    tags=["uploads"],
)
async def upload_cover(
    file: UploadFile = File(...),
    _: User = Depends(get_current_user),
) -> UploadOut:
    image = ALLOWED_IMAGE_TYPES.get(file.content_type or "")
    if image is None:
        raise HTTPException(
            status_code=status.HTTP_415_UNSUPPORTED_MEDIA_TYPE,
            detail="Format gambar yang didukung: JPEG, PNG, WebP, dan GIF.",
        )

    content = await file.read(MAX_UPLOAD_SIZE + 1)
    await file.close()
    if len(content) > MAX_UPLOAD_SIZE:
        raise HTTPException(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail="Ukuran gambar maksimal 10 MiB.",
        )
    extension, signature_check = image
    if not content or not signature_check(content):
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Isi file tidak sesuai dengan format gambar yang dipilih.",
        )

    filename = f"{uuid.uuid4().hex}{extension}"
    (UPLOAD_DIR / filename).write_bytes(content)
    return UploadOut(url=f"/uploads/{filename}", filename=filename)


@app.get("/health", tags=["health"])
def health_check() -> dict[Literal["status"], Literal["ok"]]:
    return {"status": "ok"}
