# Catatan Keputusan

Format: tanggal, keputusan, alasan, siapa yang memutuskan.

## 2026-11-29: Pengecualian wilayah backend untuk Gelombang 1 (brief v3, 5.0)
- **Keputusan:** Alfredo boleh menambah file baru di `backend/` untuk lapisan AI tipis: `llm.py`, `ai_routes.py` (Blueprint), `persona_rules.py`, `path_rules.py`, `ai_schema.sql`, `data/persona/*`, `data/itb/pathways.json`, `.env.example`, serta tiga baris `register_blueprint` di akhir `app.py`. Route dan tabel lama tidak diubah.
- **Alasan:** Danar baru masuk di Gelombang 2; file terpisah menghindari konflik. Tabel AI dibuat otomatis oleh blueprint dari `ai_schema.sql` dan memakai `ON DELETE CASCADE` ke `users`, jadi `erase_account` menghapusnya tanpa diubah.
- **Pemutus:** brief v3 (PM), dicatat Alfredo. Dihapus setelah Danar menggabungkannya (D1).

## 2026-11-29: Penyedia AI dan kunci
- **Keputusan:** penyedia Gemini (keputusan PM 25 Nov) lewat endpoint kompatibel OpenAI di `llm.py`, tanpa dependensi baru. Model, kunci, dan plafon diatur env (`LLM_MODEL`, `LLM_API_KEY`, `LLM_DAILY_BUDGET_CALLS`). Kunci hanya di environment variable server, tidak pernah di app atau repo.
- **Status:** model dan batas pengeluaran bulanan **menunggu PM**. Selama kunci kosong, Persona dan Jalur memakai versi berbasis aturan (`source: "fallback"`).
- **Privasi:** jawaban pengguna dikirim ke penyedia luar hanya setelah consent AI khusus (`PUT /me/ai-consent`); prompt tanpa email, nama, atau id pengguna; log hanya metadata.

## 2026-11-29: Persona tanpa consent AI
- **Keputusan:** `POST /me/persona` tanpa consent AI mengembalikan Persona versi aturan (201, `source: "fallback"`) tanpa memanggil AI, bukan 403.
- **Alasan:** brief 2.3, "bila ditolak, Persona memakai versi berbasis aturan".

## 2026-11-29: Trial Class di Gelombang 1
- **Keputusan:** isi kelas berupa aset app, percobaan disimpan di perangkat. Ringkasan percobaan dikirim klien di body `POST /me/persona` dan `POST /me/path/refresh`.
- **Alasan:** endpoint trial server adalah D3 (Danar). Diganti ke server setelah D3/D4.
