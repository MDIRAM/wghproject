import logging
import os
import time

import httpx
from fastembed import TextEmbedding
from qdrant_client import QdrantClient
from qdrant_client.http.models import Distance, PointStruct, VectorParams

from app.models import Article

logger = logging.getLogger(__name__)

COLLECTION_NAME = "wgh_articles"
MODEL_NAME = "BAAI/bge-small-en-v1.5"
QDRANT_URL = os.getenv("QDRANT_URL", "http://localhost:6333")

_client: QdrantClient | None = None
_embedder: TextEmbedding | None = None


def init_vector_store(max_attempts: int = 30, retry_delay: float = 2.0) -> None:
    global _client, _embedder

    _client = QdrantClient(url=QDRANT_URL, timeout=10)
    for attempt in range(1, max_attempts + 1):
        try:
            _client.get_collections()
            break
        except httpx.TransportError:
            if attempt == max_attempts:
                logger.exception("Could not connect to Qdrant after %s attempts.", attempt)
                raise
            logger.warning(
                "Qdrant is not ready (attempt %s/%s); retrying in %.1f seconds.",
                attempt,
                max_attempts,
                retry_delay,
            )
            time.sleep(retry_delay)

    _embedder = TextEmbedding(model_name=MODEL_NAME)
    vector_size = len(next(_embedder.embed(["passage: WGH vector initialization"])))
    if not _client.collection_exists(collection_name=COLLECTION_NAME):
        _client.create_collection(
            collection_name=COLLECTION_NAME,
            vectors_config=VectorParams(size=vector_size, distance=Distance.COSINE),
        )
    logger.info(
        "Qdrant collection '%s' is ready with embedding model %s.",
        COLLECTION_NAME,
        MODEL_NAME,
    )


def _services() -> tuple[QdrantClient, TextEmbedding]:
    if _client is None or _embedder is None:
        raise RuntimeError("Vector service has not been initialized.")
    return _client, _embedder


def article_embedding_text(article: Article) -> str:
    parts = [
        article.section,
        article.game_title,
        article.type,
        article.title,
        article.summary or "",
        article.callout_tip or "",
        article.content,
        article.verdict or "",
    ]
    return "passage: " + "\n".join(part for part in parts if part)


def sync_article(article: Article) -> None:
    client, embedder = _services()
    vector = next(embedder.embed([article_embedding_text(article)]))
    client.upsert(
        collection_name=COLLECTION_NAME,
        points=[
            PointStruct(
                id=article.id,
                vector=vector.tolist(),
                payload={
                    "article_id": article.id,
                    "type": article.type,
                    "section": article.section,
                    "game_title": article.game_title,
                    "title": article.title,
                    "slug": article.slug,
                },
            )
        ],
        wait=True,
    )


def delete_article_vector(article_id: int) -> None:
    client, _ = _services()
    client.delete(
        collection_name=COLLECTION_NAME,
        points_selector=[article_id],
        wait=True,
    )


def search_article_ids(query: str, limit: int = 100) -> list[int]:
    client, embedder = _services()
    vector = next(embedder.embed(["query: " + query]))
    result = client.query_points(
        collection_name=COLLECTION_NAME,
        query=vector.tolist(),
        limit=limit,
        with_payload=True,
    )
    article_ids: list[int] = []
    for point in result.points:
        payload_id = (point.payload or {}).get("article_id", point.id)
        try:
            article_ids.append(int(payload_id))
        except (TypeError, ValueError):
            logger.warning("Ignoring Qdrant point with invalid article id: %r", payload_id)
    return article_ids
