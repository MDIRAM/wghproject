import asyncio
import hmac
import logging
import os
import re
import unicodedata
from pathlib import Path
from typing import Any

from fastapi import FastAPI, Request
from sqlalchemy import select
from sqlalchemy.orm import Session
from sqladmin import Admin, ModelView
from sqladmin.authentication import AuthenticationBackend
from sqladmin.fields import FileField as AdminFileField
from wtforms import FloatField, HiddenField, SelectField, StringField
from wtforms.validators import Length, NumberRange, Optional

from app.auth import SECRET_KEY
from app.database import engine
from app.models import Article, Bookmark, Comment, User
from app.uploads import (
    MAX_UPLOAD_SIZE,
    UPLOAD_DIR,
    InvalidImageUpload,
    store_cover_image,
)
from app.vector_service import delete_article_vector, sync_article

logger = logging.getLogger(__name__)


def _slugify(value: str) -> str:
    normalized = unicodedata.normalize("NFKD", value)
    ascii_value = normalized.encode("ascii", "ignore").decode("ascii")
    slug = re.sub(r"[^a-z0-9]+", "-", ascii_value.lower()).strip("-")
    return slug[:255].strip("-") or "article"


class WGHAdminAuthentication(AuthenticationBackend):
    async def login(self, request: Request) -> bool:
        form = await request.form()
        username = str(form.get("username", ""))
        password = str(form.get("password", ""))
        configured_username = os.getenv("ADMIN_USERNAME", "admin")
        configured_password = os.getenv("ADMIN_PASSWORD", "adminpassword")

        valid = hmac.compare_digest(username, configured_username) and hmac.compare_digest(
            password, configured_password
        )
        if valid:
            request.session.update({"wgh_admin_authenticated": True})
        return valid

    async def logout(self, request: Request) -> bool:
        request.session.clear()
        return True

    async def authenticate(self, request: Request) -> bool:
        return request.session.get("wgh_admin_authenticated") is True


class ArticleAdmin(ModelView, model=Article):
    name = "Article"
    name_plural = "Articles"
    create_template = "article_create.html"
    edit_template = "article_edit.html"
    can_create = True
    can_edit = True
    can_delete = True
    column_labels = {
        "title": "Judul",
        "summary": "Ringkasan",
        "content": "Isi artikel",
        "type": "Jenis artikel",
        "section": "Kategori",
        "game_title": "Game / Film",
        "review_score": "Skor review (0-10)",
        "verdict": "Kesimpulan Review",
        "created_at": "Dibuat",
    }
    column_list = [
        Article.section,
        Article.type,
        Article.game_title,
        Article.title,
        Article.slug,
        Article.review_score,
        Article.created_at,
    ]
    column_searchable_list = [Article.title, Article.game_title, Article.slug]
    column_sortable_list = [
        Article.id,
        Article.section,
        Article.type,
        Article.game_title,
        Article.created_at,
        Article.review_score,
    ]
    form_columns = [
        Article.title,
        Article.slug,
        Article.type,
        Article.section,
        Article.game_title,
        Article.summary,
        Article.content,
        Article.cover_image_url,
        Article.review_score,
        Article.verdict,
    ]
    form_overrides = {
        "section": SelectField,
        "type": SelectField,
        "review_score": FloatField,
    }
    form_args = {
        "section": {
            "choices": [
                ("games", "Games"),
                ("movies", "Movies"),
            ],
        },
        "type": {
            "choices": [
                ("news", "News"),
                ("review", "Review"),
                ("guide", "Guide (konten lama)"),
            ],
        },
        "review_score": {
            "validators": [Optional(), NumberRange(min=0, max=10)],
            "description": "Isi hanya untuk artikel Review.",
        },
        "verdict": {
            "description": "Kesimpulan singkat khusus artikel Review.",
        },
    }
    form_widget_args = {
        "slug": {"placeholder": "Otomatis dari judul jika dikosongkan"},
        "cover_image_upload": {
            "accept": "image/jpeg,image/png,image/webp,image/gif",
        },
    }

    async def scaffold_form(self, rules: list[str] | None = None):
        form = await super().scaffold_form(rules)
        fields: dict[str, Any] = {
            "slug": StringField(
                "Slug (opsional; otomatis dari judul)",
                validators=[Optional(), Length(max=255)],
                description="Boleh dikosongkan; slug akan dibuat dari judul.",
            ),
            "cover_image_url": HiddenField(),
            "cover_image_upload": AdminFileField("Cover Image"),
        }
        if rules is self._form_create_rules:
            fields["type"] = SelectField(
                "Jenis artikel",
                choices=[
                    ("news", "News"),
                    ("review", "Review"),
                ],
            )
        custom_form = type("ArticleAdminForm", (form,), fields)
        form()
        custom_form()
        custom_fields = dict(custom_form._unbound_fields)
        ordered_fields = []
        for field_name, _ in form._unbound_fields:
            ordered_fields.append((field_name, custom_fields.pop(field_name)))
            if field_name == "cover_image_url":
                ordered_fields.append(
                    ("cover_image_upload", custom_fields.pop("cover_image_upload"))
                )
        ordered_fields.extend(custom_fields.items())
        custom_form._unbound_fields = ordered_fields
        return custom_form

    async def on_model_change(
        self,
        data: dict[str, Any],
        model: Article,
        is_created: bool,
        _request: Request,
    ) -> None:
        upload = data.pop("cover_image_upload", None)
        if getattr(upload, "filename", ""):
            stream = getattr(upload, "file", None)
            if stream is None:
                stream = getattr(upload, "stream", None)
            if stream is None:
                raise ValueError("File gambar tidak dapat dibaca.")
            content = stream.read(MAX_UPLOAD_SIZE + 1)
            content_type = (
                getattr(upload, "content_type", None)
                or getattr(upload, "mimetype", "")
            )
            try:
                image_url, _ = store_cover_image(content, content_type)
            except InvalidImageUpload as error:
                raise ValueError(error.detail) from error
            data["cover_image_url"] = image_url

        elif not is_created and not data.get("cover_image_url"):
            data["cover_image_url"] = model.cover_image_url

        cover_url = str(data.get("cover_image_url") or "").strip()
        if is_created or cover_url != model.cover_image_url:
            if not cover_url.startswith("/uploads/"):
                raise ValueError("Pilih gambar dari editor cover.")
            filename = cover_url.removeprefix("/uploads/")
            if Path(filename).name != filename or not (UPLOAD_DIR / filename).is_file():
                raise ValueError("Gambar hasil crop tidak ditemukan. Coba upload ulang.")

        title = str(data.get("title") or model.title)
        submitted_slug = str(data.get("slug") or "").strip()
        if (
            not submitted_slug
            or (
                not is_created
                and submitted_slug == model.slug
                and title != model.title
            )
        ):
            slug_source = title
        else:
            slug_source = submitted_slug
        base_slug = _slugify(slug_source)
        candidate = base_slug
        suffix = 2
        with Session(engine) as session:
            while True:
                statement = select(Article.id).where(Article.slug == candidate)
                if not is_created:
                    statement = statement.where(Article.id != model.id)
                if session.scalar(statement) is None:
                    break
                suffix_text = f"-{suffix}"
                candidate = (
                    f"{base_slug[:255 - len(suffix_text)].rstrip('-')}{suffix_text}"
                )
                suffix += 1
        data["slug"] = candidate

    async def after_model_change(
        self, _data, model, _is_created, _request
    ) -> None:
        try:
            await asyncio.to_thread(sync_article, model)
        except Exception:
            logger.exception(
                "Could not index article %s after SQLAdmin save.", model.id
            )
            raise

    async def after_model_delete(self, model, _request) -> None:
        try:
            await asyncio.to_thread(delete_article_vector, model.id)
        except Exception:
            logger.exception(
                "Could not remove article %s from Qdrant after SQLAdmin delete.",
                model.id,
            )
            raise


class UserAdmin(ModelView, model=User):
    name = "User"
    name_plural = "Users"
    can_create = False
    column_exclude_list = [
        User.hashed_password,
        User.google_sub,
        User.avatar_url,
        User.bookmarks,
        User.comments,
    ]
    column_details_exclude_list = [User.hashed_password, User.google_sub]
    column_searchable_list = [User.username, User.email]
    column_sortable_list = [User.id, User.email, User.created_at]
    form_excluded_columns = [
        User.bookmarks,
        User.comments,
        User.display_name,
        User.custom_avatar,
        User.hashed_password,
        User.google_sub,
    ]


class CommentAdmin(ModelView, model=Comment):
    list_template = "comment_list.html"
    details_template = "comment_details.html"
    name = "Comment"
    name_plural = "Comments"
    can_create = False
    can_edit = False
    can_delete = True
    column_labels = {
        "id": "ID",
        "parent_id": "Balasan untuk ID",
        "created_at": "Dikirim",
        "user": "Member",
        "article": "Artikel",
        "body": "Isi komentar",
    }
    column_list = [
        Comment.id,
        Comment.parent_id,
        Comment.created_at,
        Comment.user,
        Comment.article,
        Comment.body,
    ]
    column_searchable_list = [Comment.body]
    column_sortable_list = [Comment.created_at]
    column_formatters = {
        Comment.user: lambda model, _: model.user.public_name,
        Comment.article: lambda model, _: model.article.title,
        Comment.body: lambda model, _: (
            model.body if len(model.body) <= 140 else f"{model.body[:137]}..."
        ),
    }
    column_formatters_detail = {
        Comment.user: lambda model, _: f"{model.user.public_name} ({model.user.email})",
        Comment.article: lambda model, _: model.article.title,
        Comment.body: lambda model, _: model.body,
    }


class BookmarkAdmin(ModelView, model=Bookmark):
    name = "Bookmark"
    name_plural = "Bookmarks"
    can_create = False
    can_edit = False
    can_delete = True
    column_labels = {
        "created_at": "Saved",
        "user": "Member",
        "article": "Saved article",
    }
    column_list = [
        Bookmark.created_at,
        Bookmark.user,
        Bookmark.article,
    ]
    column_sortable_list = [Bookmark.created_at]
    column_formatters = {
        Bookmark.user: lambda model, _: model.user.username,
        Bookmark.article: lambda model, _: model.article.title,
    }


def setup_admin(app: FastAPI) -> None:
    authentication_backend = WGHAdminAuthentication(secret_key=SECRET_KEY)
    admin = Admin(
        app,
        engine,
        authentication_backend=authentication_backend,
        templates_dir=str(Path(__file__).parent / "templates"),
    )
    admin.add_view(ArticleAdmin)
    admin.add_view(UserAdmin)
    admin.add_view(CommentAdmin)
    admin.add_view(BookmarkAdmin)
