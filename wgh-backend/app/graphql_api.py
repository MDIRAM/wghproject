import logging
from dataclasses import dataclass
from datetime import datetime

import strawberry
from fastapi import Depends
from sqlalchemy import or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session
from strawberry.exceptions import GraphQLError
from strawberry.fastapi import BaseContext, GraphQLRouter
from strawberry.types import Info

from app.auth import get_optional_user
from app.database import get_db
from app.models import Article, Bookmark, Comment, User
from app.vector_service import search_article_ids

logger = logging.getLogger(__name__)


@strawberry.type
class NextArticleType:
    id: int
    title: str


@strawberry.type
class CommentType:
    id: int
    article_id: int
    user_id: int
    username: str
    user_initials: str
    avatar_url: str | None
    body: str
    created_at: datetime


@strawberry.type
class ArticleType:
    id: int
    title: str
    slug: str
    type: str
    game_title: str
    summary: str
    content: str
    cover_image_url: str
    callout_tip: str | None
    review_score: float | None
    verdict: str | None
    next_article_id: int | None
    created_at: datetime
    is_bookmarked: bool
    next_article: NextArticleType | None
    comments: list[CommentType]


@dataclass
class GraphQLContext(BaseContext):
    db: Session
    user: User | None


def _comment_type(comment: Comment) -> CommentType:
    initials = "".join(
        word[0] for word in comment.user.username.split()[:2] if word
    ).upper()
    return CommentType(
        id=comment.id,
        article_id=comment.article_id,
        user_id=comment.user_id,
        username=comment.user.username,
        user_initials=initials or comment.user.username[:1].upper(),
        avatar_url=comment.user.avatar_url,
        body=comment.body,
        created_at=comment.created_at,
    )


def _article_type(
    article: Article,
    db: Session,
    user: User | None,
    *,
    include_comments: bool = False,
) -> ArticleType:
    next_article = article.next_article
    is_bookmarked = False
    if user is not None:
        is_bookmarked = (
            db.scalar(
                select(Bookmark.id).where(
                    Bookmark.user_id == user.id,
                    Bookmark.article_id == article.id,
                )
            )
            is not None
        )
    comments = (
        db.scalars(
            select(Comment)
            .where(Comment.article_id == article.id)
            .order_by(Comment.created_at.asc())
        ).all()
        if include_comments
        else []
    )
    return ArticleType(
        id=article.id,
        title=article.title,
        slug=article.slug,
        type=article.type,
        game_title=article.game_title,
        summary=article.summary,
        content=article.content,
        cover_image_url=article.cover_image_url,
        callout_tip=article.callout_tip,
        review_score=article.review_score,
        verdict=article.verdict,
        next_article_id=article.next_article_id,
        created_at=article.created_at,
        is_bookmarked=is_bookmarked,
        next_article=(
            NextArticleType(id=next_article.id, title=next_article.title)
            if next_article is not None
            else None
        ),
        comments=[_comment_type(comment) for comment in comments],
    )


@strawberry.type
class Query:
    @strawberry.field
    def articles(
        self,
        info: Info[GraphQLContext, None],
        type: str | None = None,
        search: str | None = None,
    ) -> list[ArticleType]:
        db = info.context.db
        user = info.context.user
        query = select(Article)
        if type is not None:
            if type not in {"guide", "review"}:
                raise GraphQLError("type must be 'guide' or 'review'.")
            query = query.where(Article.type == type)

        if search and search.strip():
            search_term = search.strip()
            semantic_ids: list[int] = []
            try:
                semantic_ids = search_article_ids(search_term, limit=100)
            except Exception:
                logger.exception("Qdrant semantic search failed; using SQL LIKE.")

            if semantic_ids:
                semantic_articles = list(
                    db.scalars(query.where(Article.id.in_(semantic_ids))).all()
                )
                by_id = {article.id: article for article in semantic_articles}
                articles = [by_id[article_id] for article_id in semantic_ids if article_id in by_id]
            else:
                articles = []
            if not articles:
                articles = list(
                    db.scalars(
                        query.where(
                            or_(
                                Article.title.ilike(f"%{search_term}%"),
                                Article.game_title.ilike(f"%{search_term}%"),
                                Article.summary.ilike(f"%{search_term}%"),
                                Article.content.ilike(f"%{search_term}%"),
                            )
                        ).order_by(Article.created_at.desc())
                    ).all()
                )
        else:
            articles = list(
                db.scalars(query.order_by(Article.created_at.desc())).all()
            )

        return [
            _article_type(article, db, user)
            for article in articles
        ]

    @strawberry.field
    def article(
        self, info: Info[GraphQLContext, None], id: int
    ) -> ArticleType | None:
        article = info.context.db.get(Article, id)
        if article is None:
            return None
        return _article_type(
            article,
            info.context.db,
            info.context.user,
            include_comments=True,
        )

    @strawberry.field
    def my_bookmarks(self, info: Info[GraphQLContext, None]) -> list[ArticleType]:
        user = info.context.user
        if user is None:
            raise GraphQLError("Login diperlukan untuk melihat bookmark.")
        articles = info.context.db.scalars(
            select(Article)
            .join(Bookmark, Bookmark.article_id == Article.id)
            .where(Bookmark.user_id == user.id)
            .order_by(Bookmark.created_at.desc())
        ).all()
        return [
            _article_type(article, info.context.db, user)
            for article in articles
        ]


@strawberry.type
class Mutation:
    @strawberry.mutation
    def toggle_bookmark(
        self, info: Info[GraphQLContext, None], article_id: int
    ) -> bool:
        db = info.context.db
        user = info.context.user
        if user is None:
            raise GraphQLError("Login diperlukan untuk menyimpan bookmark.")
        if db.get(Article, article_id) is None:
            raise GraphQLError("Artikel tidak ditemukan.")

        bookmark = db.scalar(
            select(Bookmark).where(
                Bookmark.user_id == user.id,
                Bookmark.article_id == article_id,
            )
        )
        if bookmark is not None:
            db.delete(bookmark)
            db.commit()
            return False

        db.add(Bookmark(user_id=user.id, article_id=article_id))
        try:
            db.commit()
        except IntegrityError:
            db.rollback()
            raise GraphQLError("Bookmark berubah bersamaan. Coba lagi.") from None
        return True

    @strawberry.mutation
    def add_comment(
        self, info: Info[GraphQLContext, None], article_id: int, body: str
    ) -> CommentType:
        db = info.context.db
        user = info.context.user
        if user is None:
            raise GraphQLError("Login diperlukan untuk mengirim komentar.")
        if db.get(Article, article_id) is None:
            raise GraphQLError("Artikel tidak ditemukan.")
        clean_body = body.strip()
        if not clean_body or len(clean_body) > 5000:
            raise GraphQLError("Komentar harus berisi 1 sampai 5000 karakter.")

        comment = Comment(
            article_id=article_id,
            user_id=user.id,
            body=clean_body,
        )
        db.add(comment)
        db.commit()
        db.refresh(comment)
        return _comment_type(comment)


schema = strawberry.Schema(query=Query, mutation=Mutation)


def get_graphql_context(
    db: Session = Depends(get_db),
    user: User | None = Depends(get_optional_user),
) -> GraphQLContext:
    return GraphQLContext(db=db, user=user)


graphql_router = GraphQLRouter(
    schema,
    context_getter=get_graphql_context,
    graphiql=True,
)
