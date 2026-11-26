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

Daftarkan dan verifikasi satu akun pengurus lewat aplikasi. Pada shell service jalankan `python -m flask --app app seed-demo alamat-pengurus`. Perintah bisa diulang dan mempertahankan booking yang sudah ada. Jalankan Flutter dengan USE_MOCK=false dan API_BASE_URL berisi origin HTTPS service. Setelah mahasiswa booking, buka `/dashboard/roster` dengan akun pengurus dan muat peserta.

Endpoint mobile menggunakan kontrak di docs/api.md. Endpoint pengurus lama menggunakan Unix seconds. Untuk akun legacy yang belum memiliki rekaman consent dan verifikasi, login ditolak.

Pengurus masuk di `/dashboard` untuk mengelola profil, tim, kegiatan, sesi, dan hasil. Fasilitator membuka `/dashboard/roster` saat sesi berlangsung. Setelah memperbarui kode, jalankan `python -m flask --app app init-db` untuk menyiapkan tabel. Jalankan `python -m flask --app app send-pending-mail` secara berkala dengan konfigurasi SMTP yang sama dengan OTP. Pembatalan langsung masuk ke notifikasi aplikasi dan antrean email.
