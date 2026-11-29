# ClubSprint API

Run these commands from `backend/` on Windows with Python 3.13.

```powershell
python -m venv .venv
.venv/Scripts/python -m pip install -r requirements.txt
.venv/Scripts/python -m flask --app app init-db
.venv/Scripts/waitress-serve --listen=127.0.0.1:8000 app:app
```

Use a reverse proxy for HTTPS and forward the dashboard's same-origin `/api` requests to this service. The mobile client uses the server's HTTPS address. Set `CLUBSPRINT_DB` to choose the SQLite file on persistent storage. Use one shared database on one host.

Send JSON bodies and pass the login token as `Authorization: Bearer <token>`. Tokens expire after seven days. Times are Unix seconds in UTC. Lists are JSON arrays. Validation errors return an `error` string. Expect 401 for missing login, 403 for insufficient access, and 409 for booking conflicts.

| Method and path (prefix /api) | Body or result |
|---|---|
| POST /register, POST /login | email, password. Registration returns id, login returns token and user_id. |
| POST /logout | Revoke current token. |
| GET /me/orgs | Clubs managed by this account. |
| GET, POST /orgs/{id}/sprints | List or create activities with title, activity, topic, level. |
| GET, POST /sprints/{id}/sessions | List or create draft sessions with starts, ends, capacity, location, facilitator. Creation returns id. |
| POST /sessions/{id}/publish | Publish a future session. |
| PUT /sprints/{id} | Update the activity using the same fields as creation. |
| PUT /sessions/{id} | Update a draft using the same fields as creation. Published sessions return 409. |
| GET /sessions | Public upcoming sessions. Optional q, topic, level filters. |
| GET /sessions/{id} | Published session details including remaining seats. |
| PUT, GET /me/preferences | interest, goal, available_from, available_until. One availability window per student. |
| GET /me/recommendations | Available sessions within the window, ordered by topic and goal matches with reasons. |
| PUT, DELETE /sessions/{id}/booking | Reserve or cancel the signed-in student's seat before start. |
| GET /me/bookings | Sessions booked by current user. |
| GET /sessions/{id}/participants | Owner's roster with user_id, email and attended. |
| PUT /sessions/{id}/participants/{user_id}/attendance | Confirm a booked attendee after the session begins. |
| PUT /sessions/{id}/reflection | After the session ends, confirmed attendees can save or revise note and next_step (join, another_session, explore, undecided). |

For the pilot an administrator provisions each UKM with one owner after that user registers.

```powershell
.venv/Scripts/python -m flask --app app add-org "Design Club" organizer@example.com
.venv/Scripts/python -m unittest discover
```


## Staging semifinal

Gunakan satu instance Flask dengan disk persisten. Pada Render set root directory ke `backend`, build command `pip install -r requirements.txt`, start command di bawah, dan health probe `/api/health`. Pilih layanan dan disk sesuai anggaran tim sebelum provisioning.

```sh
python -m flask --app app init-db && waitress-serve --listen=0.0.0.0:${PORT} app:app
```

Mount disk pada `/var/data` dan isi `CLUBSPRINT_DB=/var/data/club.sqlite`. Isi SMTP_HOST, SMTP_PORT (587), SMTP_USER, SMTP_PASSWORD, dan SMTP_FROM lewat secret settings. Pengirim harus mendukung STARTTLS.

Data contoh dari katalog ITB: `python -m flask --app app seed-itb-demo` membuat 13 unit contoh (Aksantara, URO, LFM ITB, KPA, STEMA, PSM, Pasopati, UBG, Percama, TEC, KSR PMI, Himastron, GDGoC) lengkap dengan kegiatan dan sesi mendatang di tiga kampus. Nama dan ringkasan unit diambil dari `data/itb`; kegiatan, jadwal, dan fasilitatornya karangan dan semuanya diberi tanda "(contoh)". Perintahnya aman diulang: sesi yang sudah lewat diganti sesi baru dan data buatan orang lain tidak disentuh. Pemiliknya akun pengurus contoh yang tidak bisa masuk (`pengurus-contoh@unitry.invalid`), jadi `seed-demo pengurus-contoh@unitry.invalid` bisa dijalankan sesudahnya untuk menambah UKM Desain.

Teman kegiatan: mahasiswa yang sudah daftar ke sebuah sesi bisa membuat kartu (alias, catatan singkat, kontak opsional) untuk mencari teman datang. Kartu orang lain baru terlihat setelah kamu membuat kartumu sendiri; mengajak dan menerima harus dua arah, dan kontak baru terbuka setelah kedua pihak setuju. Tidak ada pesan bebas, alias dan catatan tidak boleh memuat tautan, email, atau nomor telepon, dan email tidak pernah dikirim. Satu orang maksimal 5 ajakan menunggu; tiga laporan dari orang berbeda menyembunyikan kartu. Kartu, ajakan, dan pasangan hilang saat booking dibatalkan, kartu ditarik, atau akun dihapus. Akun demo dikecualikan. Tabel `buddy_posts`, `buddy_requests`, `buddy_reports` dibuat oleh `init-db`.

Open House Unit: `create-open-house "Judul" --starts 2027-08-10T09:00 --ends 2027-08-10T15:00 --location "Plaza"` (waktu tanpa zona dibaca WIB) membuat acara, lalu `add-booth <id_acara> <id_unit>` memberi tiap unit satu booth (aman diulang). Unit menampilkan QR booth dari aplikasi; mahasiswa memindainya dan mendapat stempel booth di Passport. Email mahasiswa baru terlihat oleh unit kalau mahasiswa itu sendiri menekan "Tertarik". `seed-ohu-demo` membuat acara contoh yang selalu berlangsung dengan booth untuk semua unit contoh; cron harian ikut memperpanjangnya bila sudah pernah dibuat. Tabel baru (`open_houses`, `booths`, `booth_visits`) dibuat oleh `init-db`.

Akun pengurus demo untuk mencoba dashboard: `python -m flask --app app ensure-demo-organizer --password <sandi>` (atau `DEMO_ORGANIZER_PASSWORD`) membuat akun `pengurus-demo@mahasiswa.itb.ac.id` (bisa diganti lewat `DEMO_ORGANIZER_EMAIL`) dan menjadikannya pemilik semua unit contoh. Jalankan `seed-itb-demo` dulu. Kredensialnya jangan dipublikasikan: pengurus bisa mengubah dan menghapus kegiatan, dan melihat email peserta yang mendaftar. Akun ini dilindungi seperti akun demo mahasiswa (tidak bisa dihapus atau ditarik persetujuannya).

Jadwal contoh disegarkan otomatis tiap hari 08.00 WIB oleh cron `GET /api/internal/refresh-demo-data` (butuh `CRON_SECRET`, sama dengan cron email pembatalan). Cron hanya menyegarkan data contoh yang sudah pernah dibuat dengan `seed-itb-demo`; ia tidak membuatnya dari nol. Untuk mematikannya, hapus akun `pengurus-contoh@unitry.invalid`.

Daftarkan dan verifikasi satu akun pengurus lewat aplikasi. Pada shell service jalankan `python -m flask --app app seed-demo alamat-pengurus`. Perintah bisa diulang dan mempertahankan booking yang sudah ada. Jalankan Flutter dengan USE_MOCK=false dan API_BASE_URL berisi origin HTTPS service. Setelah mahasiswa booking, buka `/dashboard/roster` dengan akun pengurus dan muat peserta.

Endpoint mobile menggunakan kontrak di docs/api.md. Endpoint pengurus lama menggunakan Unix seconds. Untuk akun legacy yang belum memiliki rekaman consent dan verifikasi, login ditolak.

Pengurus masuk di `/dashboard` untuk mengelola profil, tim, kegiatan, sesi, dan hasil. Fasilitator membuka `/dashboard/roster` saat sesi berlangsung. Setelah memperbarui kode, jalankan `python -m flask --app app init-db` untuk menyiapkan tabel. Jalankan `python -m flask --app app send-pending-mail` secara berkala dengan konfigurasi SMTP yang sama dengan OTP. Pembatalan langsung masuk ke notifikasi aplikasi dan antrean email.


## Deploy Flask ke Vercel

Impor repo dengan **Root Directory** `backend`, **Framework Preset** `Flask`,
dan **Production Branch** `main`. Biarkan build dan output memakai default.
Tambahkan variabel berikut di environment yang akan dipakai.

- `DATABASE_URL` berisi URI PostgreSQL dengan TLS dari Supabase. Pakai Transaction
  Pooler untuk Function. Pisahkan database Preview dan Production kalau keduanya dipakai.
- `SMTP_HOST`, `SMTP_PORT` (default `587`), `SMTP_USER`, `SMTP_PASSWORD`, dan
  `SMTP_FROM` memakai kredensial pengirim yang mendukung STARTTLS.
- `CRON_SECRET` berisi string acak dan panjang untuk mengautentikasi panggilan Vercel Cron.

Inisialisasi tabel sekali sebelum smoke test. Dari folder `backend` dengan dependensi
terpasang, set `DATABASE_URL` di terminal ke URI Supabase Direct atau Session Pooler
untuk database tujuan, lalu jalankan perintah berikut. Ulangi `init-db` saat ada
perubahan skema. Perintah ini menyiapkan skema dan tidak mengimpor isi SQLite lama.

```powershell
.venv/Scripts/python -m flask --app app init-db
```

Setelah deploy, buka `/api/health` untuk cek koneksi dan tabel, `/dashboard` untuk
login pengurus, dan `/assets/dashboard.js` untuk cek aset. Daftar dan verifikasi akun
pengurus, lalu jalankan `flask --app app add-org "Nama UKM" email-pengurus` dengan URI
database yang sama. Flutter memakai origin HTTPS Vercel tanpa akhiran `/api`.

Vercel Production Cron memanggil `GET /api/internal/cancellation-mail` sekali sehari
pukul 00.00 UTC dan mengirim maksimal lima email per panggilan. Jadwal ini bisa
dideploy di Hobby, yang menjalankan cron dalam rentang satu jam. Untuk pengiriman
lebih cepat di Hobby, panggil endpoint dari scheduler eksternal dengan header
`Authorization: Bearer <CRON_SECRET>`, atau jalankan `flask --app app send-pending-mail`
dengan env database dan SMTP. Pada Pro, interval cron juga bisa dipersingkat di
`vercel.json`. Notifikasi di aplikasi tetap tercatat langsung saat sesi dibatalkan.

Tes konkurensi Postgres membuat skema sementara. Set `UNITRY_TEST_POSTGRES_URL`
ke database pengujian yang user-nya boleh membuat skema, lalu jalankan
`python -m unittest discover -s backend -v` dari root repo.

## Moderasi provider

Jalankan `init-db` setelah upgrade lalu gunakan CLI dari lingkungan admin dengan
database tujuan yang sama dengan deployment.

- `flask --app app add-org --pending "Nama UKM" email-pengurus` menyiapkan provider yang belum terlihat oleh mahasiswa. Provider yang langsung dibuat admin tetap dianggap terverifikasi secara default.
- `flask --app app moderate-provider 1 verified` menampilkan provider. Ganti `verified` dengan `hidden` untuk menyembunyikannya dari katalog dan rekomendasi, serta menutup booking baru. Tiket yang sudah ada tetap dapat dibuka.
- `flask --app app list-activity-reports` menampilkan laporan terbuka tanpa identitas pelapor.
- `flask --app app review-activity-reports 1` menandai semua laporan kegiatan itu sebagai ditinjau. Laporan baru membuka kembali antrean kegiatan tersebut.

## Lapisan AI (Persona dan Peta Jalur)

File: `llm.py` (satu pintu ke penyedia, kompatibel OpenAI), `ai_routes.py` (Blueprint), `persona_rules.py` dan `path_rules.py` (cadangan berbasis aturan), `schema.sql` (tabel dibuat lewat init-db dan data pribadi dihapus bersama akun), data di `data/persona/` dan `data/itb/pathways.json`. Kontrak di `docs/api.md` bagian "Lapisan AI v3".

Isi env sesuai `backend/.env.example`. Untuk Gemini cukup `GEMINI_API_KEY`; model bawaannya `gemini-3.5-flash-lite`. Yang bisa diatur: `LLM_API_KEY`, `LLM_MODEL`, `LLM_BASE_URL` (bawaan endpoint OpenAI-compatible Gemini), `LLM_TIMEOUT_SECONDS`, `LLM_DAILY_BUDGET_CALLS`. Tanpa kunci, semuanya tetap jalan dengan versi berbasis aturan (`source: "fallback"`). Batas: Persona 3/hari, refresh Jalur 5/hari per pengguna, ditambah plafon panggilan AI global per hari. Log hanya mencatat metadata, tidak pernah isi prompt atau jawaban.

## CI

Workflow `.github/workflows/backend.yml` menjalankan tes backend dengan PostgreSQL saat ada pull request atau push ke `main` yang mengubah `backend/`. Jalankan `python -m unittest discover -s backend -v` dari root repo untuk hasil yang sama secara lokal.

## Keamanan

- `POST /api/orgs/{id}/caption-draft` (`{caption}`) membaca caption acara (mis. dari Instagram) menjadi isian formulir: judul, tanggal, jam mulai dan selesai, lokasi, kampus, kuota, biaya, dan tautan https. Hanya aturan (`caption_parser.py`), tanpa AI dan tanpa layanan luar, dan tidak menyimpan apa pun: dashboard mengisi formulir lalu pengurus yang memeriksa dan menyimpan. Prinsipnya tanggal yang salah lebih buruk daripada tanggal kosong, jadi bila ada beberapa tanggal atau jam berbeda tanpa label yang jelas, atau hari tidak cocok dengan tanggalnya, bidang itu dikosongkan dan kandidatnya dikembalikan bersama peringatan. Jam WITA dan WIT diubah ke WIB. Hanya `owner` dan `staff`.
- Salah kata sandi delapan kali dalam 15 menit mengunci pengecekan sandi akun itu (login dan penghapusan akun) dan mengembalikan 429 dengan `Retry-After`. Hitungan disimpan di tabel `auth_throttle`, jadi jalankan `init-db` setelah upgrade.
- Pendaftaran yang belum terverifikasi tidak memblokir pemilik email yang sebenarnya. Mendaftar ulang mengganti kata sandi dan mengirim OTP baru. Login SSO ITB ke akun yang belum terverifikasi mengubah akun itu menjadi hanya-SSO, sehingga kata sandi yang dipasang orang lain tidak berlaku.
- Akun yang dibuat lewat SSO tidak punya kata sandi. `DELETE /api/me/account` untuk akun itu meminta `{"confirm_email": "<email akun>"}`.
- Isi `PUBLIC_BASE_URL` (misalnya `https://unitry.vercel.app`) di production supaya alamat callback SSO tidak bergantung pada header Host.
- Halaman `/dashboard`, `/dashboard/roster`, dan callback SSO memakai Content-Security-Policy ketat. Semua respons membawa `nosniff`, `X-Frame-Options: DENY`, dan `Referrer-Policy: no-referrer`. Respons `/api/` tidak boleh disimpan cache bersama.
- Sesi lebih dari 3 hari, mulai setelah tahun 2100, atau berkuota di atas 100000 ditolak. Error tak terduga selalu berbentuk JSON `{"error": ...}`.
- Build rilis mobile wajib diberi `--dart-define=API_BASE_URL=https://...`.
- Topik kegiatan dibakukan lewat `topics.py`: "Robot", "robotik", dan "drone" disimpan sebagai `robotika`, sedangkan topik di luar daftar tetap diterima dan hanya dirapikan. Pencocokan rekomendasi membandingkan nama baku, jadi minat lama yang berupa teks bebas tetap cocok. Saran topik ada di `GET /api/topics` dan di kolom topik dashboard.
- Akun demo publik (`demo@mahasiswa.itb.ac.id`, bisa diganti lewat `DEMO_EMAIL`): `python -m flask --app app ensure-demo-user --password <sandi>` membuat atau mereset akun terverifikasi lengkap dengan profil. Kredensialnya ditampilkan di layar masuk app, jadi akun ini tidak bisa dihapus atau ditarik persetujuannya (403), dan pendaftaran aktifnya dibatasi 3 supaya tidak menghabiskan kuota mahasiswa lain. Jalankan ulang perintah itu untuk mereset sandi atau membuka kunci login.


## Rilis backend v3

Dari direktori backend, arahkan DATABASE_URL ke database tujuan, jalankan
`python -m flask --app app init-db` lalu `python -m flask --app app seed-trial-lessons`.
Keduanya aman diulang. Jalankan migrasi sebelum mengalihkan trafik ke fungsi baru.
Uji endpoint publik /api/trial-lessons (empat kelas), lalu pakai akun staging untuk mencoba satu kelas dua kali dan cek satu stempel Trial.

Setel GEMINI_API_KEY (atau LLM_API_KEY) per lingkungan. LLM_MODEL opsional. Batas pengeluaran diatur di dasbor penyedia.
Untuk rotasi, pasang kunci proyek pengganti di Vercel, redeploy, lakukan satu tes dengan consent di staging, baru cabut kunci lama.
LLM_TIMEOUT_SECONDS bawaan 12 detik. Batasi di bawah durasi fungsi (60 detik).
Kuota per pengguna dan anggaran panggilan dihitung per hari WIB. Setiap upaya HTTP termasuk retry memesan anggaran sendiri.
Pantau 429, laju fallback, dan peringatan timeout melalui log Vercel.
ai_meter menyimpan jumlah respons, token masuk/keluar dan latensi kumulatif per pengguna/hari/model.
Estimasi biaya = (input_tokens ? tarif input per juta + output_tokens ? tarif output per juta) / 1.000.000.
Gunakan tarif model yang berlaku dan tagihan penyedia untuk biaya aktual. Log aplikasi tidak memuat isi prompt.
