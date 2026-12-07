from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

ArticleType = Literal["guide", "review"]


class UserOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    name: str
    email: str
    avatar_url: str | None
    auth_provider: str
    is_admin: bool
    created_at: datetime


class AuthResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserOut


class GoogleLoginRequest(BaseModel):
    id_token: str = Field(min_length=1)


class ArticleCreate(BaseModel):
    type: ArticleType
    game_title: str = Field(min_length=1, max_length=150)
    category_label: str = Field(min_length=1, max_length=50)
    title: str = Field(min_length=1, max_length=255)
    subtitle: str | None = Field(default=None, max_length=255)
    cover_image: str = Field(min_length=1, max_length=500)
    author_name: str = Field(default="WGH", max_length=100)
    callout_text: str | None = None
    content: str = Field(min_length=1)
    review_score: int | None = Field(default=None, ge=1, le=10)
    verdict_label: str | None = Field(default=None, max_length=50)
    verdict_summary: str | None = None
    platform_tag: str | None = Field(default=None, max_length=100)
    next_article_id: int | None = None


class ArticleUpdate(BaseModel):
    type: ArticleType | None = None
    game_title: str | None = Field(default=None, min_length=1, max_length=150)
    category_label: str | None = Field(default=None, min_length=1, max_length=50)
    title: str | None = Field(default=None, min_length=1, max_length=255)
    subtitle: str | None = Field(default=None, max_length=255)
    cover_image: str | None = Field(default=None, min_length=1, max_length=500)
    author_name: str | None = Field(default=None, max_length=100)
    callout_text: str | None = None
    content: str | None = Field(default=None, min_length=1)
    review_score: int | None = Field(default=None, ge=1, le=10)
    verdict_label: str | None = Field(default=None, max_length=50)
    verdict_summary: str | None = None
    platform_tag: str | None = Field(default=None, max_length=100)
    next_article_id: int | None = None


class ArticleOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    type: ArticleType
    game_title: str
    category_label: str
    title: str
    subtitle: str | None
    cover_image: str
    author_name: str
    callout_text: str | None
    content: str
    review_score: int | None
    verdict_label: str | None
    verdict_summary: str | None
    platform_tag: str | None
    next_article_id: int | None
    created_at: datetime
    updated_at: datetime
    is_bookmarked: bool = False


class NextArticleOut(BaseModel):
    id: int
    title: str


class ArticleDetailOut(ArticleOut):
    next_article: NextArticleOut | None
    comment_count: int


class CommentCreate(BaseModel):
    body: str = Field(min_length=1, max_length=5000)


class CommentOut(BaseModel):
    id: int
    article_id: int
    user_id: int
    user_name: str
    user_initials: str
    avatar_url: str | None
    body: str
    created_at: datetime


class BookmarkToggleOut(BaseModel):
    bookmarked: bool


class UploadOut(BaseModel):
    url: str
    filename: str
