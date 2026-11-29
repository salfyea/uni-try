# Serah Terima Gelombang 1 ke Danar (v3)

Ringkas, satu halaman. Detail kontrak: `docs/api.md` bagian "Lapisan AI v3". Alasan keputusan: `docs/DECISIONS.md`.

## Yang sudah jadi
- **Mobile:** Trial Class + Tri Code (4 kelas), Tri Quest (pintu masuk pengguna baru), Persona (cepat dan dalam), Peta Jalur, Beranda "Langkah berikutnya", stempel Trial dan XP kecil (3 XP, maks 5 kelas).
- **Backend (pengecualian wilayah):** `llm.py`, `ai_routes.py`, `persona_rules.py`, `path_rules.py`, `ai_schema.sql`, `data/persona/*.json`, `data/itb/pathways.json`, `.env.example`, tiga baris `register_blueprint` di akhir `app.py`. Tes: `test_ai_persona.py`, `test_ai_path.py`.

## Yang masih sementara (untuk diambil alih)
| Hal | Sekarang | Seharusnya (tugas brief) |
|---|---|---|
| Kelas Trial | aset app `mobile/assets/trial/lessons.json` | tabel `trial_lessons` + seed + validasi (D3) |
| Percobaan Trial | `LocalStore` di perangkat (dihapus saat keluar akun); ringkasan dikirim di body `POST /me/path/refresh` | `PUT /trial-lessons/{id}/attempt`, `GET /me/trial-attempts`, `kind: "trial"` di Passport (D3, D4) |
| Tabel AI | `ai_schema.sql`, dibuat oleh `before_request` blueprint | pindah ke `schema.sql`/`init-db`, hapus pengecualian di DECISIONS (D1, D2) |
| Cache Persona | tabel `ai_cache` berdasarkan hash jawaban + kandidat | tinjau masa simpan dan ukuran (D6) |

## Utang teknis yang diketahui
- `ensure_tables` mengeksekusi `ai_schema.sql` sekali per proses per database; di Vercel artinya sekali per cold start.
- Tahap "pimpin" di `pathways.json` sengaja belum dimuat sampai PM memutuskan (brief keputusan 5).
- Unit HMPS di jalur desain hanya untuk mahasiswa prodi terkait; catatannya tampil di langkah.
- Langkah jalur jenis `unit` katalog membuka `/directory` umum, belum ke panduan spesifik `guide_id`.
- `erase_account` tidak diubah; data AI hilang lewat `ON DELETE CASCADE`. Tes privasi lintas tabel AI masih perlu ditambah (D5).

## Biaya dan kunci AI
- Kunci belum dipasang. Model dan batas pengeluaran bulanan menunggu PM.
- Pengaman biaya: 3 Persona dan 5 refresh Jalur per pengguna per hari, `LLM_DAILY_BUDGET_CALLS` global (bawaan 200), cache Persona, satu retry. Belum ada metrik biaya per pengguna (D6).

## Yang belum dikerjakan di Gelombang 1 (perlu device/akun)
- Build ulang web ke `backend/public/app`, APK uji, pembaruan landing, uji ke 5 sampai 10 mahasiswa.
