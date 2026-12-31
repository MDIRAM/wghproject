import unittest
from datetime import datetime, timedelta, timezone
from unittest.mock import patch

from fastapi import HTTPException
from fastapi.testclient import TestClient
from jose import jwt
from sqlalchemy import create_engine, select
from sqlalchemy.orm import Session

from app import auth
from app import main
from app.database import Base
from app.main import _get_or_create_google_user
from app.models import User


class GoogleAuthTests(unittest.TestCase):
    def setUp(self) -> None:
        self.engine = create_engine("sqlite:///:memory:")
        Base.metadata.create_all(self.engine)
        self.db = Session(self.engine)

    def tearDown(self) -> None:
        self.db.close()
        self.engine.dispose()

    def test_flutter_can_fetch_google_server_client_id_from_backend(self) -> None:
        with patch.object(main, "GOOGLE_CLIENT_ID", "web-client-id"):
            response = TestClient(main.app).get("/api/v1/auth/google-config")

        self.assertEqual(response.status_code, 200)
        self.assertEqual(
            response.json(),
            {"server_client_id": "web-client-id"},
        )

    def test_google_config_endpoint_reports_missing_server_configuration(self) -> None:
        with patch.object(main, "GOOGLE_CLIENT_ID", ""):
            response = TestClient(main.app).get("/api/v1/auth/google-config")

        self.assertEqual(response.status_code, 503)
        self.assertEqual(
            response.json()["detail"],
            "Google Sign-In belum dikonfigurasi di server.",
        )

    def test_google_token_verification_requires_configured_client(self) -> None:
        with patch.object(auth, "GOOGLE_CLIENT_ID", ""):
            with self.assertRaises(HTTPException) as raised:
                auth.verify_google_id_token("token")
        self.assertEqual(raised.exception.status_code, 503)

    def test_google_token_verification_enforces_verified_email(self) -> None:
        claims = {
            "sub": "google-user-1",
            "email": "player@example.com",
            "email_verified": False,
        }
        with (
            patch.object(auth, "GOOGLE_CLIENT_ID", "web-client-id"),
            patch.object(auth.id_token, "verify_oauth2_token", return_value=claims) as verify,
        ):
            with self.assertRaises(HTTPException) as raised:
                auth.verify_google_id_token("token")
        self.assertEqual(raised.exception.status_code, 401)
        self.assertEqual(verify.call_args.kwargs["audience"], "web-client-id")

    def test_google_user_is_created_and_reused_by_stable_subject(self) -> None:
        claims = {
            "sub": "google-user-1",
            "email": "Player@Example.com",
            "email_verified": True,
            "name": "Player",
        }
        user = _get_or_create_google_user(self.db, claims)
        repeated_user = _get_or_create_google_user(self.db, claims)

        self.assertEqual(user.id, repeated_user.id)
        self.assertEqual(user.google_sub, "google-user-1")
        self.assertEqual(user.email, "player@example.com")
        self.assertEqual(
            len(self.db.scalars(select(User)).all()),
            1,
        )

    def test_application_session_tokens_require_google_provider_claim(self) -> None:
        user = User(
            username="google-user",
            email="google-user@example.com",
            hashed_password="unused",
            google_sub="google-user-1",
        )
        self.db.add(user)
        self.db.commit()
        self.db.refresh(user)

        token = auth.create_access_token(user.id)
        claims = jwt.decode(token, auth.SECRET_KEY, algorithms=[auth.ALGORITHM])
        self.assertEqual(claims["auth_provider"], "google")
        self.assertEqual(auth._user_from_token(token, self.db).id, user.id)

        legacy_token = jwt.encode(
            {
                "sub": str(user.id),
                "exp": datetime.now(timezone.utc) + timedelta(hours=1),
            },
            auth.SECRET_KEY,
            algorithm=auth.ALGORITHM,
        )
        with self.assertRaises(HTTPException) as raised:
            auth._user_from_token(legacy_token, self.db)
        self.assertEqual(raised.exception.status_code, 401)

    def test_google_login_does_not_link_existing_email_automatically(self) -> None:
        self.db.add(
            User(
                username="existing",
                email="player@example.com",
                hashed_password="unused",
            )
        )
        self.db.commit()

        with self.assertRaises(HTTPException) as raised:
            _get_or_create_google_user(
                self.db,
                {
                    "sub": "google-user-1",
                    "email": "player@example.com",
                },
            )
        self.assertEqual(raised.exception.status_code, 409)
