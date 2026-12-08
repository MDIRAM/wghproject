from sqlalchemy import select
from sqlalchemy.orm import Session

from app.auth import hash_password
from app.models import Article, User

SAMPLE_ARTICLES = [
    {
        "slug": "elden-ring-limgrave-barat",
        "type": "guide",
        "game_title": "Elden Ring",
        "title": "Limgrave Barat: Awal Perjalanan",
        "summary": "Mulai perjalanan, aktifkan Site of Grace, dan siapkan perlengkapan awal.",
        "content": (
            "## Mulai dari Site of Grace\n"
            "Ikuti jalur dari First Step menuju Church of Elleh. Aktifkan Site of Grace "
            "di sepanjang jalan dan hindari Tree Sentinel sampai perlengkapanmu siap.\n\n"
            "## Siapkan perlengkapan\n"
            "Beli Crafting Kit dari Kale, kumpulkan material, dan tingkatkan senjata "
            "sebelum menjelajahi Stormhill."
        ),
        "cover_image_url": "https://images.unsplash.com/photo-1511512578047-dfb367046420",
        "callout_tip": "Jangan abaikan Church of Elleh: Merchant Kale menjual Crafting Kit.",
        "review_score": None,
        "verdict": None,
    },
    {
        "slug": "elden-ring-mistwood",
        "type": "guide",
        "game_title": "Elden Ring",
        "title": "Limgrave Timur: Mistwood dan Fort Haight",
        "summary": "Jelajahi Mistwood dan temukan jalur menuju Fort Haight.",
        "content": (
            "## Menuju Mistwood\n"
            "Ikuti jalan ke timur dari Limgrave dan aktifkan Site of Grace sebelum "
            "menjelajahi hutan.\n\n"
            "## Fort Haight\n"
            "Bersihkan halaman benteng dan periksa menara untuk menemukan item penting."
        ),
        "cover_image_url": "https://images.unsplash.com/photo-1518709268805-4e9042af9f23",
        "callout_tip": "Dengarkan suara di hutan sebelum mendekati area beruang.",
        "review_score": None,
        "verdict": None,
    },
    {
        "slug": "elden-ring-stormveil",
        "type": "guide",
        "game_title": "Elden Ring",
        "title": "Stormveil Castle: Margit dan Godrick",
        "summary": "Persiapkan diri menghadapi dua pertarungan utama di Stormveil Castle.",
        "content": (
            "## Persiapan\n"
            "Tingkatkan senjata dan Spirit Ash sebelum memasuki Stormveil.\n\n"
            "## Pertarungan boss\n"
            "Pelajari jeda serangan Margit, lalu manfaatkan celah untuk menyerang."
        ),
        "cover_image_url": "https://images.unsplash.com/photo-1542751371-adc38448a05e",
        "callout_tip": "Jelajahi area samping untuk menemukan upgrade sebelum boss.",
        "review_score": None,
        "verdict": None,
    },
    {
        "slug": "persona-3-reload-tartarus",
        "type": "guide",
        "game_title": "Persona 3 Reload",
        "title": "Panduan Awal Tartarus",
        "summary": "Atur stamina tim dan jelajahi blok awal Tartarus dengan efisien.",
        "content": (
            "## Sebelum masuk\n"
            "Periksa perlengkapan dan bawa item pemulihan yang cukup.\n\n"
            "## Eksplorasi\n"
            "Gunakan kelemahan musuh untuk menyelesaikan pertempuran lebih cepat."
        ),
        "cover_image_url": "https://images.unsplash.com/photo-1493711662062-fa541adb3fc8",
        "callout_tip": "Kembali ke lantai dasar jika anggota tim mulai kehabisan stamina.",
        "review_score": None,
        "verdict": None,
    },
    {
        "slug": "elden-ring-review",
        "type": "review",
        "game_title": "Elden Ring",
        "title": "Elden Ring: Dunia yang Menolak Ditaklukkan",
        "summary": "Petualangan dunia terbuka yang mendorong rasa ingin tahu dan keberanian.",
        "content": (
            "Elden Ring meramu pertarungan khas FromSoftware dengan dunia terbuka yang "
            "mendorong rasa ingin tahu. Setiap jalan menyimpan tantangan, cerita, atau "
            "perlengkapan yang membuat eksplorasi terasa berarti.\n\n"
            "Kesulitannya tidak selalu ramah, tetapi pilihan rute, build, dan bantuan "
            "yang tersedia memberi pemain cara untuk terus maju."
        ),
        "cover_image_url": "https://images.unsplash.com/photo-1542751371-adc38448a05e",
        "callout_tip": None,
        "review_score": 9.5,
        "verdict": (
            "MASTERPIECE — Dunia luas, pertarungan tajam, dan kebebasan bereksplorasi "
            "membuat Elden Ring menjadi RPG aksi yang sangat berkesan."
        ),
    },
    {
        "slug": "sekiro-review",
        "type": "review",
        "game_title": "Sekiro: Shadows Die Twice",
        "title": "Sekiro Review: Seni Menguasai Deflect",
        "summary": "Aksi yang presisi dengan pertarungan cepat dan fokus pada deflect.",
        "content": (
            "Sekiro membangun identitasnya dari duel yang menuntut ketepatan. Sistem "
            "posture membuat setiap benturan terasa menentukan.\n\n"
            "Dunia yang rapat dan gerakan grappling memberi ritme eksplorasi yang kuat, "
            "meski tingkat tantangannya tidak cocok untuk semua pemain."
        ),
        "cover_image_url": "https://images.unsplash.com/photo-1511512578047-dfb367046420",
        "callout_tip": None,
        "review_score": 9.0,
        "verdict": "EXCELLENT — Duel cepat dan desain pertarungan yang sangat memuaskan.",
    },
]


def seed_database(db: Session) -> None:
    demo_user = db.scalar(select(User).where(User.username == "loki"))
    if demo_user is None:
        db.add(
            User(
                username="loki",
                email="loki@example.com",
                hashed_password=hash_password("password123"),
            )
        )
    elif not demo_user.hashed_password:
        demo_user.hashed_password = hash_password("password123")

    articles_by_slug = {
        article.slug: article
        for article in db.scalars(select(Article)).all()
    }
    for data in SAMPLE_ARTICLES:
        article = articles_by_slug.get(data["slug"])
        if article is None:
            article = Article(**data, next_article_id=None)
            db.add(article)
            articles_by_slug[article.slug] = article
        else:
            for key, value in data.items():
                setattr(article, key, value)

    db.flush()
    first = articles_by_slug["elden-ring-limgrave-barat"]
    second = articles_by_slug["elden-ring-mistwood"]
    if first.next_article_id != second.id:
        first.next_article_id = second.id
    second.next_article_id = articles_by_slug["elden-ring-stormveil"].id
    db.commit()
