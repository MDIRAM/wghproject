# WGH Entertainment Backend

Backend editorial game berbasis FastAPI, MariaDB, SQLAlchemy, dan Qdrant.

## Menjalankan

1. Pastikan Docker dan Docker Compose tersedia.
2. Tinjau `.env`; untuk deployment, ganti `SECRET_KEY` dan kredensial admin, set `APP_ENV=production`, dan isi `GOOGLE_CLIENT_ID`.
3. Jalankan:

   ```bash
   docker compose up --build -d
   ```

4. API tersedia di `http://localhost:8000`, dokumentasi Swagger di `/docs`, dan panel SQLAdmin di `/admin`.

Untuk akses panel admin lokal, kredensial awal adalah `admin` / `adminpassword`. Ganti sebelum deployment. API pembuatan/perubahan artikel dan upload cover memerlukan user dengan `is_admin=true`; administrator dapat memberi hak tersebut pada akun Loki dari panel `/admin`.

Ketika `GOOGLE_CLIENT_ID` kosong dalam `APP_ENV=development`, endpoint Google login menerima token pengembangan dengan format `dev:nama@example.com`. Format ini hanya untuk pengembangan lokal.

## Endpoint utama

- `POST /api/v1/auth/demo` — login Loki (`loki@example.com`).
- `POST /api/v1/auth/google` — verifikasi Google ID token.
- `GET /api/v1/articles` — daftar artikel; filter `type` dan pencarian `search`.
- `GET /api/v1/articles/{article_id}` — detail artikel dan navigasi artikel berikutnya.
- `POST /api/v1/articles` dan `PUT /api/v1/articles/{article_id}` — kelola artikel sebagai admin.
- `GET /api/v1/me/bookmarks` dan `POST /api/v1/articles/{article_id}/bookmark` — bookmark.
- `GET` / `POST /api/v1/articles/{article_id}/comments` — baca atau tambahkan komentar.
- `POST /api/v1/admin/uploads` — upload cover sebagai admin; file tersedia di `/uploads/...`.
