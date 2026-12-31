import unittest
from unittest.mock import patch

from sqlalchemy import create_engine
from sqlalchemy.orm import Session

from app.database import Base
from app.graphql_api import GraphQLContext, schema
from app.models import Article


class ArticleSectionFilterTests(unittest.TestCase):
    def setUp(self) -> None:
        self.engine = create_engine("sqlite:///:memory:")
        Base.metadata.create_all(self.engine)
        self.db = Session(self.engine)
        self.db.add_all(
            [
                self._article(1, "games", "news"),
                self._article(2, "games", "review"),
                self._article(3, "movies", "news"),
                self._article(4, "movies", "review"),
                self._article(5, "games", "guide"),
            ]
        )
        self.db.commit()

    def tearDown(self) -> None:
        self.db.close()
        self.engine.dispose()

    @staticmethod
    def _article(
        article_id: int,
        section: str,
        kind: str,
        *,
        game_title: str = "Sample title",
        title: str | None = None,
        summary: str = "",
        content: str = "Article content",
    ) -> Article:
        return Article(
            id=article_id,
            title=title or f"Article {article_id}",
            slug=f"article-{article_id}",
            type=kind,
            section=section,
            game_title=game_title,
            summary=summary,
            content=content,
            cover_image_url="/cover.jpg",
        )

    def _query_ids(self, feed: str, search: str | None = None) -> list[int]:
        result = schema.execute_sync(
            """
            query Articles($feed: String, $search: String) {
              articles(type: $feed, search: $search) { id section type }
            }
            """,
            variable_values={"feed": feed, "search": search},
            context_value=GraphQLContext(db=self.db, user=None),
        )
        self.assertIsNone(result.errors)
        return [article["id"] for article in result.data["articles"]]

    def test_games_and_game_reviews_are_separate(self) -> None:
        self.assertEqual(self._query_ids("games"), [1])
        self.assertEqual(self._query_ids("game_reviews"), [2])

    def test_movies_contains_movie_news_and_reviews_only(self) -> None:
        self.assertCountEqual(self._query_ids("movies"), [3, 4])

    def test_search_prefers_text_matches_and_includes_movies(self) -> None:
        self.db.add_all(
            [
                self._article(
                    6,
                    "games",
                    "news",
                    game_title="Silver Palace",
                    title="Silver Palace Global Release",
                ),
                self._article(
                    7,
                    "games",
                    "review",
                    game_title="Silva Boy",
                    title="Silva Boy Review",
                ),
                self._article(
                    8,
                    "games",
                    "review",
                    game_title="Sekiro",
                    title="Sekiro Review",
                    summary="A story that mentions Silver Palace",
                ),
                self._article(
                    9,
                    "movies",
                    "review",
                    game_title="The Godfather",
                    title="The Godfather Review",
                ),
                self._article(
                    10,
                    "games",
                    "news",
                    game_title="Elden Ring",
                    title="Elden Ring News",
                    summary="Explore an open world",
                ),
            ]
        )
        self.db.commit()

        with patch(
            "app.graphql_api.search_article_ids",
            return_value=[8],
            create=True,
        ):
            self.assertCountEqual(self._query_ids("latest", "sil"), [6, 7])
            self.assertEqual(self._query_ids("latest", "silver palace"), [6])
            self.assertEqual(self._query_ids("latest", "godfa"), [9])
            self.assertEqual(self._query_ids("latest", "open world"), [])

    def test_short_search_requires_a_word_prefix_in_the_game_or_movie_name(self) -> None:
        self.db.add_all([
            self._article(
                6, "movies", "review",
                game_title="Tenki no Ko (Weathering With You)",
                title="Review Tenki no Ko: Kisah Cinta dan Hujan",
                summary="Film dalam kategori drama",
            ),
            self._article(
                7, "games", "news",
                game_title="Stranger Than Heaven",
                title="Stranger Than Heaven: Game Baru yang Siap Bikin Kita Lupa Waktu",
                content="Sosok anggota baru",
            ),
        ])
        self.db.commit()

        for term in ("go", "ki", "ji", "zi", "bi", "re", "%_", ".*"):
            with self.subTest(term=term):
                self.assertEqual(self._query_ids("latest", term), [])
        self.assertEqual(self._query_ids("latest", " TE "), [6])
        self.assertEqual(self._query_ids("latest", "we"), [6])
        self.assertEqual(self._query_ids("latest", "he"), [7])
        self.assertEqual(self._query_ids("latest", "kisah"), [6])
        self.assertEqual(self._query_ids("latest", "bikin"), [7])
        self.assertEqual(self._query_ids("latest", "review"), [6])
        self.assertEqual(self._query_ids("latest", "ten"), [6])
        self.assertEqual(self._query_ids("latest", "str"), [7])

    def test_name_matches_rank_before_headlines(self) -> None:
        self.db.add_all([
            self._article(6, "games", "review", game_title="Elden Ring"),
            self._article(7, "movies", "news", title="Elden Ring Adaptation"),
        ])
        self.db.commit()
        self.assertEqual(self._query_ids("latest", "elden"), [6, 7])
        self.assertEqual(self._query_ids("movies", "elden"), [7])


if __name__ == "__main__":
    unittest.main()
