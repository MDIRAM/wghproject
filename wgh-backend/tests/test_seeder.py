import asyncio
import unittest
from unittest.mock import patch

from sqlalchemy import create_engine, func, select
from sqlalchemy.orm import Session

from app.database import Base
from app.main import app, lifespan
from app.models import Article
from app.seeder import SAMPLE_ARTICLES, seed_database


class ArticleSeederTests(unittest.TestCase):
    def setUp(self) -> None:
        self.engine = create_engine("sqlite:///:memory:")
        Base.metadata.create_all(self.engine)
        self.db = Session(self.engine)

    def tearDown(self) -> None:
        self.db.close()
        self.engine.dispose()

    @staticmethod
    def _article(*, slug: str, title: str) -> Article:
        return Article(
            title=title,
            slug=slug,
            type="news",
            section="games",
            game_title="Custom game",
            summary="Custom summary",
            content="Custom content",
            cover_image_url="/uploads/custom.webp",
        )

    def test_seed_does_not_overwrite_existing_article(self) -> None:
        existing = self._article(
            slug=SAMPLE_ARTICLES[0]["slug"],
            title="Artikel buatan pengguna",
        )
        self.db.add(existing)
        self.db.commit()

        seed_database(self.db)
        self.db.refresh(existing)

        self.assertEqual(existing.title, "Artikel buatan pengguna")
        self.assertEqual(
            self.db.scalar(select(func.count()).select_from(Article)),
            1,
        )

    def test_seed_does_not_restore_deleted_sample_articles(self) -> None:
        seed_database(self.db)
        deleted_slug = SAMPLE_ARTICLES[0]["slug"]
        deleted = self.db.scalar(
            select(Article).where(Article.slug == deleted_slug)
        )
        self.assertIsNotNone(deleted)
        self.db.delete(deleted)
        self.db.commit()

        seed_database(self.db)

        self.assertIsNone(
            self.db.scalar(select(Article.id).where(Article.slug == deleted_slug))
        )
        self.assertEqual(
            self.db.scalar(select(func.count()).select_from(Article)),
            len(SAMPLE_ARTICLES) - 1,
        )

    def test_application_startup_does_not_run_article_seeder(self) -> None:
        class ScalarResult:
            @staticmethod
            def all() -> list[Article]:
                return []

        class EmptySession:
            def __enter__(self):
                return self

            def __exit__(self, *_args):
                return False

            @staticmethod
            def scalars(_statement):
                return ScalarResult()

        async def start_and_stop() -> None:
            async with lifespan(app):
                pass

        with (
            patch("app.main.init_database"),
            patch("app.main.init_vector_store"),
            patch("app.main.SessionLocal", return_value=EmptySession()),
            patch("app.main.sync_article"),
            patch("app.main.seed_database", create=True) as seed,
        ):
            asyncio.run(start_and_stop())

        seed.assert_not_called()


if __name__ == "__main__":
    unittest.main()
