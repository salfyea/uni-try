# Catatan Keputusan

Format: tanggal, keputusan, alasan, siapa yang memutuskan.

## 2026-11-30: Cukup GEMINI_API_KEY
- **Keputusan:** di endpoint Google, backend menerima `GEMINI_API_KEY` bila `LLM_API_KEY` kosong, dan memakai `gemini-3.5-flash-lite` bila `LLM_MODEL` kosong.
- **Alasan:** kunci di Vercel sudah bernama `GEMINI_API_KEY`. Model dipilih karena berstatus stabil dan paling hemat di dokumentasi Google per 30 Nov.
- **Diminta oleh:** salfyea; model dipilih saat implementasi. **Menunggu PM:** konfirmasi model, batas pengeluaran, dan tier. Menurut halaman harga Google, data di tier gratis dipakai untuk memperbaiki produk, dan layar persetujuan AI belum menyebut hal itu.

## 2026-11-29: Backend v3 diambil alih Danar

Skema Trial, Persona dan Jalur dibuat oleh satu perintah init-db. Data per pengguna mengikuti penghapusan akun melalui foreign key. Consent AI versi v2 diperlukan untuk pemrosesan luar. Passport lama hanya membaca stempel sesi; klien yang mendukung Trial meminta include=trial.

## 2026-11-29: Penyedia AI dan kunci
- **Keputusan:** penyedia Gemini (keputusan PM 25 Nov) lewat endpoint kompatibel OpenAI di `llm.py`, tanpa dependensi baru. Model, kunci, dan plafon diatur env (`LLM_MODEL`, `LLM_API_KEY`, `LLM_DAILY_BUDGET_CALLS`). Kunci hanya di environment variable server, tidak pernah di app atau repo.
- **Status:** model dan batas pengeluaran bulanan **menunggu PM**. Selama kunci kosong, Persona dan Jalur memakai versi berbasis aturan (`source: "fallback"`).
- **Privasi:** jawaban pengguna dikirim ke penyedia luar hanya setelah consent AI khusus (`PUT /me/ai-consent`); prompt tanpa email, nama, atau id pengguna; log hanya metadata.

## 2026-11-29: Persona tanpa consent AI
- **Keputusan:** `POST /me/persona` tanpa consent AI mengembalikan Persona versi aturan (201, `source: "fallback"`) tanpa memanggil AI, bukan 403. Sejak review: AI juga butuh `use_ai: true` di permintaan, jadi "Nanti saja" tidak pernah memakai AI walau consent lama masih tersimpan.
- **Alasan:** brief 2.3, "bila ditolak, Persona memakai versi berbasis aturan".

## 2026-11-29: Trial Class di Gelombang 1
- **Keputusan:** isi kelas berupa aset app, percobaan disimpan di perangkat dan dihapus saat keluar akun. Ringkasan percobaan dikirim klien di body `POST /me/path/refresh`.
- **Alasan:** endpoint trial server adalah D3 (Danar). Diganti ke server setelah D3/D4.
