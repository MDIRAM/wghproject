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

PUBLIC_ARTICLE_TYPES = ("news", "review")


@strawberry.type
class NextArticleType:
    id: int
    title: str


@strawberry.type
class CommentType:
    id: int
    parent_id: int | None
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
    section: str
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
        parent_id=comment.parent_id,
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
            .order_by(Comment.created_at.asc(), Comment.id.asc())
        ).all()
        if include_comments
        else []
    )
    return ArticleType(
        id=article.id,
        title=article.title,
        slug=article.slug,
        type=article.type,
        section=article.section,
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
        if type is None or type == "latest":
            query = query.where(Article.type.in_(PUBLIC_ARTICLE_TYPES))
        elif type == "games":
            query = query.where(
                Article.section == "games",
                Article.type == "news",
            )
        elif type == "game_reviews":
            query = query.where(
                Article.section == "games",
                Article.type == "review",
            )
        elif type == "movies":
            query = query.where(
                Article.section == "movies",
                Article.type.in_(PUBLIC_ARTICLE_TYPES),
            )
        elif type in PUBLIC_ARTICLE_TYPES:
            query = query.where(Article.type == type)
        else:
            raise GraphQLError(
                "type must be 'latest', 'games', 'game_reviews', 'movies', "
                "'news', or 'review'."
            )

        if search and search.strip():
            search_term = search.strip()
            escaped_term = (
                search_term.replace("\\", "\\\\")
                .replace("%", "\\%")
                .replace("_", "\\_")
            )
            search_pattern = f"%{escaped_term}%"
            prefix_pattern = f"{escaped_term}%"
            word_prefix_pattern = f"% {escaped_term}%"
            game_title_prefix_matches = list(
                db.scalars(
                    query.where(
                        or_(
                            Article.game_title.ilike(prefix_pattern, escape="\\"),
                            Article.game_title.ilike(
                                word_prefix_pattern, escape="\\"
                            ),
                        )
                    ).order_by(Article.created_at.desc())
                ).all()
            )
            matched_ids = [
                article.id for article in game_title_prefix_matches
            ]

            title_prefix_query = query.where(
                or_(
                    Article.title.ilike(prefix_pattern, escape="\\"),
                    Article.title.ilike(word_prefix_pattern, escape="\\"),
                )
            )
            if matched_ids:
                title_prefix_query = title_prefix_query.where(
                    Article.id.not_in(matched_ids)
                )
            title_prefix_matches = list(
                db.scalars(
                    title_prefix_query.order_by(Article.created_at.desc())
                ).all()
            )
            matched_ids.extend(
                article.id for article in title_prefix_matches
            )

            substring_query = query.where(
                or_(
                    Article.title.ilike(search_pattern, escape="\\"),
                    Article.game_title.ilike(search_pattern, escape="\\"),
                )
            )
            if matched_ids:
                substring_query = substring_query.where(
                    Article.id.not_in(matched_ids)
                )
            substring_matches = list(
                db.scalars(
                    substring_query.order_by(Article.created_at.desc())
                ).all()
            )
            articles = (
                game_title_prefix_matches
                + title_prefix_matches
                + substring_matches
            )
            if not articles:
                articles = list(
                    db.scalars(
                        query.where(
                            or_(
                                Article.summary.ilike(search_pattern, escape="\\"),
                                Article.content.ilike(search_pattern, escape="\\"),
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
            .where(
                Bookmark.user_id == user.id,
                Article.type.in_(PUBLIC_ARTICLE_TYPES),
            )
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
        self,
        info: Info[GraphQLContext, None],
        article_id: int,
        body: str,
        parent_id: int | None = None,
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

        if parent_id is not None:
            target = db.get(Comment, parent_id, with_for_update=True)
            if target is None or target.article_id != article_id:
                raise GraphQLError("Komentar yang dibalas tidak ditemukan.")
            # Replies to replies stay under the same top-level comment.
            if target.parent_id is not None:
                parent_id = target.parent_id
                clean_body = f"@{target.user.username} {clean_body}"

        comment = Comment(
            parent_id=parent_id,
            article_id=article_id,
            user_id=user.id,
            body=clean_body,
        )
        db.add(comment)
        try:
            db.commit()
        except IntegrityError:
            db.rollback()
            raise GraphQLError("Komentar gagal dikirim. Muat ulang percakapan.") from None
        db.refresh(comment)
        return _comment_type(comment)

    @strawberry.mutation
    def delete_comment(
        self, info: Info[GraphQLContext, None], comment_id: int
    ) -> bool:
        db = info.context.db
        user = info.context.user
        if user is None:
            raise GraphQLError("Login diperlukan untuk menghapus komentar.")

        comment = db.get(Comment, comment_id)
        if comment is None:
            raise GraphQLError("Komentar tidak ditemukan.")
        if comment.user_id != user.id:
            raise GraphQLError("Kamu hanya dapat menghapus komentar milikmu.")

        db.delete(comment)
        db.commit()
        return True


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
