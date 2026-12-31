# WGH Entertainment — web dan API

## Struktur

- `frontend/` berisi landing page statis. `index.html` memakai CSS, JavaScript,
  font, dan gambar dari `landing/`.
- `backend/` berisi Dockerfile, dependensi Python, kode FastAPI di `app/`,
  template SQLAdmin di `app/templates/`, dan pengujian di `tests/`.
- `uploads/` menyimpan cover artikel. Salin dan cadangkan folder ini bersama
  data MariaDB saat pindah server.
- `docker-compose.yml` menjalankan API, MariaDB, dan Qdrant. Simpan pengaturan
  lokal di `.env` di samping file Compose.

## Pilihan deployment

Untuk satu VPS, jalankan Docker Compose dari folder `wgh-backend/` sesuai
langkah di bawah. FastAPI menyajikan landing page di `http://localhost:8000/`
dari folder frontend yang dipasang dalam mode baca saja.

Untuk hosting terpisah, gunakan isi `frontend/` sebagai root situs statis.
Uji dari folder itu dengan `python -m http.server 8080 --bind 127.0.0.1`.
Image API bisa dibangun dari `backend/` secara mandiri. Tanpa frontend,
route `/` mengembalikan informasi API dalam JSON. Tetap sediakan variabel
lingkungan, MariaDB, Qdrant, dan volume `/app/uploads` untuk API.

## Menjalankan

1. Pastikan Docker dan Docker Compose tersedia.
2. Tinjau `.env`; sebelum deployment, ganti `SECRET_KEY`, kredensial MariaDB,
   kredensial admin, dan isi `GOOGLE_CLIENT_ID` dengan Web OAuth Client ID.
3. Jalankan:

   ```bash
   docker compose up --build -d
   ```

4. GraphQL/GraphiQL tersedia di `http://localhost:8000/graphql`, REST API di
`/api/v1`, dokumentasi Swagger di `/docs`, dan panel SQLAdmin di `/admin`.

Backend tidak menambahkan artikel contoh secara otomatis saat startup, jadi
artikel yang dihapus tidak akan muncul kembali dan isi artikel yang ada tidak
ditimpa. Feed publik menyediakan tab Games (berita game), Game Reviews, dan
Movies (berita serta review film). Di panel admin, pilih `section` Games atau
Movies dan `type` News atau Review untuk konten baru; skor dan kesimpulan
review hanya diisi untuk artikel Review. Data walkthrough lama dengan `type`
`guide` tetap tersimpan, tetapi tidak ditawarkan sebagai jenis artikel baru.
Cover artikel baru di panel admin wajib dipilih melalui editor gambar. Editor
mendukung geser, zoom 30–200%, latar blur, dan pratinjau kartu; hasilnya
di-upload sebagai gambar 16:9 berukuran 1280×720. File sumber JPEG, PNG,
WebP, atau GIF dibatasi 10 MiB. Slug boleh dikosongkan agar dibuat otomatis
dari judul. Daftar Comments menampilkan nama member dan judul artikel.
Bookmarks juga menampilkan nama member serta judul artikel yang disimpan.
Untuk akses panel admin lokal, kredensial awal adalah `admin` /
`adminpassword`; ganti sebelum deployment. User dibuat melalui Google
Sign-In, bukan secara manual dari panel. Panel admin dapat mengelola artikel
serta memoderasi (melihat/menghapus) Comments dan Bookmarks. Perubahan artikel
melalui panel akan memperbarui indeks Qdrant.

Login pengguna hanya memakai Google. Buat OAuth client di Google Cloud:

1. Buat **Android OAuth client** dengan package name aplikasi dan SHA-1
   signing key. Untuk melihat debug SHA-1 di Windows dari root proyek:

   ```powershell
   Push-Location .\android
   .\gradlew.bat signingReport
   Pop-Location
   ```

   Gunakan SHA-1 pada varian `debug`.
2. Buat **Web application OAuth client**. Gunakan Client ID-nya sebagai
   `GOOGLE_CLIENT_ID` di `wgh-backend/.env`. Aplikasi Flutter mengambil ID
   yang sama dari endpoint publik `/api/v1/auth/google-config` saat pengguna
   memilih Google Sign-In; `GOOGLE_SERVER_CLIENT_ID` tetap tersedia sebagai
   opsi override untuk build khusus.
3. Jika consent screen masih berstatus Testing, tambahkan akun Google yang
   dipakai untuk demo sebagai test user.

Backend memverifikasi tanda tangan, audience, issuer, dan masa berlaku ID token
Google sebelum membuat atau mengembalikan akun WGH. Jika `GOOGLE_CLIENT_ID`
belum diisi, endpoint login mengembalikan error konfigurasi yang jelas.

## Endpoint dan operasi utama

- `POST /api/v1/auth/google` — tukar Google ID token terverifikasi dengan token
  sesi WGH.
- `GET /api/v1/auth/google-config` — menyediakan Web OAuth Client ID publik
  untuk menginisialisasi Google Sign-In pada aplikasi.
- `POST /api/v1/upload` — upload cover terautentikasi dengan token pengguna atau
  sesi SQLAdmin; file tersedia di `/uploads/...`. Editor cover admin menghasilkan
  gambar 16:9 berukuran 1280×720 sebelum upload.
- `POST /graphql` — query `articles(type, search)`, `article(id)`, `myBookmarks`;
  mutation `toggleBookmark(articleId)` dan `addComment(articleId, body)`.
- Filter `articles(type)` menerima `games`, `game_reviews`, dan `movies`;
  `latest` tetap didukung untuk menampilkan semua berita dan review publik.
- Pencarian mencocokkan teks pada judul dan nama game/film terlebih dahulu.
  Jika belum ada nama yang cocok, ringkasan dan isi artikel ikut dicari; hasil
  yang hanya mirip secara semantik tidak ditampilkan.

Perangkat Android Emulator memakai host backend `10.0.2.2`; Web dan desktop
memakai `127.0.0.1`. Sesuaikan `lib/core/api_config.dart` untuk perangkat fisik.
