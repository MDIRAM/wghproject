import asyncio
import base64
import json
import mimetypes
import tempfile
from io import BytesIO
import unittest
from pathlib import Path

from fastapi.testclient import TestClient
from itsdangerous import TimestampSigner
from sqladmin.application import Admin
from starlette.datastructures import FormData, UploadFile

from app import uploads
from app.auth import SECRET_KEY, get_optional_user
from app.main import app
from app.models import Article


class AdminUploadAuthenticationTests(unittest.TestCase):
    def setUp(self) -> None:
        self.upload_dir = tempfile.TemporaryDirectory()
        self.original_upload_dir = uploads.UPLOAD_DIR
        uploads.UPLOAD_DIR = Path(self.upload_dir.name)
        app.dependency_overrides[get_optional_user] = lambda: None
        self.client = TestClient(app)

    def tearDown(self) -> None:
        self.client.close()
        app.dependency_overrides.pop(get_optional_user, None)
        uploads.UPLOAD_DIR = self.original_upload_dir
        self.upload_dir.cleanup()

    def test_upload_accepts_authenticated_admin_session(self) -> None:
        response = self.client.post(
            "/api/v1/upload",
            files={"file": ("cover.png", b"\x89PNG\r\n\x1a\nimage", "image/png")},
        )
        self.assertEqual(response.status_code, 401)

        session = base64.b64encode(
            json.dumps({"wgh_admin_authenticated": True}).encode("utf-8")
        )
        self.client.cookies.set(
            "session",
            TimestampSigner(SECRET_KEY).sign(session).decode("utf-8"),
        )

        response = self.client.post(
            "/api/v1/upload",
            files={"file": ("cover.png", b"\x89PNG\r\n\x1a\nimage", "image/png")},
        )

        self.assertEqual(response.status_code, 201)
        self.assertTrue(
            (Path(self.upload_dir.name) / response.json()["filename"]).is_file()
        )

    def test_webp_static_content_type_is_registered(self) -> None:
        self.assertEqual(mimetypes.guess_type("cover.webp")[0], "image/webp")

    def test_sqladmin_edit_accepts_an_empty_custom_cover_upload(self) -> None:
        class EmptyUploadRequest:
            async def form(self) -> FormData:
                upload = UploadFile(file=BytesIO(b""), filename="")
                return FormData([("cover_image_upload", upload)])

        form_data = asyncio.run(
            Admin._handle_form_data(
                object.__new__(Admin),
                EmptyUploadRequest(),
                Article(),
            )
        )

        self.assertIn("cover_image_upload", form_data)


if __name__ == "__main__":
    unittest.main()
