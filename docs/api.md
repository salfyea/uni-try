# Kontrak API UniTRY (mobile)

> **Status: DRAF**, menunggu persetujuan Danar. Perubahan lewat PR berlabel `kontrak` (lihat `docs/ATURAN_KERJA.md`).

## Konvensi

- Prefix `/api`, JSON, field `snake_case`.
- Waktu ISO 8601 UTC: `"2026-12-03T09:00:00Z"`. Aplikasi menampilkan WIB.
- Auth: header `Authorization: Bearer <token>`. Registrasi, verifikasi, kirim ulang OTP, dan login dapat diakses sebelum login. Logout memerlukan token.
- Error: `{"error": "pesan Bahasa Indonesia"}` dengan 400 input salah, 401 belum login/token tidak berlaku, 403 tidak berwenang, 404 tidak ada, 409 konflik.
- Daftar dikembalikan sebagai array. Field opsional bernilai `null`, tidak dihilangkan.

## Objek

```jsonc
// Profile
{"interests": ["desain"], "goals": ["teman-proyek"], "experience_level": "beginner",
 "campus": "ganesha", "max_duration_min": 60, "format_prefs": ["small_group", "offline"],
 "slots": [{"weekday": 1, "part": "sore"}]}
// experience_level: beginner | intermediate | advanced
// campus: ganesha | jatinangor | cirebon
// format_prefs: small_group | large_group | offline | online
// weekday: 0 (Senin) sampai 6 (Minggu); part: pagi | siang | sore | malam

// Tag
{"slug": "desain", "label": "Desain", "kind": "interest"}   // kind: interest | goal

// Organizer (path API: /providers)
{"id": 1, "type": "ukm", "name": "...", "description": "...", "category": "Seni",
 "cover_url": null, "join_url": "https://forms.gle/...", "oprec_until": "2026-12-20T16:59:59Z"}
// type: ukm | community

// Session
{"id": 10, "activity_id": 3, "starts_at": "2026-12-03T09:00:00Z", "ends_at": "2026-12-03T10:00:00Z",
 "campus": "ganesha", "location": "Labtek V", "capacity": 5, "remaining": 2,
 "facilitator": "Kak Rani", "status": "published", "cancel_reason": null,
 "waitlist_count": 0, "waitlist_position": null}
// capacity & remaining null = tanpa batas; status: published | cancelled

// Activity
{"id": 3, "provider": {"id": 1, "name": "...", "type": "ukm"}, "kind": "sprint",
 "title": "...", "description": "...", "expectations": "...", "requirements": "...",
 "level": "beginner", "duration_min": 45, "tags": ["ai"], "cost": 0,
 "bring_items": "Laptop", "dress_code": "", "sessions": [/* Session */]}
// kind: sprint | meetup; level: beginner | all | intermediate; cost dalam rupiah, 0 = gratis
```

## Endpoint

| Endpoint | Request | Sukses | Error |
|---|---|---|---|
| `POST /auth/register` | `{email, password, consent_version}` | 201 `{id, email}` | 400 domain bukan `@mahasiswa.itb.ac.id` atau `@ui.ac.id`, sandi < 8 |
| `POST /auth/verify` | `{email, code}` | 200 `{token, user: {id, email}}` | 400 kode salah/kedaluwarsa |
| `POST /auth/resend-otp` | `{email}` | 202 tanpa body, termasuk untuk alamat yang sudah aktif atau tidak terdaftar | 400 format salah, 429 terlalu sering (Retry-After dalam detik) |
| `POST /auth/login` | `{email, password}` | 200 `{token, user}` | 400 salah, 403 belum verifikasi, 429 terlalu banyak percobaan salah untuk akun itu (delapan kali dalam 15 menit, lihat Retry-After) |
| `POST /auth/logout` | | 204 | |
| `DELETE /me/consent` | | 204, catat penarikan dan cabut semua token | 401 |
| `DELETE /me/account` | `{password}` dengan token aktif | 204, hapus akun dan data pribadi, anonimkan sisa statistik kehadiran | 401 token atau kredensial salah |
| `GET /tags` | | `[Tag]` | |
| `GET /me/profile` | | `Profile` atau `null` | |
| `PUT /me/profile` | `Profile` | 204 | 400 |
| `GET /me/recommendations` | | `[{session, activity, score, reasons: [string]}]` (`activity` tanpa `sessions`) | |
| `GET /providers/{id}` | | `Organizer` + `activities: [Activity]` | 404 |
| `GET /activities?kind&q&tag&level&campus` | param opsional | `[Activity]` | |
| `GET /activities/{id}` | | `Activity` | 404 |
| `PUT /sessions/{id}/booking` | | 204 (idempoten) | 409 `sesi penuh` / `booking ditutup` |
| `DELETE /sessions/{id}/booking` | | 204 | 409 `booking ditutup` |
| `PUT /sessions/{id}/waitlist` | | 200 `{position}` (idempoten; 1 = terdepan) | 409 masih ada kursi / sudah terdaftar / booking ditutup / antrean penuh (50), 404 sesi tidak ada |
| `DELETE /sessions/{id}/waitlist` | | 204 (idempoten) | |
| `GET /me/waitlist` | | `[{session, activity, position}]`, hanya sesi mendatang | |
| `GET /oprec` | | `[{provider: {id, name, type}, category, join_url, oprec_until}]`, tenggat terdekat dulu; publik | |
| `GET /me/bookings` | | `[{session, activity, status, attended_at, reflection_done}]` | |
| `POST /sessions/{id}/checkin` | `{code}` | 200 `{attended_at}` (idempoten) | 400 kode tidak valid, 403 belum booking |
| `PUT /sessions/{id}/reflection` | `{fit_clarity, note, next_step}` | 204 | 400, 403 belum hadir / sesi belum selesai |
| `GET /sessions/{id}/reflection` | | 200 `{fit_clarity, note, next_step}` milik pengguna atau `null` bila belum diisi | 403 belum hadir / sesi belum selesai, 404 sesi tidak ada |
| `GET /open-houses` | | `[{id, title, starts_at, ends_at, location, campus, booths, visited}]`, yang berlangsung atau akan datang | 401 |
| `GET /open-houses/{id}` | | Seperti di atas ditambah `booth_list: [{id, provider: {id, name, type}, category, visited, interested}]` | 404 |
| `GET /booths/{id}/qr` | | `{image}`, QR booth yang berganti tiap 20 detik; hanya tim unit | 403, 409 di luar jam acara |
| `POST /booths/{id}/visit` | `{code}` | 200 `{visited_at, booth: {id, name, open_house}}` (idempoten) | 400 kode tidak valid, 409 di luar jam acara, 429 |
| `PUT/DELETE /booths/{id}/interest` | | 204; "tertarik" berarti mahasiswa setuju emailnya dilihat unit itu | 409 belum memindai booth |
| `GET /booths/{id}/leads` | | `{visits, interested, leads: [{email, at}]}`, hanya yang menyatakan tertarik; owner/staff unit | 403 |
| `GET /me/booths` | | `[{id, org: {id, name}, open_house: {id, title, starts_at, ends_at}}]`, booth milik unit yang kukelola | |
| `GET /me/booth-visits` | | `[{booth_id, open_house_id, open_house, provider: {id, name}, category, visited_at, interested}]` | |
| `GET /sessions/{id}/buddies` | | `{mine, others, others_count}`; `others` baru terisi setelah kamu membuat kartu sendiri: `[{id, alias, note, state: none/sent/received/matched, request_id, contact}]`, `contact` hanya terisi bila `matched` | 403 belum terdaftar / akun demo, 409 sesi selesai |
| `PUT /sessions/{id}/buddy` | `{alias (maks 24), note? (maks 80), contact? (maks 40)}` | 204; alias dan catatan tidak boleh memuat tautan, email, atau nomor telepon | 400, 403, 409 |
| `DELETE /sessions/{id}/buddy` | | 204 (idempoten); menarik kartu beserta ajakan dan pasangan | |
| `POST /buddy/posts/{id}/request` | | 201 `{id}` | 400 diri sendiri, 404, 409 belum punya kartu / sudah ada ajakan, 429 maks 5 menunggu |
| `PUT /buddy/requests/{id}` | `{accept: bool}` | 204; penolakan tidak diberitahukan ke pengaju | 404, 409 sudah dijawab |
| `POST /buddy/posts/{id}/report` | | 204; tiga pelapor berbeda menyembunyikan kartu | 400 kartu sendiri |
| `GET /me/buddy` | | `{matches: [{session_id, activity_title, starts_at, alias, contact}], incoming: [{id, session_id, activity_title, alias, note}]}` | |
| `GET /me/passport` | | `[{session_id, activity_title, provider_name, category, attended_at}]` | |
| `GET /me/notifications` | | `[{id, kind, session_id, message, created_at, read}]` | |
| `PUT /me/notifications/{id}/read` | | 204, termasuk jika sudah dibaca | 404 ID tidak ditemukan atau milik pengguna lain |
| `POST /events` | `{type: "view_activity", activity_id}` | 204 | |
| `POST /reports` | `{activity_id, reason}` | 201 | 400 alasan kosong |

- Booking `status`: `booked | cancelled`. `fit_clarity`: 1 sampai 5 (wajib untuk sprint, `null` untuk meetup).
- `next_step`: `join | another_session | explore | undecided | come_again`.
- Notifikasi `kind`: `cancelled | changed | reminder | promoted`. `promoted` berarti kamu naik dari daftar tunggu dan sudah terdaftar; `session_id` menunjuk ke tiketnya.
- Daftar tunggu: hanya untuk sesi penuh. Saat satu kursi kosong (booking dibatalkan atau akun dihapus), antrean terdepan otomatis didaftarkan dalam transaksi yang sama dan diberi notifikasi `promoted`. Sesi dibatalkan memberi tahu antrean lalu mengosongkannya. Objek sesi membawa `waitlist_count` dan `waitlist_position` (null bila pengguna tidak mengantre).
- **QR check-in** berisi teks `unitry:checkin:<session_id>:<code>`; kode berganti tiap 20 detik.

## Usulan untuk review integrasi

- Kirim ulang OTP membatalkan kode sebelumnya ketika kode pengganti diterbitkan. Aplikasi menunggu sesuai header `Retry-After` saat menerima 429.
- Setelah penarikan consent, login mengembalikan 403 (`Persetujuan akun sudah ditarik.`). Tidak ada jalur menghapus akun tanpa masuk: penghapusan hanya lewat `DELETE /me/account` saat pengguna masih masuk.
- Update refleksi memakai PUT yang sama dan mengganti jawaban sebelumnya untuk satu booking. Membuka kembali formulir memakai GET. Revisi mempertahankan satu stempel dan satu refleksi dalam funnel.
- Pada jadwal, tampilkan “Tidak hadir” jika booking masih `booked`, sesi tidak dibatalkan, `attended_at` bernilai null, dan waktu sudah melewati `ends_at + 30 menit`. Saat absensi manual tercatat, gunakan nilai `attended_at` terbaru. Nilai status booking tetap kompatibel dengan Flutter.
- Check-in Sprint dan Kumpul berkuota memerlukan booking aktif. Pada Kumpul tanpa kuota, check-in valid membuat booking serta mencatat hadir dalam satu transaksi. Retry mengembalikan waktu kehadiran pertama. Sesi dibatalkan menolak check-in. Kode terikat sesi, diterima untuk interval sekarang atau satu interval sebelumnya dalam rentang 15 menit sebelum mulai sampai 30 menit setelah selesai.

- `DELETE /me/account` menerima `{password}`. Akun yang dibuat lewat SSO ITB tidak punya kata sandi, jadi mereka mengirim `{confirm_email}` berisi email akunnya. Salah berulang mengembalikan 429.

## Lapisan AI v3 (Gelombang 1, PR berlabel `kontrak`)

Semua butuh token kecuali `GET /persona/questions`. Tanpa `LLM_API_KEY`, consent AI, atau saat AI gagal/plafon habis, server memakai versi berbasis aturan dan menandainya `source: "fallback"`. AI hanya memilih dari kandidat yang disiapkan server; tanggal dan status oprec selalu dari data.

| Endpoint | Request | Sukses | Error |
|---|---|---|---|
| `GET /persona/questions` | | `{version, scenarios: [{id, depth: quick\|deep, text, options: [{id, label, signal}]}], open: [{id, prompt}]}` | |
| `PUT /me/ai-consent` | | 204 | 401 |
| `DELETE /me/ai-consent` | | 204, menghapus hasil Persona dan Jalur yang berasal dari AI; hasil berbasis aturan dan status langkah tetap | 401 |
| `POST /me/persona` | `{version, depth, signals: {sinyal: jumlah}, open?: {id: teks <=280}, use_ai: bool}` | 201 Persona. AI hanya dipakai bila `use_ai` true **dan** consent tersimpan; selain itu versi aturan (bukan 403) | 400, 429 + `Retry-After` (3/hari) |
| `GET /me/persona` | | Persona terbaru atau `null` | |
| `DELETE /me/persona` | | 204 | |
| `GET /me/path` | | Path atau `null` | |
| `POST /me/path/refresh` | `{trials?: [{lesson_id, tags, rating}]}` | 200 Path | 400, 429 + `Retry-After` (5/hari) |
| `PUT /me/path/steps/{key}` | `{state: saved\|done\|dismissed}` | 204 | 400, 404 |
| `DELETE /me/path` | | 204 | |

- **Persona:** `{id, name, summary, strengths, watch_outs, environments, roles: [{label, why}], suggested_tags, matches: [{kind: unit\|activity, ref, name, reason}], source: ai\|fallback, question_version, depth, model?, id, created_at}`. `name` diambil dari data server, bukan tulisan AI. Jawaban terbuka tidak pernah di-cache. `ref` unit = id katalog ITB, `ref` activity = id kegiatan sebagai teks (dibuka di `/activities/{ref}`).
- **Path:** `{generated_at, source, focus, basis: {stamps, reflections, persona, trials}, stages: [{stage: now\|semester\|year, title, steps: [{key, kind: activity\|unit\|committee\|trial, ref, title, why: [teks], when, reliability: terverifikasi\|perlu_konfirmasi, guide_id, sources, state: open\|saved\|done\|dismissed}]}]}`. Tanpa riwayat: satu tahap `now` berjudul "Mulai dari sini". Langkah `activity` memakai `ref` = id kegiatan (`when` = mulai sesi terdekat), `unit` memakai id katalog atau `org-{id}` untuk penyelenggara UniTRY, `trial` memakai `ref` = tag topik (`umum` bila belum ada minat).
- `trials` di body refresh bersifat sementara sampai endpoint trial server (D3/D4). Alasan dari AI di Jalur ditambahkan setelah alasan dari data dan tidak boleh berisi angka.

### Trial Class (backend v3)

| Metode dan path | Akses | Hasil |
| --- | --- | --- |
| GET /api/trial-lessons?q=&tag= | Publik | Ringkasan kelas tanpa steps |
| GET /api/trial-lessons/{id} | Login | Kelas lengkap, 404 jika tidak ditemukan |
| PUT /api/trial-lessons/{id}/attempt | Login | Kirim rating integer 1?5, signals berupa objek hitungan dan note opsional maksimal 280 karakter. 204. Pengiriman ulang memperbarui isi dan mempertahankan waktu selesai pertama. |
| GET /api/me/trial-attempts | Login | Daftar lesson_id, rating, finished_at milik pemanggil |
| GET /api/me/passport?include=trial | Login | Stempel sesi dengan kind=stamp dan stempel kelas dengan kind=trial serta lesson_id. Tanpa parameter hanya stempel sesi. |

Setiap langkah boleh membawa `label` (nama pendek, maksimal 24 karakter) dan `stage: {kind, title, task, tip}` dengan `kind` salah satu dari `problem`, `declutter`, `focus`, `contrast`, `sun`, `recap`. Keduanya opsional: aplikasi yang belum mengenalnya menampilkan langkah biasa.

Consent AI v2 diperlukan untuk mengirim data ke penyedia. Versi pertanyaan lama menghasilkan 400 dan klien dapat memuat ulang GET /api/persona/questions. Jika kuota habis, respons 429 menyertakan Retry-After dalam detik.
