from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import Article, User
from app.vector_service import sync_article


def seed_database(db: Session) -> None:
    demo_user = db.scalar(select(User).where(User.email == "loki@example.com"))
    if demo_user is None:
        db.add(
            User(
                name="Loki",
                email="loki@example.com",
                auth_provider="demo",
                is_admin=False,
            )
        )

    guide = db.scalar(
        select(Article).where(
            Article.type == "guide",
            Article.title == "Limgrave Barat: Awal Perjalanan",
        )
    )
    review = db.scalar(
        select(Article).where(
            Article.type == "review",
            Article.title == "Elden Ring: Dunia yang Menolak Ditaklukkan",
        )
    )

    if guide is None:
        guide = Article(
            type="guide",
            game_title="ELDEN RING",
            category_label="BAB 1",
            title="Limgrave Barat: Awal Perjalanan",
            subtitle="Panduan aman untuk memulai perjalanan di Lands Between.",
            cover_image="https://images.unsplash.com/photo-1511512578047-dfb367046420",
            author_name="WGH",
            callout_text="Jangan abaikan Church of Elleh. Merchant Kale menjual Crafting Kit untuk membuka fitur crafting.",
            content=(
                "## Mulai dari Site of Grace\n"
                "Ikuti jalur dari First Step menuju Church of Elleh, lalu aktifkan Site of Grace "
                "di sepanjang jalan. Hindari Tree Sentinel sampai karakter dan perlengkapanmu "
                "lebih siap.\n\n"
                "## Siapkan perlengkapan\n"
                "Beli Crafting Kit dari Kale, kumpulkan material di sekitar Limgrave, dan "
                "tingkatkan senjata pilihanmu sebelum menjelajahi Stormhill."
            ),
        )
        db.add(guide)

    if review is None:
        review = Article(
            type="review",
            game_title="ELDEN RING",
            category_label="REVIEW",
            title="Elden Ring: Dunia yang Menolak Ditaklukkan",
            subtitle="Petualangan FromSoftware yang memberi ruang untuk gagal dan kembali.",
            cover_image="https://images.unsplash.com/photo-1542751371-adc38448a05e",
            author_name="WGH",
            content=(
                "Elden Ring meramu pertarungan khas FromSoftware dengan dunia terbuka yang "
                "mendorong rasa ingin tahu. Setiap jalan menyimpan tantangan, cerita, atau "
                "perlengkapan yang membuat eksplorasi terasa berarti.\n\n"
                "Kesulitannya tidak selalu ramah, tetapi pilihan rute, build, dan bantuan "
                "yang tersedia memberi pemain cara untuk terus maju."
            ),
            review_score=10,
            verdict_label="MASTERPIECE",
            verdict_summary=(
                "Dunia yang luas, pertarungan yang tajam, dan kebebasan bereksplorasi "
                "membuat Elden Ring menjadi salah satu RPG aksi paling berkesan."
            ),
            platform_tag="PC · PS5 · XBOX",
        )
        db.add(review)

    db.flush()
    if guide.next_article_id != review.id:
        guide.next_article_id = review.id
    db.commit()
    db.refresh(guide)
    db.refresh(review)

    sync_article(guide)
    sync_article(review)
