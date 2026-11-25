# Kontrak API UniTRY (mobile)

> **Status: DRAF**, menunggu persetujuan Danar. Perubahan lewat PR berlabel `kontrak` (lihat `docs/ATURAN_KERJA.md`).

## Konvensi

- Prefix `/api`, JSON, field `snake_case`.
- Waktu ISO 8601 UTC: `"2026-12-03T09:00:00Z"`. Aplikasi menampilkan WIB.
- Auth: header `Authorization: Bearer <token>`. Semua endpoint butuh token kecuali `auth/*`.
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
 "facilitator": "Kak Rani", "status": "published", "cancel_reason": null}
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
| `POST /auth/register` | `{email, password, consent_version}` | 201 `{id, email}` | 400 domain bukan `@mahasiswa.itb.ac.id`, sandi < 8 |
| `POST /auth/verify` | `{email, code}` | 200 `{token, user: {id, email}}` | 400 kode salah/kedaluwarsa |
| `POST /auth/login` | `{email, password}` | 200 `{token, user}` | 400 salah, 403 belum verifikasi |
| `POST /auth/logout` | | 204 | |
| `GET /tags` | | `[Tag]` | |
| `GET /me/profile` | | `Profile` atau `null` | |
| `PUT /me/profile` | `Profile` | 204 | 400 |
| `GET /me/recommendations` | | `[{session, activity, score, reasons: [string]}]` (`activity` tanpa `sessions`) | |
| `GET /providers/{id}` | | `Organizer` + `activities: [Activity]` | 404 |
| `GET /activities?kind&q&tag&level&campus` | param opsional | `[Activity]` | |
| `GET /activities/{id}` | | `Activity` | 404 |
| `PUT /sessions/{id}/booking` | | 204 (idempoten) | 409 `sesi penuh` / `booking ditutup` |
| `DELETE /sessions/{id}/booking` | | 204 | 409 `booking ditutup` |
| `GET /me/bookings` | | `[{session, activity, status, attended_at, reflection_done}]` | |
| `POST /sessions/{id}/checkin` | `{code}` | 200 `{attended_at}` (idempoten) | 400 kode tidak valid, 403 belum booking |
| `PUT /sessions/{id}/reflection` | `{fit_clarity, note, next_step}` | 204 | 400, 403 belum hadir / sesi belum selesai |
| `GET /me/passport` | | `[{session_id, activity_title, provider_name, category, attended_at}]` | |
| `GET /me/notifications` | | `[{id, kind, session_id, message, created_at, read}]` | |
| `POST /events` | `{type: "view_activity", activity_id}` | 204 | |
| `POST /reports` | `{activity_id, reason}` | 201 | 400 alasan kosong |

- Booking `status`: `booked | cancelled`. `fit_clarity`: 1 sampai 5 (wajib untuk sprint, `null` untuk meetup).
- `next_step`: `join | another_session | explore | undecided | come_again`.
- Notifikasi `kind`: `cancelled | changed | reminder`.
- **QR check-in** berisi teks `unitry:checkin:<session_id>:<code>`; kode berganti tiap 20 detik.
