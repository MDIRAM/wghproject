import base64
from io import BytesIO
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest import TestCase
from unittest.mock import patch

from PIL import Image
from sqlalchemy import create_engine
from sqlalchemy.orm import Session

from app.database import Base
from app.graphql_api import GraphQLContext, schema
from app.main import _get_or_create_google_user, _auth_response
from app.moderation import censor


class ProfileTests(TestCase):
    def setUp(self):
        engine = create_engine("sqlite:///:memory:")
        self.addCleanup(engine.dispose)
        Base.metadata.create_all(engine)
        self.db = Session(engine)
        self.addCleanup(self.db.close)
        self.claims = dict(sub="123", name="Raka", email="r@example.com", picture="https://example.com/photo")
        self.user = _get_or_create_google_user(self.db, self.claims)

    def edit(self, name, photo=None, reset=False, guest=False):
        return schema.execute_sync(
            """
            mutation Save($name: String!, $photo: String, $reset: Boolean!) {
              updateProfile(name: $name, photo: $photo, reset: $reset) {
                id username avatarUrl
              }
            }
            """,
            variable_values=dict(name=name, photo=photo, reset=reset),
            context_value=GraphQLContext(db=self.db, user=None if guest else self.user),
        )

    def test_profile_survives_google_login_and_reset_uses_latest_google_photo(self):
        data = BytesIO()
        Image.new("RGB", (32, 32)).save(data, "PNG")
        with TemporaryDirectory() as directory, patch("app.profile.UPLOAD_DIR", Path(directory)):
            result = self.edit("Dian", base64.b64encode(data.getvalue()).decode())
            self.assertIsNone(result.errors)
            avatar = result.data["updateProfile"]["avatarUrl"]
            self.assertTrue((Path(directory) / Path(avatar).name).exists())
            self.claims["picture"] = "https://example.com/updated"
            user = _get_or_create_google_user(self.db, self.claims)
            profile = _auth_response(user).user
            self.assertEqual((profile.username, profile.avatar_url), ("Dian", avatar))
            reset = self.edit("Dian", reset=True)
            self.assertEqual(reset.data["updateProfile"]["avatarUrl"], self.claims["picture"])
            self.assertFalse(list(Path(directory).iterdir()))

    def test_invalid_changes_leave_original_profile(self):
        self.assertTrue(self.edit("Rudi", guest=True).errors)
        self.assertTrue(self.edit("Rudi", "bm90IGFuIGltYWdl").errors)
        self.assertTrue(self.edit("FUCK").errors)
        self.assertEqual(self.user.public_name, "Raka")

    def test_filter_preserves_normal_words_and_punctuation(self):
        self.assertEqual(censor("K0NT0L, f.u.c.k!"), "****, ****!")
        self.assertEqual(censor("Anggota Scunthorpe"), "Anggota Scunthorpe")
