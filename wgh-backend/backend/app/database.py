import logging
import os
import time
from collections.abc import Generator

from sqlalchemy import create_engine, inspect
from sqlalchemy.exc import OperationalError
from sqlalchemy.orm import DeclarativeBase, Session, sessionmaker

logger = logging.getLogger(__name__)

DATABASE_URL = os.getenv(
    "DATABASE_URL",
    "mysql+pymysql://wgh_user:wgh_password@localhost:3306/db_wgh",
)

engine = create_engine(
    DATABASE_URL,
    pool_pre_ping=True,
    pool_recycle=1800,
)
SessionLocal = sessionmaker(bind=engine, autoflush=False, expire_on_commit=False)


class Base(DeclarativeBase):
    pass


def init_database(max_attempts: int = 30, retry_delay: float = 2.0) -> None:
    for attempt in range(1, max_attempts + 1):
        try:
            with engine.connect():
                pass
            _migrate_legacy_schema()
            Base.metadata.create_all(bind=engine)
            logger.info("MariaDB connection is ready and tables are initialized.")
            return
        except OperationalError:
            if attempt == max_attempts:
                logger.exception("Could not connect to MariaDB after %s attempts.", attempt)
                raise
            logger.warning(
                "MariaDB is not ready (attempt %s/%s); retrying in %.1f seconds.",
                attempt,
                max_attempts,
                retry_delay,
            )
            time.sleep(retry_delay)


def _migrate_legacy_schema() -> None:
    if engine.dialect.name != "mysql":
        return
    inspector = inspect(engine)
    tables = set(inspector.get_table_names())
    with engine.begin() as connection:
        if "users" in tables:
            columns = {
                column["name"] for column in inspector.get_columns("users")
            }
            if "name" in columns and "username" not in columns:
                connection.exec_driver_sql(
                    "ALTER TABLE users CHANGE COLUMN name username VARCHAR(100) NOT NULL"
                )
                connection.exec_driver_sql(
                    "UPDATE users SET username = CONCAT(LEFT(LOWER(SUBSTRING_INDEX(email, '@', 1)), 60), '-', id)"
                )
                connection.exec_driver_sql(
                    "ALTER TABLE users MODIFY COLUMN username VARCHAR(80) NOT NULL"
                )
                columns.remove("name")
                columns.add("username")
            if "display_name" not in columns:
                connection.exec_driver_sql("ALTER TABLE users ADD COLUMN display_name VARCHAR(80) NULL")
            if "custom_avatar" not in columns:
                connection.exec_driver_sql("ALTER TABLE users ADD COLUMN custom_avatar VARCHAR(500) NULL")
            if "hashed_password" not in columns:
                connection.exec_driver_sql(
                    "ALTER TABLE users ADD COLUMN hashed_password VARCHAR(256) NOT NULL DEFAULT ''"
                )
            if "google_sub" not in columns:
                connection.exec_driver_sql(
                    "ALTER TABLE users ADD COLUMN google_sub VARCHAR(255) NULL"
                )
                connection.exec_driver_sql(
                    "ALTER TABLE users ADD CONSTRAINT uq_users_google_sub UNIQUE (google_sub)"
                )
            if "auth_provider" in columns:
                connection.exec_driver_sql(
                    "ALTER TABLE users MODIFY COLUMN auth_provider VARCHAR(50) NULL"
                )
            if "is_admin" in columns:
                connection.exec_driver_sql(
                    "ALTER TABLE users MODIFY COLUMN is_admin TINYINT(1) NULL"
                )
            if "username" in columns:
                connection.exec_driver_sql(
                    "UPDATE users SET username = CONCAT('user-', id) WHERE username IS NULL OR username = ''"
                )
                connection.exec_driver_sql(
                    "UPDATE users SET username = 'loki' WHERE email = 'loki@example.com'"
                )
                indexes = {
                    index["name"] for index in inspector.get_indexes("users")
                }
                if "uq_users_username" not in indexes:
                    connection.exec_driver_sql(
                        "ALTER TABLE users ADD CONSTRAINT uq_users_username UNIQUE (username)"
                    )

        if "comments" in tables:
            columns = {column["name"] for column in inspector.get_columns("comments")}
            if "parent_id" not in columns:
                connection.exec_driver_sql(
                    "ALTER TABLE comments ADD COLUMN parent_id INT NULL, "
                    "ADD INDEX ix_comments_parent_id (parent_id), "
                    "ADD CONSTRAINT fk_comments_parent FOREIGN KEY (parent_id) "
                    "REFERENCES comments(id) ON DELETE SET NULL"
                )

        if "articles" in tables:
            columns = {
                column["name"] for column in inspector.get_columns("articles")
            }
            if "section" not in columns:
                connection.exec_driver_sql(
                    "ALTER TABLE articles ADD COLUMN section VARCHAR(20) NOT NULL DEFAULT 'games'"
                )
            if "cover_image" in columns and "cover_image_url" not in columns:
                connection.exec_driver_sql(
                    "ALTER TABLE articles CHANGE COLUMN cover_image cover_image_url VARCHAR(500) NOT NULL"
                )
                columns.remove("cover_image")
                columns.add("cover_image_url")
            if "callout_text" in columns and "callout_tip" not in columns:
                connection.exec_driver_sql(
                    "ALTER TABLE articles CHANGE COLUMN callout_text callout_tip TEXT NULL"
                )
                columns.remove("callout_text")
                columns.add("callout_tip")
            if "slug" not in columns:
                connection.exec_driver_sql(
                    "ALTER TABLE articles ADD COLUMN slug VARCHAR(255) NOT NULL DEFAULT ''"
                )
                connection.exec_driver_sql(
                    "UPDATE articles SET slug = CONCAT(LOWER(REPLACE(title, ' ', '-')), '-', id) WHERE slug = ''"
                )
                connection.exec_driver_sql(
                    "ALTER TABLE articles ADD CONSTRAINT uq_articles_slug UNIQUE (slug)"
                )
            if "summary" not in columns:
                connection.exec_driver_sql(
                    "ALTER TABLE articles ADD COLUMN summary TEXT NOT NULL DEFAULT ''"
                )
                if "subtitle" in columns:
                    connection.exec_driver_sql(
                        "UPDATE articles SET summary = COALESCE(subtitle, '')"
                    )
            if "verdict" not in columns:
                connection.exec_driver_sql(
                    "ALTER TABLE articles ADD COLUMN verdict TEXT NULL"
                )
                if {"verdict_label", "verdict_summary"}.issubset(columns):
                    connection.exec_driver_sql(
                        "UPDATE articles SET verdict = CONCAT_WS(' — ', verdict_label, verdict_summary)"
                    )
            if "category_label" in columns:
                connection.exec_driver_sql(
                    "ALTER TABLE articles MODIFY COLUMN category_label VARCHAR(50) NULL"
                )
            if "author_name" in columns:
                connection.exec_driver_sql(
                    "ALTER TABLE articles MODIFY COLUMN author_name VARCHAR(100) NULL"
                )
            if "review_score" in columns:
                connection.exec_driver_sql(
                    "ALTER TABLE articles MODIFY COLUMN review_score FLOAT NULL"
                )
            if "updated_at" in columns:
                connection.exec_driver_sql(
                    "ALTER TABLE articles MODIFY COLUMN updated_at DATETIME NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP"
                )


def get_db() -> Generator[Session, None, None]:
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
