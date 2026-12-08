# WGH Entertainment

## Menjalankan aplikasi

1. Jalankan backend dari `wgh-backend/` sesuai petunjuk di [README backend](./wgh-backend/README.md).
2. Jalankan `flutter pub get`.
3. Jalankan aplikasi dengan `flutter run`.

URL API diatur di `lib/core/api_config.dart`: Android Emulator memakai
`http://10.0.2.2:8000`; Web dan desktop memakai `http://127.0.0.1:8000`.
GraphQL menggunakan `/graphql`, sedangkan autentikasi dan upload menggunakan
`/api/v1`.

Pilih **Guest** untuk membaca artikel tanpa akun. Login demo menggunakan
username `loki` dan password `password123`; backend juga menyediakan form login
dengan username dan password.
