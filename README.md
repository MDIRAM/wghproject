# WGH Entertainment

## Menjalankan aplikasi

1. Jalankan backend dari `wgh-backend/` sesuai petunjuk di [README backend](./wgh-backend/README.md).
2. Jalankan `flutter pub get`.
3. Jalankan aplikasi dengan `flutter run`.

URL API diatur di `lib/core/api_config.dart`: Android Emulator memakai
`http://10.0.2.2:8000/api/v1`; Web dan desktop memakai
`http://localhost:8000/api/v1`. Untuk perangkat fisik, sesuaikan alamat host
agar menunjuk ke mesin backend.

Login demo menggunakan akun Loki dari backend. Google Sign-In membutuhkan
OAuth client yang dikonfigurasi untuk platform aplikasi dan `GOOGLE_CLIENT_ID`
yang cocok di backend. Tanpa konfigurasi tersebut, login demo tetap tersedia.
