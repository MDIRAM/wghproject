import logging
import os
import time
from collections.abc import Generator

from sqlalchemy import create_engine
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


def get_db() -> Generator[Session, None, None]:
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
