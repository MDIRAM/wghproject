from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

ArticleKind = Literal["guide", "review"]


class UserOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    username: str
    email: str
    avatar_url: str | None
    created_at: datetime


class LoginRequest(BaseModel):
    username: str = Field(min_length=1, max_length=80)
    password: str = Field(min_length=1, max_length=128)


class AuthResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserOut


class ArticleCreate(BaseModel):
    title: str = Field(min_length=1, max_length=255)
    slug: str = Field(min_length=1, max_length=255)
    type: ArticleKind
    game_title: str = Field(min_length=1, max_length=150)
    summary: str = ""
    content: str = Field(min_length=1)
    cover_image_url: str = Field(min_length=1, max_length=500)
    callout_tip: str | None = None
    review_score: float | None = Field(default=None, ge=0.0, le=10.0)
    verdict: str | None = None
    next_article_id: int | None = None


class ArticleUpdate(BaseModel):
    title: str | None = Field(default=None, min_length=1, max_length=255)
    slug: str | None = Field(default=None, min_length=1, max_length=255)
    type: ArticleKind | None = None
    game_title: str | None = Field(default=None, min_length=1, max_length=150)
    summary: str | None = None
    content: str | None = Field(default=None, min_length=1)
    cover_image_url: str | None = Field(default=None, min_length=1, max_length=500)
    callout_tip: str | None = None
    review_score: float | None = Field(default=None, ge=0.0, le=10.0)
    verdict: str | None = None
    next_article_id: int | None = None


class ArticleOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    title: str
    slug: str
    type: ArticleKind
    game_title: str
    summary: str
    content: str
    cover_image_url: str
    callout_tip: str | None
    review_score: float | None
    verdict: str | None
    next_article_id: int | None
    created_at: datetime
    is_bookmarked: bool = False


class CommentOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    article_id: int
    user_id: int
    body: str
    created_at: datetime


class UploadOut(BaseModel):
    url: str
    filename: str
