import logging
import mimetypes
import os
import secrets
from contextlib import asynccontextmanager
from pathlib import Path
from typing import Literal

from fastapi import Depends, FastAPI, File, HTTPException, Request, UploadFile, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, JSONResponse
from fastapi.staticfiles import StaticFiles
from sqlalchemy import or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session
from starlette.middleware.sessions import SessionMiddleware

from app.admin import setup_admin
from app.auth import (
    GOOGLE_CLIENT_ID,
    SECRET_KEY,
    create_access_token,
    get_optional_user,
    hash_password,
    verify_google_id_token,
)
from app.database import SessionLocal, get_db, init_database
from app.graphql_api import graphql_router
from app.models import Article, User
from app.schemas import AuthResponse, GoogleLoginRequest, UploadOut, UserOut
from app.uploads import (
    MAX_UPLOAD_SIZE,
    UPLOAD_DIR,
    InvalidImageUpload,
    store_cover_image,
)
from app.vector_service import init_vector_store, sync_article

logger = logging.getLogger(__name__)
UPLOAD_DIR.mkdir(parents=True, exist_ok=True)
mimetypes.add_type("image/webp", ".webp")


@asynccontextmanager
async def lifespan(_: FastAPI):
    init_database()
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
app.add_middleware(SessionMiddleware, secret_key=SECRET_KEY)

FRONTEND_DIR = Path(__file__).resolve().parents[2] / "frontend"
LANDING_PAGE = FRONTEND_DIR / "index.html"
if LANDING_PAGE.is_file():
    app.mount("/landing", StaticFiles(directory=FRONTEND_DIR / "landing"), name="landing")

    @app.get("/download", include_in_schema=False)
    def download_apk() -> FileResponse:
        apk = FRONTEND_DIR / "WGH-Entertainment.apk"
        if not apk.is_file():
            raise HTTPException(status_code=404, detail="APK belum tersedia.")
        return FileResponse(
            apk, filename=apk.name, media_type="application/vnd.android.package-archive",
            headers={"Cache-Control": "no-cache"},
        )

app.mount("/uploads", StaticFiles(directory=UPLOAD_DIR), name="uploads")
app.include_router(graphql_router, prefix="/graphql")
setup_admin(app)


def _auth_response(user: User) -> AuthResponse:
    return AuthResponse(
        access_token=create_access_token(user.id),
        user=UserOut.model_validate(user),
    )


def _google_username(db: Session, name: str | None, email: str) -> str:
    base = (name or email.partition("@")[0]).strip()[:80] or "WGH member"
    candidate = base
    suffix = 1
    while db.scalar(select(User.id).where(User.username == candidate)) is not None:
        suffix += 1
        suffix_text = f"-{suffix}"
        candidate = f"{base[: 80 - len(suffix_text)]}{suffix_text}"
    return candidate


def _get_or_create_google_user(db: Session, claims: dict[str, object]) -> User:
    subject = claims.get("sub")
    raw_email = claims.get("email")
    if not isinstance(subject, str) or not isinstance(raw_email, str):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Profil Google tidak lengkap.",
        )
    email = raw_email.strip().lower()
    if not email:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Profil Google tidak lengkap.",
        )

    user = db.scalar(select(User).where(User.google_sub == subject))
    if user is None:
        email_owner = db.scalar(select(User).where(User.email == email))
        if email_owner is not None:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Email ini sudah terhubung ke akun lain.",
            )

        name = claims.get("name")
        picture = claims.get("picture")
        user = User(
            username=_google_username(
                db,
                name if isinstance(name, str) else None,
                email,
            ),
            email=email,
            hashed_password=hash_password(secrets.token_urlsafe(48)),
            avatar_url=(
                picture
                if isinstance(picture, str) and len(picture) <= 500
                else None
            ),
            google_sub=subject,
        )
        db.add(user)
    else:
        email_owner = db.scalar(
            select(User).where(User.email == email, User.id != user.id)
        )
        if email_owner is not None:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Email akun Google ini sudah digunakan akun lain.",
            )
        user.email = email
        picture = claims.get("picture")
        if isinstance(picture, str) and len(picture) <= 500:
            user.avatar_url = picture

    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        user = db.scalar(select(User).where(User.google_sub == subject))
        if user is None:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Akun Google sudah digunakan. Coba masuk kembali.",
            ) from None

    db.refresh(user)
    return user


@app.get("/", tags=["health"], response_model=None)
def root(request: Request) -> FileResponse | JSONResponse:
    headers = {"Vary": "Accept"}
    if LANDING_PAGE.is_file() and "text/html" in request.headers.get("accept", ""):
        return FileResponse(LANDING_PAGE, headers=headers)

    info = {
        "name": "WGH Entertainment API",
        "status": "ok",
        "graphql": "/graphql",
        "admin": "/admin",
        "health": "/health",
    }
    return JSONResponse(info, headers=headers)


@app.get("/api/v1/auth/google-config", tags=["auth"])
def google_auth_config() -> dict[str, str]:
    if not GOOGLE_CLIENT_ID:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Google Sign-In belum dikonfigurasi di server.",
        )
    return {"server_client_id": GOOGLE_CLIENT_ID}


@app.post(
    "/api/v1/auth/google",
    response_model=AuthResponse,
    tags=["auth"],
)
def google_login(
    payload: GoogleLoginRequest,
    db: Session = Depends(get_db),
) -> AuthResponse:
    claims = verify_google_id_token(payload.id_token)
    user = _get_or_create_google_user(db, claims)
    return _auth_response(user)


@app.post(
    "/api/v1/upload",
    response_model=UploadOut,
    status_code=status.HTTP_201_CREATED,
    tags=["uploads"],
)
async def upload_cover(
    request: Request,
    file: UploadFile = File(...),
    user: User | None = Depends(get_optional_user),
) -> UploadOut:
    if user is None and request.session.get("wgh_admin_authenticated") is not True:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Sign in or log in as admin before uploading an image.",
        )
    content = await file.read(MAX_UPLOAD_SIZE + 1)
    await file.close()
    try:
        url, filename = store_cover_image(content, file.content_type or "")
    except InvalidImageUpload as error:
        raise HTTPException(
            status_code=error.status_code,
            detail=error.detail,
        ) from error
    return UploadOut(url=url, filename=filename)


@app.get("/health", tags=["health"])
def health_check() -> dict[Literal["status"], Literal["ok"]]:
    return {"status": "ok"}
