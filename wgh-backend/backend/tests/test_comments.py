import unittest

from sqlalchemy import create_engine
from sqlalchemy.orm import Session

from app.database import Base
from app.graphql_api import GraphQLContext, schema
from app.models import Article, Comment, User


class CommentDeletionTests(unittest.TestCase):
    def setUp(self) -> None:
        self.engine = create_engine("sqlite:///:memory:")
        Base.metadata.create_all(self.engine)
        self.db = Session(self.engine)
        self.owner = User(
            username="comment-owner",
            email="owner@example.com",
            hashed_password="unused",
        )
        self.other_user = User(
            username="other-user",
            email="other@example.com",
            hashed_password="unused",
        )
        article = Article(
            title="Sample article",
            slug="sample-article",
            type="news",
            section="games",
            game_title="Sample game",
            summary="",
            content="Article content",
            cover_image_url="/cover.jpg",
        )
        self.db.add_all([self.owner, self.other_user, article])
        self.db.commit()
        self.comment = Comment(
            article_id=article.id,
            user_id=self.owner.id,
            body="A comment",
        )
        self.db.add(self.comment)
        self.db.commit()

    def tearDown(self) -> None:
        self.db.close()
        self.engine.dispose()

    def _delete(self, user: User | None):
        return schema.execute_sync(
            """
            mutation DeleteComment($commentId: Int!) {
              deleteComment(commentId: $commentId)
            }
            """,
            variable_values={"commentId": self.comment.id},
            context_value=GraphQLContext(db=self.db, user=user),
        )

    def _reply(self, target_id, body="Setuju"):
        return schema.execute_sync(
            """
            mutation Reply($article: Int!, $parent: Int, $body: String!) {
              addComment(articleId: $article, parentId: $parent, body: $body) {
                id parentId body
              }
            }
            """,
            variable_values={"article": self.comment.article_id, "parent": target_id, "body": body},
            context_value=GraphQLContext(db=self.db, user=self.other_user),
        )

    def test_censor_before_saving_comments_and_replies(self):
        for parent in (None, self.comment.id):
            posted = self._reply(parent, "Film ini f.u.c.k!").data["addComment"]
            self.assertEqual(posted["body"], "Film ini ****!")
            self.assertEqual(self.db.get(Comment, posted["id"]).body, posted["body"])

    def test_nested_reply_stays_in_original_thread(self):
        first = self._reply(self.comment.id).data["addComment"]
        self.assertEqual(first["parentId"], self.comment.id)
        nested = self._reply(first["id"]).data["addComment"]
        self.assertEqual(nested["parentId"], self.comment.id)
        self.assertEqual(nested["body"], "@other-user Setuju")

    def test_missing_parent_does_not_create_a_top_level_comment(self):
        self.assertTrue(self._reply(999).errors)
        self.assertEqual(self.db.query(Comment).count(), 1)

    def test_owner_can_delete_their_comment(self) -> None:
        result = self._delete(self.owner)

        self.assertIsNone(result.errors)
        self.assertTrue(result.data["deleteComment"])
        self.assertIsNone(self.db.get(Comment, self.comment.id))

    def test_other_user_cannot_delete_comment(self) -> None:
        result = self._delete(self.other_user)

        self.assertEqual(
            str(result.errors[0].original_error),
            "Kamu hanya dapat menghapus komentar milikmu.",
        )
        self.assertIsNotNone(self.db.get(Comment, self.comment.id))

    def test_login_is_required_to_delete_comment(self) -> None:
        result = self._delete(None)

        self.assertEqual(
            str(result.errors[0].original_error),
            "Login diperlukan untuk menghapus komentar.",
        )
        self.assertIsNotNone(self.db.get(Comment, self.comment.id))


if __name__ == "__main__":
    unittest.main()
