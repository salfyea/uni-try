<div align="center">

<img src="docs/readme/banner.png" alt="UniTRY: Coba dulu, gabung belakangan" width="100%">

<br>

![Flask](https://img.shields.io/badge/Flask-3.1-1f2a44?style=for-the-badge&logo=flask&logoColor=white)
![Flutter](https://img.shields.io/badge/Flutter-3.47-02569b?style=for-the-badge&logo=flutter&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-Supabase-336791?style=for-the-badge&logo=postgresql&logoColor=white)
[![Live](https://img.shields.io/badge/Vercel-live-2d5e48?style=for-the-badge&logo=vercel&logoColor=white)](https://uni-try.vercel.app/)
![STACK](https://img.shields.io/badge/STACK_2026-GDGoC_ITB-f0b43c?style=for-the-badge)

**[Coba langsung](https://uni-try.vercel.app/)** &nbsp;·&nbsp; **[Web app](https://uni-try.vercel.app/app/)** &nbsp;·&nbsp; **[Dashboard pengurus](https://uni-try.vercel.app/dashboard)** &nbsp;·&nbsp; **[Direktori ITB](https://uni-try.vercel.app/direktori)** &nbsp;·&nbsp; **[Jalankan lokal](#-jalankan-di-lokal)** &nbsp;·&nbsp; **[Tim](#-tim)**

</div>

<br>

Bingung mau masuk UKM yang mana? Poster banyak, grup chat ramai, formulir menumpuk, tapi tidak ada yang bilang **sebenarnya mereka ngapain**. **UniTRY** membalik urutannya: coba dulu lewat sesi singkat 20 sampai 60 menit bersama anggotanya, baru putuskan mau gabung atau tidak. Bukan seleksi, tanpa komitmen di awal, berhenti kapan saja.

Ini proyek kami untuk **STACK 2026 by GDGoC ITB** dengan kasus *Smarter Campus and Learning*. Isinya tiga hal yang saling nyambung: **aplikasi mahasiswa** (Flutter, tampil pixel art), **dashboard pengurus** (web), dan **API** (Flask) yang menghubungkan keduanya.

> **Tentang data.** Kegiatan, jadwal, dan fasilitator di versi demo adalah **contoh** dan selalu diberi tanda "(contoh)". Pilot dengan unit sungguhan belum berjalan. Lihat [Status jujur](#-status-jujur).

---

## Demo

> **Lihat langsung.** Dua klip dan beberapa layar dari aplikasi yang berjalan dengan data contoh. Semuanya direkam dari build yang sama dengan yang tayang.

<table>
  <tr>
    <td width="50%" valign="top" align="center">
      <img src="docs/readme/demo-masuk.gif" alt="Dari sambutan, layar masuk, akun demo, tur singkat, sampai Beranda dan Jelajah" width="260"/>
      <br/><b>① Masuk tanpa ribet</b><br/>
      <sub>Tiga slide sambutan dari Tri, akun demo satu ketukan, lalu tur singkat yang menyorot tiap tab.</sub>
    </td>
    <td width="50%" valign="top" align="center">
      <img src="docs/readme/demo-tri-code.gif" alt="Tri Code: menyusun tiga blok Maju, menjalankan, Tri berjalan ke bendera dan konfeti muncul" width="260"/>
      <br/><b>② Coba kelas 5 menit</b><br/>
      <sub>Tri Code: susun blok, tekan Jalankan, lalu Tri benar-benar berjalan ke bendera. Dapat bintang kalau blokmu hemat.</sub>
    </td>
  </tr>
</table>

<table>
  <tr>
    <td width="25%" align="center"><img src="docs/readme/app-beranda.png" alt="Beranda dengan adegan kampus, level, dan jalan pintas" width="100%"/><br/><sub><b>Beranda</b><br/>Adegan kampus berubah siang, senja, dan malam</sub></td>
    <td width="25%" align="center"><img src="docs/readme/app-jelajah.png" alt="Jelajah kegiatan dengan filter kampus dan jenis" width="100%"/><br/><sub><b>Jelajah</b><br/>Cari dan saring kegiatan</sub></td>
    <td width="25%" align="center"><img src="docs/readme/app-passport.png" alt="Passport dengan level, buku stempel, dan koleksi lencana" width="100%"/><br/><sub><b>Passport</b><br/>Setiap sesi jadi stempel</sub></td>
    <td width="25%" align="center"><img src="docs/readme/app-kelas.png" alt="Daftar empat kelas singkat Coba dulu" width="100%"/><br/><sub><b>Coba dulu</b><br/>Empat mini-kelas, tanpa nilai</sub></td>
  </tr>
</table>

<table>
  <tr>
    <td width="50%" valign="top">
      <img src="docs/readme/web-landing-pagi.png" alt="Halaman depan UniTRY di siang hari" width="100%"/>
      <b>Landing, siang</b><br/>
      <sub>Adegan kampus digambar di canvas dan mengikuti jam: pagi, senja, malam.</sub>
    </td>
    <td width="50%" valign="top">
      <img src="docs/readme/web-landing-malam.png" alt="Halaman depan UniTRY di malam hari" width="100%"/>
      <b>Landing, malam</b><br/>
      <sub>Palet malam biru, dengan bulan, bintang, dan lampu taman.</sub>
    </td>
  </tr>
  <tr>
    <td colspan="2" valign="top">
      <img src="docs/readme/web-dashboard.png" alt="Dashboard pengurus dengan ringkasan unit, sesi terdekat, dan angka funnel" width="100%"/>
      <b>Dashboard pengurus</b><br/>
      <sub>Ringkasan unit, sesi terdekat, dan angka dari yang melihat sampai yang memilih lanjut. Ada tombol "Coba dulu dengan akun demo" dan tur singkat untuk pengurus baru.</sub>
    </td>
  </tr>
</table>

---

## Kenapa mahasiswa ragu mencoba

Empat hambatan ini adalah **hipotesis** kami dari brief produk, dan tiap hambatan punya satu jawaban di produk. Survei dan uji tugas untuk memeriksanya sudah dirancang tim, hasilnya belum kami klaim di sini.

| Yang terpikir | Yang UniTRY lakukan |
| --- | --- |
| "Mana yang cocok dengan minat, tujuan, dan jadwalku?" | **Tri Quest** menggantikan formulir minat dengan permainan tiga menit. **Matchmaker** lalu memberi rekomendasi kegiatan, lengkap dengan alasannya. |
| "Sebenarnya mereka ngapain?" | **Sprint** (sesi coba) dan **Trial Class** (mini-kelas 5 sampai 10 menit di app) memperlihatkan pekerjaan komunitas itu secara nyata. |
| "Harus sudah jago? Butuh waktu berapa lama?" | Level, durasi, syarat, dan biaya tampil sebelum kamu booking. Tidak ada seleksi terselubung. |
| "Datang sendirian, mulai kenalannya gimana?" | Fasilitator menyambut, dan **Teman Kegiatan** mempertemukan sesama pendaftar sesi yang sama, dua arah dan tanpa pesan bebas. |

**Untuk siapa:** mahasiswa eksploratif yang tertarik mencoba komunitas, dan pengurus organisasi yang ingin memperkenalkan kegiatannya tanpa kerja administrasi tambahan.

---

## Satu perjalanan, dari penasaran sampai keputusan

```mermaid
flowchart LR
    A["Tri Quest<br/>3 menit"] --> B["Trial Class<br/>mini-kelas"]
    B --> C["Rekomendasi<br/>dengan alasan"]
    C --> D["Booking<br/>slot sesi"]
    D --> E["Check-in<br/>QR berputar"]
    E --> F["Refleksi<br/>apa langkahmu?"]
    F --> G["Passport<br/>stempel dan lencana"]
    G --> H["Peta Jalur<br/>langkah berikutnya"]
    H -.->|"coba yang lain"| C
```

Setelah sesi, kamu memilih sendiri: **gabung**, **ikut sesi lain**, **jelajah komunitas lain**, atau **belum yakin**. Pilihan itu masuk ke Peta Jalur, dan pengurus melihat angkanya di dashboard.

---

## Yang ada di dalamnya

### Aplikasi mahasiswa

| Fitur | Fungsinya |
| --- | --- |
| **Tri Quest** | Onboarding berbentuk permainan: pilih situasi, lalu ketahuan gaya berkegiatanmu. Bisa dilewati dan dilanjutkan nanti. |
| **Persona** | Gambaran gaya berkegiatanmu beserta kegiatan dan unit yang cocok. Bisa dari AI, bisa dari aturan. |
| **Trial Class** | Empat mini-kelas: Kenalan dengan UI/UX, Logika robot (Tri Code), Data itu seru, dan Cerita dan karya. |
| **Matchmaker dan Jelajah** | Kuis preferensi, rekomendasi dengan alasan, pencarian, dan filter kampus, jenis, dan level. |
| **Cari lewat cerita** | Tulis maumu dengan bahasamu sendiri. Pencocokan berjalan di perangkat, tanpa layanan luar. |
| **Peta Minat** | Kamu di tengah, minatmu mengelilingi, kegiatan yang cocok ada di sekitarnya. Ketuk satu titik untuk melihat jalur penjelasnya. |
| **Booking dan antrean** | Pesan slot, batalkan sebelum mulai, dan masuk daftar tunggu kalau penuh. Notifikasi masuk ke app. |
| **Check-in QR** | Pindai kode sesi yang berputar untuk menandai kehadiranmu. |
| **Refleksi** | Catatan singkat dan langkah berikutnya setelah sesi. |
| **Passport** | Buku stempel, level, XP, lencana, tantangan mingguan, dan rekap semester. |
| **Peta Jalur** | Langkah sekarang, semester ini, dan tahun ini, disusun dari stempel, refleksi, dan persona-mu. |
| **Direktori ITB** | 162 organisasi, 17 kepanitiaan, dan 15 panduan cara masuk. Entri tanpa sumber diberi label "perlu konfirmasi". |
| **Kalender oprec** | Yang sedang dan akan membuka pendaftaran. |
| **Open House Unit** | Pindai QR booth, kumpulkan stempel, dan tekan "Tertarik" supaya unit bisa melihat kontakmu. Hanya bila kamu sendiri yang menekan. |
| **Teman Kegiatan** | Cari teman datang ke sesi yang sama. Kartu orang lain baru terlihat setelah kamu membuat kartumu, kontak baru terbuka setelah kedua pihak setuju. |
| **Karakter dan tema** | Avatar pixel buatanmu sendiri, tema siang dan malam, dan animasi yang mati otomatis bila perangkat memilih "kurangi gerakan". |

### Dashboard pengurus

| Fitur | Fungsinya |
| --- | --- |
| **Ringkasan unit** | Sesi terdekat dan angka: draf, dilihat, terdaftar, hadir, memilih lanjut, dan menyimpan langkah. |
| **Kegiatan dan sesi** | Buat kegiatan, jadwalkan sesi (draf lalu terbitkan), tentukan kuota, lokasi, dan fasilitator. |
| **Isi dari caption** | Tempel caption Instagram dan formulir terisi sendiri. Kalau tanggal atau jam meragukan, kolom dikosongkan dan kamu diberi peringatan. Tanggal yang salah lebih buruk daripada tanggal kosong. |
| **Roster dan check-in** | Fasilitator membuka daftar peserta, memuat QR, dan menandai kehadiran saat sesi berlangsung. |
| **Hasil kegiatan** | Berapa yang memilih gabung, sesi lain, jelajah, atau belum yakin. |
| **Booth dan tim** | QR booth untuk Open House, serta undang dan atur tim pengurus (`owner` dan `staff`). |
| **Tur dan akun demo** | Pengurus baru bisa mencoba dengan akun demo dan mengikuti tur singkat yang menyorot tiap bagian. |

---

## Tri Code: belajar logika sambil menolong robot

Kelas "Logika robot" bukan slide yang dibaca. Tri hanya mengerti tiga perintah (**maju**, **belok kiri**, **belok kanan**), dan tugasmu menyusun blok supaya sampai ke bendera dengan jumlah blok sekecil mungkin.

- **Berjalan sungguhan.** Tekan Jalankan, blok menyala satu per satu dan Tri melangkah mengikuti program kamu, termasuk saat menabrak.
- **Petunjuk yang jujur.** Kalau Tri gagal karena menabrak, petunjuk menunjuk blok yang bersalah. Kalau gagal karena belum sampai, petunjuk tidak menyalahkan blok mana pun.
- **Bintang.** Pakai blok sesedikit mungkin untuk dapat tiga bintang, lalu konfeti.
- **Mesinnya murni.** `runTriCode` adalah fungsi murni yang mengembalikan jejak dan bingkai animasi, jadi gampang dites dan tidak bergantung pada layar.

Kode ada di [`mobile/lib/features/trial/`](mobile/lib/features/trial) dan isi kelasnya di [`mobile/assets/trial/lessons.json`](mobile/assets/trial/lessons.json).

---

## AI yang bisa dimatikan

AI di UniTRY hanya asisten untuk **Persona** dan **Peta Jalur**. Kalau AI mati, ditolak, atau kuotanya habis, alur yang sama tetap jalan dengan versi berbasis aturan dan diberi label `source: "fallback"`.

```mermaid
flowchart TD
    Q["Pengguna minta Persona atau Peta Jalur"] --> C{"Sudah setuju<br/>pakai AI dan<br/>use_ai = true?"}
    C -- "belum" --> R["Versi aturan<br/>persona_rules.py, path_rules.py"]
    C -- "sudah" --> K{"Kunci ada dan<br/>kuota harian cukup?"}
    K -- "tidak" --> R
    K -- "ya" --> L["Penyedia LLM<br/>memilih dari kandidat server"]
    L -- "gagal atau tidak valid" --> R
    L -- "valid" --> O["Hasil AI"]
    R --> X["Hasil aturan"]
```

- **Berdasar data, bukan karangan.** AI hanya memilih dari kandidat yang disiapkan server. Nama unit, tanggal, dan status oprec selalu dari data katalog.
- **Persetujuan dulu.** Jawabanmu dikirim ke penyedia luar hanya setelah persetujuan AI khusus, dan "Nanti saja" tidak pernah memakai AI walau persetujuan lama masih tersimpan. Menarik persetujuan menghapus hasil dari AI.
- **Privasi.** Prompt tidak memuat email, nama, atau id. Log hanya mencatat metadata, tidak pernah isi prompt atau jawaban.
- **Dibatasi.** Persona 3 kali sehari, refresh Jalur 5 kali sehari per pengguna, ditambah plafon panggilan global per hari.

---

## Arsitektur

```mermaid
flowchart LR
    subgraph Klien
      M["Aplikasi Flutter<br/>Android, iOS, web"]
      D["Dashboard pengurus<br/>HTML, CSS, JS"]
      L["Landing<br/>canvas pixel"]
    end
    subgraph Server["Flask di Vercel"]
      A["API /api<br/>70+ endpoint, termasuk lapisan AI"]
      T["Template Jinja<br/>dan aset statis"]
    end
    DB[("PostgreSQL<br/>Supabase")]
    LLM["Penyedia LLM<br/>opsional"]
    SMTP["SMTP<br/>OTP dan pembatalan"]
    M --> A
    D --> A
    L --> T
    A --> DB
    A -.-> LLM
    A --> SMTP
```

| Lapisan | Teknologi |
| --- | --- |
| Backend | Python, Flask 3.1, Waitress, Segno (QR), psycopg 3 |
| Basis data | SQLite untuk lokal dan tes, PostgreSQL (Supabase) untuk produksi, satu skema `schema.sql` |
| Aplikasi | Flutter, `go_router`, `provider`, `mobile_scanner`, penyimpanan aman di perangkat |
| Tampilan | Pixel art digambar dari kode (tanpa berkas gambar), font Geist, Pixelify Sans, dan Silkscreen (SIL OFL) |
| Web app | Build Flutter Web dilayani Flask di `/app/`, dibangun lewat PR `chore(web)` tersendiri |
| Masuk | Email kampus dengan OTP, atau SSO ITB (CAS) |
| Deploy | Vercel (Flask), Vercel Cron untuk email pembatalan dan penyegaran data contoh |

<details>
<summary><b>Keamanan dan privasi</b></summary>

<br>

- Salah kata sandi delapan kali dalam 15 menit mengunci pengecekan sandi akun itu dan mengembalikan `429` dengan `Retry-After`.
- Pendaftaran yang belum terverifikasi tidak memblokir pemilik email yang sebenarnya. Mendaftar ulang mengganti kata sandi dan mengirim OTP baru.
- Halaman dashboard dan callback SSO memakai Content-Security-Policy ketat. Semua respons membawa `nosniff`, `X-Frame-Options: DENY`, dan `Referrer-Policy: no-referrer`. Respons `/api/` tidak boleh disimpan cache bersama.
- Data pribadi ikut terhapus saat akun dihapus (`DELETE /api/me/account`), termasuk kartu teman kegiatan dan hasil AI.
- Email peserta hanya terlihat pengurus unit yang bersangkutan. Akun demo dibatasi: email peserta disamarkan, dan ia tidak bisa menerbitkan atau membatalkan sesi.
- Pelaporan kegiatan dan moderasi provider: unit yang disembunyikan hilang dari katalog dan rekomendasi, dan booking baru ditutup.
- Kunci AI hanya ada di environment variable server, tidak pernah di app atau repo.

</details>

---

## Tiga peran

| Peran | Yang dilakukan |
| --- | --- |
| **Mahasiswa** | Masuk dengan email kampus (OTP) atau SSO ITB, mencoba Tri Quest dan Trial Class, booking sesi, check-in, refleksi, dan mengumpulkan stempel. Bisa menghapus akunnya kapan saja. |
| **Pengurus unit** | Mengelola kegiatan, sesi, tim, dan booth unitnya di dashboard, serta memegang roster dan kehadiran saat sesi berlangsung. Ada dua tingkat: `owner` dan `staff`. |
| **Admin** | Menyiapkan unit beserta pemiliknya, memoderasi, dan menyegarkan data contoh lewat perintah CLI (`add-org`, `moderate-provider`, `seed-itb-demo`). |

---

## 🚀 Jalankan di lokal

Butuh Python 3.12 atau lebih baru, dan Flutter 3.47 untuk aplikasi.

### Backend dan dashboard

```powershell
cd backend
python -m venv .venv
.venv/Scripts/python -m pip install -r requirements.txt
.venv/Scripts/python -m flask --app app init-db

# Data contoh: 13 unit ITB lengkap dengan kegiatan dan sesi mendatang
.venv/Scripts/python -m flask --app app seed-itb-demo
.venv/Scripts/python -m flask --app app seed-trial-lessons

# Akun demo (mahasiswa dan pengurus), sandinya kamu pilih sendiri
.venv/Scripts/python -m flask --app app ensure-demo-user --password <sandi>
.venv/Scripts/python -m flask --app app ensure-demo-organizer --password <sandi>

.venv/Scripts/waitress-serve --listen=127.0.0.1:8000 app:app
```

Buka `http://127.0.0.1:8000/` untuk landing, `/dashboard` untuk pengurus, dan `/app/` untuk web app. Tanpa `GEMINI_API_KEY` atau `LLM_API_KEY`, Persona dan Peta Jalur memakai versi aturan.

### Aplikasi Flutter

```bash
cd mobile
flutter pub get

# Data contoh, tanpa backend. OTP: 123456
flutter run

# Ke backend lokal
flutter run --dart-define=USE_MOCK=false --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

### Tes

```bash
# Backend (dari root repo)
python -m unittest discover -s backend -v

# Aplikasi
cd mobile
flutter test
flutter analyze
dart format --output=none --set-exit-if-changed lib test
```

**238 tes backend** dan **lebih dari 440 tes Flutter** (unit dan widget). CI menjalankan tes backend dengan PostgreSQL 17 di setiap pull request yang menyentuh `backend/`, dan tes mobile lewat workflow terpisah.

<details>
<summary><b>Build web dan deploy</b></summary>

<br>

```bash
cd mobile
flutter build web --release --base-href=/app/ --dart-define=USE_MOCK=false
```

Salin isi `build/web` ke `backend/public/app`, lalu kirim sebagai PR `chore(web)`. Situs yang tayang adalah isi `backend/public/app` di `main`, bukan hasil build otomatis.

Backend di-deploy ke Vercel dengan Root Directory `backend` dan preset Flask. Variabel yang dibutuhkan: `DATABASE_URL`, `SMTP_*`, `CRON_SECRET`, `PUBLIC_BASE_URL`, dan opsional `GEMINI_API_KEY`. Langkah lengkap, termasuk cron dan moderasi, ada di [`backend/README.md`](backend/README.md).

</details>

---

## Dokumen

| Berkas | Isinya |
| --- | --- |
| [`docs/api.md`](docs/api.md) | Kontrak API untuk aplikasi mobile, termasuk lapisan AI |
| [`backend/README.md`](backend/README.md) | Setup, staging, deploy, CLI admin, dan catatan keamanan |
| [`mobile/README.md`](mobile/README.md) | Desain pixel art, struktur fitur, dan build web |
| [`brief.md`](brief.md) | Brief produk: masalah, pengguna, dan prioritas fitur |
| [`docs/DECISIONS.md`](docs/DECISIONS.md) | Catatan keputusan beserta alasannya |
| [`docs/ATURAN_KERJA.md`](docs/ATURAN_KERJA.md) | Aturan kerja tim |
| [`backend/data/itb/README.md`](backend/data/itb/README.md) | Katalog kemahasiswaan ITB dan cara memakainya |

---

## Status jujur

| Sudah jadi | Belum |
| --- | --- |
| Aplikasi mahasiswa lengkap dari Tri Quest sampai Passport | Pilot dengan unit ITB sungguhan, jadwal nyata, dan funnel pengurus |
| Dashboard pengurus, roster, check-in QR, dan hasil kegiatan | Validasi pengguna dalam skala yang berarti (survei dan uji tugas sudah dirancang) |
| API dengan 70+ endpoint dan lapisan AI yang punya cadangan aturan | Mengganti kegiatan contoh dengan kegiatan resmi unit |
| 238 tes backend dan lebih dari 440 tes Flutter | Integrasi poster otomatis dan pencocokan teman yang lebih luas |

Angka dan klaim di README ini hanya yang bisa dilihat di repo. Kalau suatu fitur masih contoh, ia diberi tanda "(contoh)" di layar.

---

## 👥 Tim

**Negara Kita Darurat!** membangun UniTRY untuk STACK 2026 by GDGoC ITB. Kode di repo ini ditulis oleh [`salfyea`](https://github.com/salfyea), [`danariqbalabi`](https://github.com/danariqbalabi), Alfredo Harsono, Syahid Arkan Fashihurrohman, dan Salwa Alifia Putri, seperti tercatat di riwayat commit.

Font Geist, Pixelify Sans, dan Silkscreen berlisensi SIL OFL (`backend/public/assets/fonts/OFL.txt`).
