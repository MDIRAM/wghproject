import logging
import os
import uuid
from contextlib import asynccontextmanager
from pathlib import Path
from typing import Literal

from fastapi import (
    Depends,
    FastAPI,
    File,
    HTTPException,
    Query,
    UploadFile,
    status,
)
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from google.auth.transport import requests as google_requests
from google.oauth2 import id_token as google_id_token
from sqlalchemy import func, or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.admin import setup_admin
from app.auth import (
    create_access_token,
    get_current_user,
    get_optional_user,
    require_admin,
)
from app.database import SessionLocal, get_db, init_database
from app.models import Article, Bookmark, Comment, User
from app.schemas import (
    ArticleCreate,
    ArticleDetailOut,
    ArticleOut,
    ArticleType,
    ArticleUpdate,
    AuthResponse,
    BookmarkToggleOut,
    CommentCreate,
    CommentOut,
    GoogleLoginRequest,
    NextArticleOut,
    UploadOut,
    UserOut,
)
from app.seeder import seed_database
from app.vector_service import init_vector_store, search_article_ids, sync_article

logger = logging.getLogger(__name__)
UPLOAD_DIR = Path(__file__).resolve().parent.parent / "uploads"
UPLOAD_DIR.mkdir(parents=True, exist_ok=True)
GOOGLE_CLIENT_ID = os.getenv("GOOGLE_CLIENT_ID", "").strip()
APP_ENV = os.getenv("APP_ENV", "production").strip().lower()
MAX_UPLOAD_SIZE = 10 * 1024 * 1024
ALLOWED_IMAGE_TYPES = {
    "image/jpeg": ".jpg",
    "image/png": ".png",
    "image/webp": ".webp",
    "image/gif": ".gif",
}
IMAGE_SIGNATURES = {
    "image/jpeg": lambda data: data.startswith(b"\xff\xd8\xff"),
    "image/png": lambda data: data.startswith(b"\x89PNG\r\n\x1a\n"),
    "image/webp": lambda data: (
        len(data) >= 12 and data.startswith(b"RIFF") and data[8:12] == b"WEBP"
    ),
    "image/gif": lambda data: data.startswith((b"GIF87a", b"GIF89a")),
}


@asynccontextmanager
async def lifespan(_: FastAPI):
    init_database()
    init_vector_store()
    with SessionLocal() as db:
        seed_database(db)
    yield


app = FastAPI(
    title="WGH Entertainment API",
    description="Backend editorial game untuk aplikasi mobile WGH Entertainment.",
    version="1.0.0",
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
setup_admin(app)


@app.get("/", tags=["health"])
def root() -> dict[str, str]:
    return {
        "name": "WGH Entertainment API",
        "status": "ok",
        "docs": "/docs",
        "health": "/health",
        "api": "/api/v1",
    }


def _article_out(article: Article, is_bookmarked: bool = False) -> ArticleOut:
    return ArticleOut.model_validate(article).model_copy(
        update={"is_bookmarked": is_bookmarked}
    )


def _validate_next_article(
    db: Session, article_id: int | None, current_id: int | None = None
) -> None:
    if article_id is None:
        return
    if current_id is not None and article_id == current_id:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Artikel tidak dapat menjadi artikel berikutnya untuk dirinya sendiri.",
        )
    if db.get(Article, article_id) is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Artikel tujuan tidak ditemukan.")


def _is_bookmarked(db: Session, user_id: int | None, article_id: int) -> bool:
    if user_id is None:
        return False
    return (
        db.scalar(
            select(Bookmark.id).where(
                Bookmark.user_id == user_id,
                Bookmark.article_id == article_id,
            )
        )
        is not None
    )


@app.post("/api/v1/auth/demo", response_model=AuthResponse, tags=["auth"])
def demo_login(db: Session = Depends(get_db)) -> AuthResponse:
    user = db.scalar(select(User).where(User.email == "loki@example.com"))
    if user is None:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Akun demo belum tersedia. Coba lagi setelah startup selesai.",
        )
    return AuthResponse(
        access_token=create_access_token(user.id),
        user=UserOut.model_validate(user),
    )


@app.post("/api/v1/auth/google", response_model=AuthResponse, tags=["auth"])
def google_login(
    payload: GoogleLoginRequest,
    db: Session = Depends(get_db),
) -> AuthResponse:
    if not GOOGLE_CLIENT_ID and APP_ENV == "development":
        if not payload.id_token.startswith("dev:"):
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Mode development menerima id_token dengan format dev:<email>.",
            )
        email = payload.id_token[4:].strip().lower()
        name = email.partition("@")[0].replace(".", " ").title()
        avatar_url = None
        if email.count("@") != 1 or "." not in email.partition("@")[2]:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Email development tidak valid.",
            )
    elif not GOOGLE_CLIENT_ID:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Google Sign-In belum dikonfigurasi untuk environment ini.",
        )
    else:
        try:
            claims = google_id_token.verify_oauth2_token(
                payload.id_token,
                google_requests.Request(),
                GOOGLE_CLIENT_ID,
            )
        except ValueError:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Google ID token tidak valid atau sudah kedaluwarsa.",
            ) from None
        email = str(claims.get("email", "")).strip().lower()
        if not email or claims.get("email_verified") is not True:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Akun Google tidak memiliki email terverifikasi.",
            )
        name = str(claims.get("name") or email.partition("@")[0])[:100]
        avatar_url = claims.get("picture")
        if avatar_url is not None:
            avatar_url = str(avatar_url)[:255]

    user = db.scalar(select(User).where(User.email == email))
    if user is None:
        user = User(
            name=name[:100],
            email=email[:150],
            avatar_url=avatar_url,
            auth_provider="google",
        )
        db.add(user)
    else:
        user.auth_provider = "google"
        user.name = name[:100]
        if avatar_url is not None:
            user.avatar_url = avatar_url
    db.commit()
    db.refresh(user)
    return AuthResponse(
        access_token=create_access_token(user.id),
        user=UserOut.model_validate(user),
    )


@app.get("/api/v1/auth/me", response_model=UserOut, tags=["auth"])
def get_me(user: User = Depends(get_current_user)) -> UserOut:
    return UserOut.model_validate(user)


@app.get("/api/v1/articles", response_model=list[ArticleOut], tags=["articles"])
def list_articles(
    type: ArticleType | None = Query(default=None),
    search: str | None = Query(default=None, min_length=1, max_length=200),
    limit: int = Query(default=50, ge=1, le=100),
    db: Session = Depends(get_db),
    user: User | None = Depends(get_optional_user),
) -> list[ArticleOut]:
    base_query = select(Article)
    if type is not None:
        base_query = base_query.where(Article.type == type)

    if search:
        semantic_ids = search_article_ids(search, limit=100)
        semantic_query = base_query.where(Article.id.in_(semantic_ids))
        semantic_articles = list(db.scalars(semantic_query).all()) if semantic_ids else []
        semantic_by_id = {article.id: article for article in semantic_articles}

        lexical_query = base_query.where(
            or_(
                Article.game_title.ilike(f"%{search}%"),
                Article.title.ilike(f"%{search}%"),
                Article.category_label.ilike(f"%{search}%"),
            )
        ).order_by(Article.updated_at.desc())
        lexical_articles = list(db.scalars(lexical_query).all())

        ordered: list[Article] = []
        seen: set[int] = set()
        for article_id in semantic_ids:
            article = semantic_by_id.get(article_id)
            if article is not None and article.id not in seen:
                ordered.append(article)
                seen.add(article.id)
        for article in lexical_articles:
            if article.id not in seen:
                ordered.append(article)
                seen.add(article.id)
        articles = ordered[:limit]
    else:
        articles = list(
            db.scalars(base_query.order_by(Article.updated_at.desc()).limit(limit)).all()
        )

    bookmarked_ids: set[int] = set()
    if user is not None and articles:
        bookmarked_ids = set(
            db.scalars(
                select(Bookmark.article_id).where(
                    Bookmark.user_id == user.id,
                    Bookmark.article_id.in_([article.id for article in articles]),
                )
            ).all()
        )
    return [
        _article_out(article, article.id in bookmarked_ids)
        for article in articles
    ]


@app.get(
    "/api/v1/articles/{article_id}",
    response_model=ArticleDetailOut,
    tags=["articles"],
)
def get_article(
    article_id: int,
    db: Session = Depends(get_db),
    user: User | None = Depends(get_optional_user),
) -> ArticleDetailOut:
    article = db.get(Article, article_id)
    if article is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Artikel tidak ditemukan.")

    next_article = None
    if article.next_article is not None:
        next_article = NextArticleOut(
            id=article.next_article.id,
            title=article.next_article.title,
        )
    comment_count = db.scalar(
        select(func.count(Comment.id)).where(Comment.article_id == article.id)
    ) or 0
    output = ArticleDetailOut.model_validate(
        {
            **ArticleOut.model_validate(article).model_dump(),
            "is_bookmarked": _is_bookmarked(
                db, user.id if user is not None else None, article.id
            ),
            "next_article": next_article,
            "comment_count": comment_count,
        }
    )
    return output


@app.post(
    "/api/v1/articles",
    response_model=ArticleOut,
    status_code=status.HTTP_201_CREATED,
    tags=["articles"],
)
def create_article(
    payload: ArticleCreate,
    db: Session = Depends(get_db),
    _: User = Depends(require_admin),
) -> ArticleOut:
    _validate_next_article(db, payload.next_article_id)
    article = Article(**payload.model_dump())
    db.add(article)
    try:
        db.commit()
    except IntegrityError as error:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Artikel tidak dapat disimpan karena referensi data tidak valid.",
        ) from error
    db.refresh(article)
    sync_article(article)
    return _article_out(article)


@app.put(
    "/api/v1/articles/{article_id}",
    response_model=ArticleOut,
    tags=["articles"],
)
def update_article(
    article_id: int,
    payload: ArticleUpdate,
    db: Session = Depends(get_db),
    _: User = Depends(require_admin),
) -> ArticleOut:
    article = db.get(Article, article_id)
    if article is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Artikel tidak ditemukan.")

    changes = payload.model_dump(exclude_unset=True)
    if "next_article_id" in changes:
        _validate_next_article(db, changes["next_article_id"], current_id=article.id)
    for field, value in changes.items():
        setattr(article, field, value)
    try:
        db.commit()
    except IntegrityError as error:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Artikel tidak dapat diperbarui karena referensi data tidak valid.",
        ) from error
    db.refresh(article)
    sync_article(article)
    return _article_out(article)


@app.get("/api/v1/me/bookmarks", response_model=list[ArticleOut], tags=["bookmarks"])
def list_bookmarks(
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
) -> list[ArticleOut]:
    articles = db.scalars(
        select(Article)
        .join(Bookmark, Bookmark.article_id == Article.id)
        .where(Bookmark.user_id == user.id)
        .order_by(Bookmark.created_at.desc())
    ).all()
    return [_article_out(article, True) for article in articles]


@app.post(
    "/api/v1/articles/{article_id}/bookmark",
    response_model=BookmarkToggleOut,
    tags=["bookmarks"],
)
def toggle_bookmark(
    article_id: int,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
) -> BookmarkToggleOut:
    if db.get(Article, article_id) is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Artikel tidak ditemukan.")

    bookmark = db.scalar(
        select(Bookmark).where(
            Bookmark.user_id == user.id,
            Bookmark.article_id == article_id,
        )
    )
    if bookmark is not None:
        db.delete(bookmark)
        db.commit()
        return BookmarkToggleOut(bookmarked=False)

    db.add(Bookmark(user_id=user.id, article_id=article_id))
    try:
        db.commit()
    except IntegrityError as error:
        db.rollback()
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Bookmark telah berubah bersamaan. Silakan coba lagi.",
        ) from error
    return BookmarkToggleOut(bookmarked=True)


@app.get(
    "/api/v1/articles/{article_id}/comments",
    response_model=list[CommentOut],
    tags=["comments"],
)
def list_comments(
    article_id: int,
    db: Session = Depends(get_db),
) -> list[CommentOut]:
    if db.get(Article, article_id) is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Artikel tidak ditemukan.")
    comments = db.scalars(
        select(Comment)
        .where(Comment.article_id == article_id)
        .order_by(Comment.created_at.asc())
    ).all()
    return [
        CommentOut(
            id=comment.id,
            article_id=comment.article_id,
            user_id=comment.user_id,
            user_name=comment.user.name,
            user_initials="".join(
                part[0] for part in comment.user.name.split()[:2] if part
            ).upper(),
            avatar_url=comment.user.avatar_url,
            body=comment.body,
            created_at=comment.created_at,
        )
        for comment in comments
    ]


@app.post(
    "/api/v1/articles/{article_id}/comments",
    response_model=CommentOut,
    status_code=status.HTTP_201_CREATED,
    tags=["comments"],
)
def create_comment(
    article_id: int,
    payload: CommentCreate,
    db: Session = Depends(get_db),
    user: User = Depends(get_current_user),
) -> CommentOut:
    if db.get(Article, article_id) is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Artikel tidak ditemukan.")
    comment = Comment(
        article_id=article_id,
        user_id=user.id,
        body=payload.body.strip(),
    )
    if not comment.body:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Komentar tidak boleh kosong.",
        )
    db.add(comment)
    db.commit()
    db.refresh(comment)
    initials = "".join(part[0] for part in user.name.split()[:2] if part).upper()
    return CommentOut(
        id=comment.id,
        article_id=comment.article_id,
        user_id=comment.user_id,
        user_name=user.name,
        user_initials=initials,
        avatar_url=user.avatar_url,
        body=comment.body,
        created_at=comment.created_at,
    )


@app.post(
    "/api/v1/admin/uploads",
    response_model=UploadOut,
    status_code=status.HTTP_201_CREATED,
    tags=["admin"],
)
async def upload_cover(
    file: UploadFile = File(...),
    _: User = Depends(require_admin),
) -> UploadOut:
    extension = ALLOWED_IMAGE_TYPES.get(file.content_type or "")
    if extension is None:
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
    if not content or not IMAGE_SIGNATURES[file.content_type or ""](content):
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
