import hmac
import os

from fastapi import FastAPI, Request
from sqladmin import Admin, ModelView
from sqladmin.authentication import AuthenticationBackend

from app.auth import SECRET_KEY
from app.database import engine
from app.models import Article, Bookmark, Comment, User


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
        Article.category_label,
        Article.title,
        Article.author_name,
        Article.updated_at,
    ]
    column_searchable_list = [Article.title, Article.game_title]
    column_sortable_list = [Article.id, Article.type, Article.game_title, Article.updated_at]
    form_excluded_columns = [Article.bookmarks, Article.comments, Article.next_article]


class UserAdmin(ModelView, model=User):
    name = "User"
    name_plural = "Users"
    column_list = [
        User.id,
        User.name,
        User.email,
        User.auth_provider,
        User.is_admin,
        User.created_at,
    ]
    column_searchable_list = [User.name, User.email]
    column_sortable_list = [User.id, User.email, User.created_at]
    form_excluded_columns = [User.bookmarks, User.comments]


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
