# Aturan Kerja UniTRY: Alfredo & Danar

Dua orang, dua jalur kerja yang berjalan **paralel**. Kuncinya: sepakati kontrak API dulu, lalu masing-masing bekerja di wilayahnya sendiri tanpa saling menunggu.

> Disusun 25 Nov 2026. Beberapa hal bergantung pada keputusan PM yang belum keluar (Django atau Flask, tema, deadline). Aturan di sini tetap berlaku apa pun keputusannya; yang berubah hanya nama folder dan perintah.

---

## 1. Pembagian wilayah

| | **Danar** | **Alfredo** |
|---|---|---|
| Fokus | Backend + dashboard web provider | Aplikasi mobile + desain |
| Folder milik | `backend/` (kecuali `backend/**/templates/landing/`) | `mobile/`, `design/`, `backend/**/templates/landing/` |
| Tugas utama | Model data, API, auth + OTP, booking, matchmaker, check-in QR (server + halaman W08), dashboard W02 sampai W09, Django admin, deploy Render + Supabase, data demo | Flutter M01 sampai M14, peta dungeon, canvas desain, landing page W01, aset dan animasi, APK |
| Milik bersama | `docs/api.md` (kontrak API), `docs/DECISIONS.md`, `README.md`, `.github/` | sama |

Aturan wilayah:
- **Jangan mengubah file di wilayah orang lain** tanpa memberi tahu. Kalau terpaksa (misalnya ada bug kecil), buat PR dan minta pemilik wilayah yang me-review.
- Wilayah bersama hanya berubah lewat PR yang disetujui **keduanya**.

## 2. Kontrak API dulu, baru kode

Kontrak API (`docs/api.md`) adalah satu-satunya sumber kebenaran antara backend dan mobile. Setiap endpoint ditulis begini:

````markdown
### PUT /api/sessions/{id}/booking
Auth: token user
Body: (kosong)
204: berhasil
409: {"error": "sesi penuh"} | {"error": "booking ditutup"}
Contoh respons GET /api/sessions/{id}:
```json
{"id": 12, "title": "...", "starts_at": "2026-12-03T09:00:00Z", "remaining": 3}
```
````

Konvensi yang berlaku untuk semua endpoint:
- JSON dengan nama field `snake_case`.
- Waktu dalam ISO 8601 UTC (`2026-12-03T09:00:00Z`). Aplikasi yang mengubahnya ke WIB.
- Error selalu `{"error": "pesan dalam Bahasa Indonesia"}` dengan kode 400 (input salah), 401 (belum login), 403 (tidak berwenang), 404, 409 (konflik).
- Daftar dikembalikan sebagai array JSON. Pagination baru ditambahkan kalau benar-benar dibutuhkan, dan dicatat di kontrak.

Mengubah kontrak:
1. Buka PR yang hanya mengubah `docs/api.md`, beri label `kontrak`.
2. Pihak lain menyetujui dulu, **baru** kode diubah.
3. Perubahan yang merusak (field dihapus atau diganti nama) wajib dikabari di grup hari itu juga.

## 3. Cara bekerja paralel per fitur

Setiap fitur dikerjakan sebagai potongan vertikal dengan 4 langkah:

| Langkah | Danar | Alfredo |
|---|---|---|
| 1. Sepakati | Tulis atau setujui kontrak endpoint di `docs/api.md` | Setujui kontrak, cek apakah cukup untuk layarnya |
| 2. Bangun | Buat endpoint + tes Django, deploy ke staging | Buat layar memakai **data mock** yang persis mengikuti contoh di kontrak |
| 3. Sambungkan | Siapkan data demo di staging | Ganti mock ke API staging, coba di HP asli |
| 4. Selesai | Kedua PR di-merge, fitur dicoba bersama sekali | sama |

Mock di Flutter: setiap repository punya versi `Fake...Repository` yang membaca JSON di `mobile/assets/mock/`. Pindah ke API asli cukup lewat satu flag (`USE_MOCK=false`), tanpa mengubah layar.

Dengan begini, Alfredo tidak pernah menunggu endpoint selesai, dan Danar tidak perlu menunggu layar jadi untuk menguji API.

## 4. Urutan kerja paralel (mengikuti jadwal asumsi di PRD)

| Minggu | Danar | Alfredo | Titik temu |
|---|---|---|---|
| 1 (26 Nov sampai 2 Des) | Setup Django, model data, auth + OTP, port booking dari Flask + tes konkurensi, deploy staging | Scaffold Flutter, tema, routing, klien API + mock, layar M01 sampai M02, lengkapi desain yang belum ada | **M2:** login dari HP ke staging berhasil |
| 2 (3 sampai 9 Des) | API matchmaker, dashboard W02 sampai W07, check-in QR (kode berganti + W08) | M03 sampai M13 dengan mock lalu disambung ke API, scan QR | **M3:** alur penuh jalan di staging |
| 3 (10 sampai 16 Des) | Funnel W09, komunitas terbuka, celah v0.2 sisi server (notifikasi batal/berubah via email, field kampus, info praktis, status oprec, alasan batal di W07), data demo, pengamanan deploy | Peta dungeon, landing W01, celah v0.2 sisi aplikasi (filter kampus di kuis dan M06, info praktis di M08, badge oprec di M07, tanda notifikasi), animasi, poles UI, APK rilis | **M4:** feature freeze, skrip demo lulus 3 kali |

Fitur P1 v0.2 (dikerjakan hanya jika M3 lulus tepat waktu dan PM menyetujui):

| Fitur | Danar | Alfredo |
|---|---|---|
| Mode OHU (FR-35) | Model acara + booth, QR berganti per booth, halaman booth di web | Scan di booth, stempel OHU di Passport |
| Ajak teman (FR-32) | Endpoint izin "temanmu ikut" | Tombol bagikan, deep link ke detail sesi |
| Konfirmasi H-1 (FR-33) | Job pengirim + endpoint lepas kursi | Notifikasi dan layar konfirmasi |
| Template kegiatan (FR-34) | Template di form W06 | (tidak ada) |

Fitur P2 (kata peserta, badge eksplorasi, tiket offline) tidak dikerjakan sebelum demo.

Kontrak untuk fitur minggu berikutnya sudah harus disepakati paling lambat **Jumat minggu sebelumnya**, supaya Senin keduanya bisa langsung jalan.

## 5. Git

- `main` dilindungi: wajib PR, 1 approval dari pihak lain, CI hijau. Tidak ada push langsung, tidak ada force push.
- Nama branch: `be/<fitur>` untuk Danar, `fe/<fitur>` untuk Alfredo, `docs/<topik>` untuk wilayah bersama. Contoh: `be/booking`, `fe/kuis-matchmaker`, `docs/kontrak-checkin`.
- Commit mengikuti Conventional Commits: `feat:`, `fix:`, `test:`, `docs:`, `refactor:`, `chore:`.
- PR kecil, maksimal sekitar 400 baris perubahan (di luar file generate dan aset). PR besar dipecah.
- Setiap PR menulis: apa yang berubah, cara mengetes, screenshot (untuk layar), dan nomor FR dari PRD.
- `git pull --rebase` dari `main` minimal sekali sehari sebelum mulai kerja.

## 6. Review

- PR di-review **di hari yang sama** kalau dibuka sebelum jam 18.00, selain itu paling lambat siang esok harinya.
- Review yang dicek: kontrak dipatuhi, ada tes untuk logika baru, tidak ada rahasia di kode, state kosong/memuat/error ada (untuk layar).
- Komentar yang wajib diperbaiki ditandai `wajib:`. Yang sekadar saran ditandai `saran:` dan tidak menghalangi merge.

## 7. Komunikasi

| Kegiatan | Kapan | Isi |
|---|---|---|
| Standup tertulis di grup | Setiap hari, sebelum jam 10.00 | Kemarin, hari ini, hambatan, **perubahan kontrak** (kalau ada) |
| Sinkron singkat (call) | Senin dan Kamis, 15 menit | Sepakati kontrak minggu depan, bahas hambatan |
| Demo bersama | Akhir tiap minggu (M2, M3, M4) | Coba alur di HP asli, catat bug |

- **Aturan 2 jam:** kalau terhambat lebih dari 2 jam karena pihak lain, langsung kabari. Jangan menunggu diam-diam.
- Keputusan yang memengaruhi pihak lain dicatat di `docs/DECISIONS.md` dengan format: tanggal, keputusan, alasan, siapa yang memutuskan.
- Beda pendapat yang tidak selesai dalam hari itu dibawa ke PM.

## 8. Lingkungan dan data

- Danar menyediakan **staging** di Render yang selalu berisi data demo. Perintah `python manage.py seed_demo` mengisi ulang data dengan aman.
- Rahasia (kunci API, kata sandi DB, SMTP) hanya di environment variable. Repo hanya berisi `.env.example`.
- Ingat Render free tidur setelah 15 menit: buka staging dulu sebelum menguji dari HP.
- Akun uji bersama dicatat di grup, bukan di repo.

## 9. Definition of Done

Sebuah tugas baru boleh dipindah ke "Selesai" kalau:
- Kriteria penerimaan FR di PRD terpenuhi.
- Ada tes: tes Django untuk backend; unit/widget test untuk logika non-trivial di Flutter.
- Layar punya state kosong, memuat, dan error.
- PR sudah di-review dan di-merge, CI hijau.
- Sudah dicoba di staging, bukan hanya di lokal.

## 10. Pemakaian AI

Boleh memakai asisten AI, dengan syarat:
- Kode hasil AI dibaca dan dites sendiri sebelum masuk PR. Penulis PR tetap bertanggung jawab penuh.
- Jangan menempelkan rahasia, data pribadi, atau data peserta ke layanan AI.
- Ikuti aturan pemakaian AI dari panitia hackathon kalau ada (cek sebelum mulai).

## 11. Format proposal semifinal (STACK 2026)

Mengikuti Handbook STACK 2026. Tidak ada template resmi, jadi tampilan bebas selama aturan ini terpenuhi:
- Dikirim sebagai PDF, maksimal 10 halaman isi. Sampul, referensi, dan deklarasi orisinalitas bertanda tangan tidak dihitung.
- Ditulis dalam bahasa Inggris.
- Saran format: kertas A4, huruf 11 sampai 12 pt, spasi 1,15, margin 2,5 cm. Hiasan halaman cukup di dalam area margin supaya ruang tulis tidak berkurang.
- Pemakaian AI yang material wajib dicantumkan di proposal.
