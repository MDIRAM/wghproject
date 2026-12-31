# WGH Entertainment

## Menjalankan aplikasi

1. Jalankan backend dari `wgh-backend/` sesuai petunjuk di [README backend](./wgh-backend/README.md).
2. Jalankan `flutter pub get`.
3. Jalankan aplikasi dengan `flutter run`.

URL API diatur di `lib/core/api_config.dart`: Android Emulator memakai
`http://10.0.2.2:8000`; Web dan desktop memakai `http://127.0.0.1:8000`.
GraphQL menggunakan `/graphql`, sedangkan autentikasi dan upload menggunakan
`/api/v1`.

Jika Android Emulator di Windows tidak bisa menjangkau port Docker, gunakan
ADB reverse sebelum menjalankan aplikasi:

```powershell
adb reverse tcp:8000 tcp:8000
flutter run `
  --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

Google Sign-In mengambil Web OAuth Client ID dari backend melalui
`GET /api/v1/auth/google-config`, jadi `flutter run` biasa tidak memerlukan
`--dart-define` tambahan. Backend harus memiliki `GOOGLE_CLIENT_ID` di
`wgh-backend/.env`. Daftarkan juga Android OAuth client dengan package name
aplikasi dan SHA-1 signing key. Panduan rinci ada di
[README backend](./wgh-backend/README.md).

Feed memiliki tab **Games** untuk berita game, **Game Reviews** khusus review
game, dan **Movies** untuk berita serta review film. Review film tetap memiliki
skor di artikelnya sendiri dan tidak muncul di tab Game Reviews. Artikel
walkthrough lama disimpan tetapi tidak ditampilkan di feed.

Pilih **Guest** untuk membaca tanpa akun atau **Continue with Google** untuk
menyimpan bookmark dan berkomentar. Akun dibuat setelah backend memverifikasi
Google ID token.

## Deploy landing page ke Vercel

Impor repositori GitHub `MDIRAM/wghproject` di Vercel dengan **Root Directory**
`wgh-backend/app/landing` dan **Framework Preset** `Other`. Konfigurasi di
`vercel.json` menyajikan HTML, CSS, JavaScript, dan gambar tanpa proses build.
Pastikan **Production Branch** adalah `main` agar push ke branch itu memperbarui
landing page secara otomatis.

Backend FastAPI dan panel admin dijalankan di VPS. Saat APK release siap,
tautkan tombol unduh di landing page ke URL HTTPS file APK.
