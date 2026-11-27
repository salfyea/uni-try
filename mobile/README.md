# UniTRY Mobile

Aplikasi Flutter untuk mahasiswa (User): kuis Matchmaker, jelajah kegiatan, booking, check-in QR, refleksi, dan Passport. Spesifikasi: PRD v0.2; kontrak API: [`../docs/api.md`](../docs/api.md).

## Menjalankan

```bash
flutter pub get

# Data contoh (default), tanpa backend
flutter run

# Ke backend staging
flutter run --dart-define=USE_MOCK=false --dart-define=API_BASE_URL=https://uni-try.vercel.app
```

Di mode mock: kode OTP `123456`, QR check-in `unitry:checkin:20:424242`. Waktu data contoh digeser otomatis supaya selalu ada sesi yang sedang berlangsung.

## Build web untuk Vercel

Dari folder `mobile`, jalankan `flutter build web --release --base-href=/app/ --dart-define=USE_MOCK=false`.
Salin isi `build/web` ke `backend/public/app`, kecuali `.last_build_id` dan file `*.js.symbols`, lalu sertakan perubahan aset saat mengubah Flutter Web.
Build ini memanggil API pada origin yang melayani `/app/`. Set `API_BASE_URL` hanya bila API ada di origin lain.

## Tes

```bash
flutter test                                   # unit + widget
dart format --output=none --set-exit-if-changed lib test
flutter analyze

# Smoke test ke staging (butuh device/emulator; hanya membaca data)
flutter test integration_test \
  --dart-define=USE_MOCK=false \
  --dart-define=API_BASE_URL=https://uni-try.vercel.app \
  --dart-define=SMOKE_EMAIL=<akun uji> --dart-define=SMOKE_PASSWORD=<sandi>
```

Akun uji dibagikan di grup tim, **jangan** ditulis di repo.

## Pembaruan terbaru

- Akun dan sesi terhubung ke API: halaman hapus akun, aksi pasca-sesi (refleksi, tiket), dan notifikasi memakai repository HTTP.
- Login demo dihapus dari akun live. Mode mock tetap memakai OTP `123456`.
- Redirect SSO ITB asli dipertahankan dan build web di `backend/public/app` sudah diperbarui.

## Struktur

```
lib/
  bootstrap.dart   merakit app dari AppConfig (mock atau http)
  app.dart         Repositories + UniTryApp (provider, router)
  core/            api client, token, state, format WIB/rupiah, router
  models/          model sesuai kontrak API
  data/            repository: Http* (API) dan Fake* (MockStore)
  features/<fitur> controller + layar
test/              mencerminkan lib/; test/support berisi harness
```

## Keamanan

- Token login disimpan di secure storage HP; aplikasi tidak menyimpan kunci API apa pun.
- Android memakai `API_BASE_URL` dari `--dart-define`. Build web memakai origin halaman secara default.
- Tautan dari penyelenggara hanya dibuka bila `http`/`https`.
