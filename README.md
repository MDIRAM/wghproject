# WGH Entertainment

WGH Entertainment adalah aplikasi Android untuk membaca berita dan ulasan game serta film. Baca sebagai tamu atau masuk dengan Google untuk menyimpan artikel dan ikut berdiskusi.

[Buka halaman unduhan WGH Entertainment](https://wghcenter.site/)

## Fitur

- **Today** menampilkan berita dan ulasan terbaru dari kategori game dan film.
- **Games** menampilkan berita dan ulasan game. **Movies** menampilkan berita dan ulasan film.
- **Pencarian** mengutamakan nama game atau film dan juga mendukung pencarian berdasarkan judul artikel.
- **Bookmark dan komentar** tersedia setelah masuk dengan Google. Balasan komentar bisa dibuka di bawah komentar induknya.

## Menjalankan aplikasi di lokal

1. Jalankan backend dari `wgh-backend/` sesuai petunjuk di [README backend](./wgh-backend/README.md).
2. Dari folder utama proyek, jalankan `flutter pub get`.
3. Jalankan aplikasi dengan `flutter run`.

Android Emulator terhubung ke backend lokal melalui `http://10.0.2.2:8000`. Flutter Web dan desktop memakai `http://127.0.0.1:8000`. Konfigurasi ini ada di [api_config.dart](./lib/core/api_config.dart).

Jika Android Emulator di Windows tidak bisa menjangkau port Docker, gunakan
ADB reverse sebelum menjalankan aplikasi:

```powershell
adb reverse tcp:8000 tcp:8000
flutter run `
  --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

Untuk konfigurasi Google Sign-In, endpoint API, dan panduan deployment, lihat [README backend](./wgh-backend/README.md).
