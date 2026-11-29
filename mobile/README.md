# UniTRY Mobile

Aplikasi Flutter untuk mahasiswa (User): kuis Matchmaker, jelajah kegiatan, booking, check-in QR, refleksi, dan Passport. Spesifikasi: PRD v0.2; kontrak API: [`../docs/api.md`](../docs/api.md).

## Desain pixel art

Tampilan mengikuti gaya "antarmuka tenang, ilustrasi pixel": kartu krem bergaris tipis, label kecil bergaya pixel, dan semua gambar digambar dari kode (tanpa file gambar).

| Lokasi | Isi |
|---|---|
| `lib/ui/theme.dart`, `palette.dart` | Tema Siang dan Malam. Warna diambil lewat `context.hue`. |
| `lib/ui/pixel_art.dart`, `sprites.dart` | Sprite digambar dari teks (satu huruf = satu warna). Ikon 12x12, maskot Tri 16x16. |
| `lib/ui/avatar.dart` | Karakter pengguna: rambut, warna kulit, baju, aksesori. Disimpan di perangkat. |
| `lib/ui/scene.dart` | Adegan kampus di Beranda dan layar masuk. Berubah siang, senja, dan malam menurut jam WIB. |
| `lib/ui/widgets.dart`, `cards.dart` | Komponen bersama: `SoftCard`, `Eyebrow`, `PixelBar`, `ListingCard`, `PixelLoader`. |
| `lib/features/progress/` | XP, level, lencana, dan tantangan mingguan. Semuanya dihitung dari booking dan kehadiran yang sudah ada, jadi tidak ada data baru di server. |
| `lib/features/directory/` | Direktori UKM, HMPS, komunitas, dan kepanitiaan ITB dari `GET /api/itb-catalog`. |
| `lib/features/story/` | Cari lewat cerita: pengguna menulis maunya dengan bahasa sendiri, hasilnya kegiatan dan unit beserta alasan yang bisa ditelusuri ke data. Pencocokan sepenuhnya di perangkat (kata dan kelompok maknanya, kata langka lebih berbobot, petunjuk seperti "santai" atau "gratis"), tanpa layanan luar. |
| `lib/features/interest_map/` | Peta Minat: kamu di tengah, minat dan tujuanmu mengelilingi, kegiatan yang cocok dan sesi berikutnya di sekitarnya. Susunannya fungsi murni (`map_graph.dart`) yang dites; ketuk satu titik untuk menyalakan jalur penjelasnya. |

Menambah sprite: tulis grid teks di `Sprites`, lalu daftarkan di `Sprites.all`. Tes `test/ui/pixel_test.dart` memeriksa panjang baris dan huruf palet.

Animasi (maskot, awan, api, konfeti) mati otomatis bila pengguna mengaktifkan "kurangi gerakan" di perangkatnya. Tes mematikannya lewat `test/flutter_test_config.dart`.

Font (Geist, Pixelify Sans, Silkscreen) berlisensi SIL OFL; lisensinya ada di `assets/fonts/OFL.txt`.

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

Dari folder `mobile`, jalankan:

```bash
flutter build web --release --base-href=/app/ --dart-define=USE_MOCK=false   --dart-define=DEMO_EMAIL=demo@mahasiswa.itb.ac.id --dart-define=DEMO_PASSWORD=<sandi demo>
```

`DEMO_EMAIL` dan `DEMO_PASSWORD` membuat layar masuk menampilkan kartu "Akun demo" dengan tombol masuk satu ketukan. Kredensialnya ikut terkirim ke semua pengguna, jadi hanya isi dengan akun demo. Akunnya dibuat dan di-reset dengan `flask --app app ensure-demo-user --password <sandi demo>` (lihat `backend/README.md`).
Salin isi `build/web` ke `backend/public/app`, kecuali `.last_build_id` dan file `*.js.symbols`, lalu sertakan perubahan aset saat mengubah Flutter Web.
Build ini memanggil API pada origin yang melayani `/app/`. Set `API_BASE_URL` hanya bila API ada di origin lain.

Web app yang tayang adalah isi `backend/public/app` di `main`, bukan hasil build otomatis. Setelah kode di `mobile/lib` berubah (misalnya fitur baru), bangun ulang dan kirim lewat PR `chore(web)` tersendiri; tanpa itu situs tetap menampilkan versi build terakhir.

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

## Fitur v3 (Gelombang 1)

- **Tri Quest** (`/quest`): pintu masuk pengguna baru, bisa dilewati ("Lewati dulu" ke `/quiz`) dan dilanjutkan (kemajuan di `LocalStore`). Profil disimpan sebelum AI dipanggil.
- **Trial Class** (`/trial`, `/trial/:id`): 4 kelas di `assets/trial/lessons.json`, termasuk Tri Code (`features/trial/tri_code_engine.dart`, fungsi murni). Percobaan disimpan di perangkat sampai endpoint trial server ada (D3).
- **Persona** (`/persona`, `/quest/deep`) dan **Peta Jalur** (`/path`): lewat `PersonaRepository` dan `PathRepository`. Di mode mock hasilnya contoh dari `assets/mock/`; label "berbasis aturan" tampil bila server tidak memakai AI.
- Kunci AI tidak pernah ada di app; aplikasi hanya bicara ke backend lewat `API_BASE_URL`.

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
