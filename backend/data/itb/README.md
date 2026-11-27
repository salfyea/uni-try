# Katalog kemahasiswaan ITB untuk UniTRY

Snapshot sumber publik per 28 November 2026. Mahasiswa bisa mencari unit menurut minat, menemukan himpunan menurut prodi dan kampus, atau melihat contoh kepanitiaan dan cara menanyakan penerimaan.

Katalog web `/direktori` membaca `dataset_organisasi_itb.min.json` saat aplikasi berjalan. Snapshot ini berisi 162 organisasi, 17 kepanitiaan, dan 15 panduan. Entri tanpa tautan sumber diberi label perlu konfirmasi di halaman web.

`GET /api/itb-catalog` menyediakan `organizations`, `committees`, dan `onboarding_guides`. Parameter opsional `q` mencari nama, bidang, alias, topik, program studi, kampus, dan penyelenggara. Hubungkan `guide_id` pada setiap hasil ke kunci di `onboarding_guides`. Gunakan keberadaan `sources` untuk menampilkan status verifikasi sumber dan `recruitment_status` untuk riwayat rekrutmen kepanitiaan.

## Snapshot awal

| File | Isi | Cara pakai |
| --- | --- | --- |
| `organizations.json` | 144 profil, termasuk 85 UKM, 52 entri direktori HMPS, 2 BSO, 1 komunitas pascasarjana, dan 4 entri kelembagaan pusat | Cari pada nama, singkatan, alias, dan topik. Untuk HMPS, filter dengan `study_programs` dan `campuses`. |
| `committees.json` | 11 acara atau tim menurut edisi, dari program pusat sampai festival himpunan | Tampilkan penyelenggara dan tahun. Jika `organization_id` terisi, tautkan ke profilnya. |
| `join_guides.json` | Panduan masuk yang dipanggil lewat `guide_id` pada setiap entri | Render `steps` sesuai urutan. Labeli `panduan_praktis` sebagai saran untuk mahasiswa dan `terdokumentasi` sebagai mekanisme yang pernah dipublikasikan. |

**Contoh layar.** Untuk Aksantara, tampilkan topik pesawat tanpa awak dan kompetisi, lalu ambil langkah dari panduan `aksantara`. Mahasiswa dapat membuka sumber ITB atau kanal organisasi untuk mengecek periode berikutnya. Untuk TPKK 2026, tampilkan syarat angkatan beserta periode perpanjangan sebagai arsip.

**Cakupan.** Direktori KM ITB menjadi dasar untuk UKM, HMPS (termasuk komisariat dan BSO prodi yang tercantum di sana), dan BSO pusat. Direktori Ditmawa menambah unit serta kanal Instagram yang dipublikasikan. Dua ejaan IMDI digabung. KAMIL Pascasarjana dikelompokkan sebagai komunitas berdasarkan lingkupnya. Daftar kepanitiaan adalah pilihan edisi yang memiliki sumber publik. Acara internal himpunan dan UKM lain masih dapat ditambahkan. [UKM KM ITB](https://km.itb.ac.id/lembaga/ukm) · [HMPS KM ITB](https://km.itb.ac.id/lembaga/hmps) · [BSO KM ITB](https://km.itb.ac.id/lembaga/bso) · [Ditmawa ITB](https://kemahasiswaan.itb.ac.id/students-organization)

**Pemetaan ke aplikasi.** Gunakan ID string dalam katalog sebagai kunci eksternal yang stabil saat memperbarui data. API Organizer memakai ID numerik dan pilihan tipe yang lebih terbatas. Simpan relasi ke ID backend jika profil diimpor. Publikasi profil dan pemberian akses dashboard kepada pengurus merupakan proses terpisah.

Nilai kosong berarti sumber belum memberikan data. Kanal Instagram adalah kontak yang tercantum di direktori pada tanggal snapshot. Untuk organisasi, status rekrutmen aktif belum dikonfirmasi. Untuk kepanitiaan, `unverified` berarti belum ada bukti penerimaan panitia pada edisi tersebut dan `closed` berarti periode pendaftaran yang tercatat telah berakhir. Isi `join_url` dan `oprec_until` di aplikasi hanya setelah pengurus atau pengumuman resmi mengonfirmasi formulir dan tenggat untuk periode yang sama.
