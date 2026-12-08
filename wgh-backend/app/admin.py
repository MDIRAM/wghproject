import asyncio
import hmac
import logging
import os

from fastapi import FastAPI, Request
from sqladmin import Admin, ModelView
from sqladmin.authentication import AuthenticationBackend
from wtforms import PasswordField

from app.auth import SECRET_KEY, hash_password
from app.database import engine
from app.models import Article, Bookmark, Comment, User
from app.vector_service import delete_article_vector, sync_article

logger = logging.getLogger(__name__)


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
    column_list = [
        Article.id,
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
        Article.type,
        Article.game_title,
        Article.created_at,
        Article.review_score,
    ]
    form_excluded_columns = [Article.bookmarks, Article.comments, Article.next_article]

    async def after_model_change(self, data, model, is_created, request) -> None:
        try:
            await asyncio.to_thread(sync_article, model)
        except Exception:
            logger.exception(
                "Could not index article %s after SQLAdmin save.", model.id
            )
            raise

    async def after_model_delete(self, model, request) -> None:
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
    column_list = [
        User.id,
        User.username,
        User.email,
        User.created_at,
    ]
    column_searchable_list = [User.username, User.email]
    column_sortable_list = [User.id, User.email, User.created_at]
    form_extra_fields = {"password": PasswordField("Password")}
    form_excluded_columns = [
        User.bookmarks,
        User.comments,
        User.hashed_password,
    ]

    async def on_model_change(self, data, model, is_created, request) -> None:
        password = data.pop("password", "")
        if is_created and not password:
            raise ValueError("A password is required when creating a user.")
        if password:
            model.hashed_password = hash_password(password)


class CommentAdmin(ModelView, model=Comment):
    name = "Comment"
    name_plural = "Comments"
    column_list = [
        Comment.id,
        Comment.article_id,
        Comment.user_id,
        Comment.body,
        Comment.created_at,
    ]
    column_searchable_list = [Comment.body]
    column_sortable_list = [Comment.id, Comment.created_at]


class BookmarkAdmin(ModelView, model=Bookmark):
    name = "Bookmark"
    name_plural = "Bookmarks"
    column_list = [
        Bookmark.id,
        Bookmark.user_id,
        Bookmark.article_id,
        Bookmark.created_at,
    ]
    column_sortable_list = [Bookmark.id, Bookmark.created_at]


def setup_admin(app: FastAPI) -> None:
    authentication_backend = WGHAdminAuthentication(secret_key=SECRET_KEY)
    admin = Admin(app, engine, authentication_backend=authentication_backend)
    admin.add_view(ArticleAdmin)
    admin.add_view(UserAdmin)
    admin.add_view(CommentAdmin)
    admin.add_view(BookmarkAdmin)
