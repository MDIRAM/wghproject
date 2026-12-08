# WGH Entertainment Backend

Backend editorial game berbasis FastAPI, Strawberry GraphQL, MariaDB,
SQLAlchemy, dan Qdrant.

## Menjalankan

1. Pastikan Docker dan Docker Compose tersedia.
2. Tinjau `.env`; sebelum deployment, ganti `SECRET_KEY`, kredensial MariaDB,
   dan kredensial admin.
3. Jalankan:

   ```bash
   docker compose up --build -d
   ```

4. GraphQL/GraphiQL tersedia di `http://localhost:8000/graphql`, REST API di
`/api/v1`, dokumentasi Swagger di `/docs`, dan panel SQLAdmin di `/admin`.

Saat pertama berjalan, backend membuat user demo `loki` dengan password
`password123` dan enam artikel sampel (Guide dan Review). Untuk akses panel
admin lokal, kredensial awal adalah `admin` / `adminpassword`; ganti sebelum
deployment. Panel SQLAdmin mendukung CRUD User, Article, Bookmark, dan Comment.
Perubahan artikel melalui panel akan memperbarui indeks Qdrant.

## Endpoint dan operasi utama

- `POST /api/v1/auth/login` — login username/password.
- `POST /api/v1/auth/demo-login` — login user demo Loki.
- `POST /api/v1/upload` — upload cover terautentikasi; file tersedia di `/uploads/...`.
- `POST /graphql` — query `articles(type, search)`, `article(id)`, `myBookmarks`;
  mutation `toggleBookmark(articleId)` dan `addComment(articleId, body)`.
- Query pencarian menggunakan Qdrant secara semantik dan fallback ke SQL `LIKE`
  jika indeks kosong atau tidak menghasilkan artikel.

Perangkat Android Emulator memakai host backend `10.0.2.2`; Web dan desktop
memakai `127.0.0.1`. Sesuaikan `lib/core/api_config.dart` untuk perangkat fisik.
