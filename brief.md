# ClubSprint — Product Brief

**Temukan komunitas. Coba kegiatannya. Tentukan langkah berikutnya.**

Dokumen diskusi tim · 24 November 2026  
Status: konsep awal; kebutuhan pengguna dan dampak produk belum divalidasi lewat pilot lokal.

## 1. Ide dalam satu menit

ClubSprint membantu mahasiswa menemukan dan mencoba organisasi kampus melalui **Sprint**: aktivitas pengenalan singkat, ramah pemula, dan dipandu anggota komunitas sebelum peserta memutuskan untuk bergabung.

Contoh: mahasiswa yang tertarik AI tetapi belum yakin dengan kemampuan coding-nya dapat mengikuti sesi mini-project bersama mentor. Setelah mencoba, ia bisa memilih mengikuti kegiatan berikutnya, mencari tahu keanggotaan, atau mencoba komunitas lain.

Alur utamanya:

**Isi minat dan tujuan → temukan Sprint yang cocok → pesan slot → ikut kegiatan → refleksi → pilih langkah berikutnya.**

Nilai yang ingin diuji: apakah pengalaman mencoba membantu mahasiswa melakukan partisipasi pertama dan memahami kecocokan komunitasnya?

## 2. Masalah yang ingin diselesaikan

Informasi organisasi dan acara dapat tersebar di direktori, media sosial, poster, dan grup percakapan. Namun, menemukan informasi belum tentu cukup untuk membuat mahasiswa berpartisipasi.

Ada empat hipotesis hambatan:

| Hambatan | Pertanyaan mahasiswa | Respons produk |
|---|---|---|
| Sulit menemukan kesempatan yang relevan | “Mana yang sesuai minat, tujuan, dan jadwalku?” | Rekomendasi dan filter kegiatan aktif. |
| Belum memahami pengalaman komunitas | “Sebenarnya mereka ngapain?” | Aktivitas percobaan yang mewakili kegiatan komunitas. |
| Ragu terhadap komitmen | “Harus sudah jago? Berapa banyak waktu yang dibutuhkan?” | Informasi level, durasi, persyaratan, dan ekspektasi yang jelas. |
| Sulit memulai interaksi | “Kalau datang sendiri, mulai kenalannya gimana?” | Fasilitator yang menyambut dan aktivitas dengan interaksi terarah. |

Keempat hambatan ini perlu diuji di kampus sasaran. Jangan mengasumsikan semua mahasiswa mengalaminya.

Dari sisi pengurus, produk harus mempermudah pembuatan kegiatan pengenalan, pengelolaan peserta, dan evaluasi hasilnya. Jika menambah terlalu banyak pekerjaan, organisasi mungkin tidak bersedia menggunakannya.

## 3. Pengguna utama

**Mahasiswa eksploratif:** tertarik mencoba komunitas, tetapi belum yakin tentang kemampuan, kecocokan, waktu, atau cara memulai interaksi.

**Pengurus organisasi:** ingin memperkenalkan aktivitas komunitas lewat pengalaman yang mudah disiapkan dan dikelola.

Pilot awal diusulkan berfokus pada satu kampus dengan 3–5 organisasi mitra. Ini usulan cakupan, belum komitmen mitra.

## 4. Hubungan dengan ClubHub

ClubHub menjadi referensi untuk penemuan klub dan pembaruan informasi acara. ClubSprint mengembangkan perjalanan pengguna hingga mencoba aktivitas dan mengambil keputusan setelahnya.

| Aspek | ClubHub sebagai referensi | Arah ClubSprint |
|---|---|---|
| Objek rekomendasi | Klub berdasarkan jurusan, kebutuhan, dan tujuan mahasiswa. | Sesi aktivitas yang relevan dan benar-benar dapat diikuti. |
| Penjelasan | Alasan klub cocok dengan pengguna. | Alasan aktivitas cocok, termasuk level, durasi, dan jadwal. |
| Eksplorasi | Direktori, filter, detail klub, dan peta konstelasi. | Daftar kegiatan dengan filter; peta dapat dieksplorasi sebagai opsi tampilan. |
| Informasi acara | Unggahan poster/PDF, ekstraksi AI, Dropbox, dan sumber resmi. | Mulai dari kegiatan yang diterbitkan pengurus; integrasi poster dapat menyusul. |
| Tindakan berikutnya | Melihat acara dan membuka tautan RSVP eksternal. | Memesan slot, hadir, refleksi, lalu memilih kegiatan atau keanggotaan lanjutan. |
| Interaksi sosial | Menemukan teman dengan minat beririsan disebut sebagai future vision. | Interaksi awal difasilitasi dalam Sprint; buddy matching masih opsional. |

Status ClubHub di atas berdasarkan dokumentasi dan bagian source utama yang diperiksa, bukan pengujian menyeluruh aplikasi live. **Fitur ClubSprint dalam dokumen ini masih usulan, belum tersedia di repo `uni-try`.**

Pendekatan mencoba klub sebelum bergabung juga sudah memiliki preseden, misalnya program Give it a Go di Imperial College Union. Karena itu, kita tidak mengklaim sebagai platform pertama. Pembeda yang ingin diuji adalah alur terhubung dari rekomendasi, percobaan, refleksi, hingga tindak lanjut.

## 5. Seperti apa Sprint?

Sprint adalah kegiatan pengenalan dengan:

- Durasi singkat; **20–60 menit merupakan asumsi awal**, bukan durasi optimal yang sudah terbukti.
- Tujuan dan aktivitas yang jelas.
- Level serta persyaratan yang diketahui sebelum mendaftar.
- Fasilitator yang memandu peserta baru.
- Kesempatan berinteraksi dengan anggota atau peserta lain.
- Kebebasan untuk mencoba tanpa kewajiban menjadi anggota.

Sprint harus berupa pengalaman eksplorasi yang sukarela. Jangan menggunakannya sebagai seleksi terselubung atau pekerjaan produktif gratis bagi calon anggota.

Contoh ilustratif, belum merupakan acara organisasi mitra:

| Komunitas | Contoh Sprint | Pengalaman peserta |
|---|---|---|
| AI / Data Science | Build Your First AI Mini-Project | Mencoba dataset dan model sederhana bersama mentor. |
| UI/UX | Redesign a Campus App Screen | Mengidentifikasi masalah layar dan berdiskusi tentang solusi. |
| Public Speaking | Three-Minute Storytelling | Menyusun cerita singkat dan menerima umpan balik suportif. |
| Lingkungan | Campus Waste Mapping | Mengamati masalah sampah dan menyusun ide aksi kelompok. |

## 6. Fitur dan prioritas

### Wajib untuk MVP

| Fitur | Perilaku minimum | Mengapa diperlukan |
|---|---|---|
| Onboarding mahasiswa | Mengisi minat, tujuan, dan ketersediaan; preferensi bisa diubah. | Menangkap kebutuhan dan batasan dasar pengguna. |
| Profil organisasi dan akses pengurus | Pengurus yang berwenang mengelola organisasi dan kegiatannya. | Menentukan siapa yang bertanggung jawab atas informasi dan sesi. |
| Pembuatan Sprint dan sesi | Judul, aktivitas, level, durasi, jadwal, lokasi, fasilitator, dan kapasitas. | Menghasilkan kegiatan yang dapat diikuti. |
| Discovery dan matching | Daftar kegiatan aktif, pencarian/filter, serta alasan kecocokan. | Membantu memilih kegiatan yang relevan dan memungkinkan untuk dihadiri. |
| Detail kegiatan | Ekspektasi, persyaratan, format, slot, dan penyelenggara terlihat jelas. | Membantu mahasiswa memahami apa yang akan dicoba. |
| Pendaftaran dan pembatalan | Memesan slot dengan kapasitas valid, menerima konfirmasi, dan membatalkan. | Mengubah ketertarikan menjadi rencana partisipasi. |
| Dashboard peserta dan check-in | Pengurus melihat peserta dan mengonfirmasi kehadiran. | Mendukung pelaksanaan serta pengukuran partisipasi nyata. |
| Refleksi dan langkah berikutnya | Pertanyaan singkat setelah hadir, lalu pilihan melanjutkan atau mencoba yang lain. | Menguji apakah pengalaman membantu pemahaman kecocokan. |

Rekomendasi awal cukup memakai aturan sederhana: saring sesi yang tersedia dan memenuhi batasan pengguna, lalu urutkan berdasarkan minat serta tujuan. Pengguna tetap dapat menjelajah manual.

### Setelah alur inti berjalan

- Pengingat otomatis dan waitlist.
- Template aktivitas yang bisa digunakan ulang.
- Experience Passport untuk riwayat mencoba dan catatan pribadi.
- Analitik organisasi: dilihat → didaftari → dihadiri → dilanjutkan.
- AI untuk membantu menyusun draft agenda dan merangkum feedback, dengan peninjauan pengurus.
- Unggah poster/PDF menjadi draft acara, disertai sumber asli dan konfirmasi informasi ambigu.

### Eksperimen lanjutan

- Peta konstelasi untuk mengeksplorasi hubungan tujuan, komunitas, dan kegiatan.
- Buddy matching untuk mahasiswa yang ingin datang bersama, dengan persetujuan pengguna.
- Personalisasi dari riwayat pengalaman dan integrasi banyak kampus.

Passport merupakan riwayat pengalaman, bukan sertifikasi kompetensi. Buddy matching dan peta konstelasi belum menjadi syarat keberhasilan MVP.

## 7. Dasar literatur untuk keputusan fitur

Referensi berikut mendukung kebutuhan atau pendekatan desain. Kolom penerapan adalah interpretasi untuk produk, bukan klaim bahwa penelitian tersebut menguji ClubSprint.

| Literatur | Temuan yang relevan | Penerapan pada produk | Batas bukti |
|---|---|---|---|
| **Purwanto dkk. (2024)** — Identifikasi Permasalahan Mahasiswa Evaluasi Semester Program Akademik dan Vokasi di ITS [1] | Alasan tidak berorganisasi mencakup kekhawatiran akademik, relevansi/manfaat yang kurang jelas, kurang percaya diri, dan kurang informasi. | Jelaskan manfaat, level, waktu, dan ekspektasi; bantu menemukan aktivitas relevan. | Konteks sampelnya khusus mahasiswa evaluasi semester di ITS, bukan seluruh mahasiswa Indonesia. |
| **Felfernig & Burke (2008)** — Constraint-based Recommender Systems [2] | Rekomendasi dapat menggunakan kebutuhan dan batasan eksplisit pengguna. | Saring jadwal, persyaratan, dan slot sebelum mengurutkan kecocokan. | Landasan pendekatan teknis; belum membuktikan dampak pada partisipasi kampus. |
| **Tintarev & Masthoff (2012)** — Evaluating the Effectiveness of Explanations for Recommender Systems [3] | Penjelasan memiliki tujuan berbeda; kepuasan dan kualitas keputusan tidak selalu bergerak searah. | Berikan alasan yang konkret dan dapat diperiksa, lalu uji pemahaman pengguna. | Personalisasi penjelasan tidak otomatis memperbaiki keputusan. |
| **Wang & Strong (1996)** — Beyond Accuracy [4] | Kualitas data mencakup relevansi, ketepatan waktu, kelengkapan, keterpahaman, dan aksesibilitas. | Tampilkan informasi acara yang mutakhir, statusnya, dan sumber yang bisa diperiksa. | Mendukung kebutuhan kualitas informasi, bukan keharusan memakai Dropbox. |
| **Kim dkk. (2022)** — OCR-Free Document Understanding Transformer [5] | Model dapat memahami dokumen visual dan mengekstrak informasi. | Poster/PDF dapat diubah menjadi draft data acara. | Kinerja pada poster kampus Indonesia perlu diuji tersendiri. |
| **Amershi dkk. (2019)** — Guidelines for Human-AI Interaction [6] | Panduan mencakup koreksi yang mudah, penjelasan perilaku, dan penanganan ketidakpastian. | Sediakan preview dan koreksi hasil AI; minta konfirmasi tanggal/jam ambigu. | Panduan interaksi umum, bukan jaminan akurasi ekstraksi. |
| **Burch dkk. (2019)** — Meta-analysis of Experiential Learning and Learning Outcomes [7] | Meta-analisis 89 studi dengan kelompok perlakuan dan kontrol menemukan hasil belajar lebih baik pada pembelajaran berbasis pengalaman. | Sprint berisi aktivitas nyata yang dipandu. | Belum membuktikan durasi Sprint tertentu atau peningkatan keputusan bergabung. |
| **Ryan & Deci (2000)** — Self-Determination Theory [8] | Otonomi, kompetensi, dan keterhubungan berperan dalam motivasi. | Pilihan sukarela, aktivitas terjangkau bagi pemula, dan pendampingan suportif. | Penerapan pada Sprint adalah inferensi desain dari teori motivasi. |
| **Guo (2022; online 2021)** — Meta-analysis of Reflection Interventions [9] | Pada 23 studi dengan 2.010 peserta, intervensi refleksi menunjukkan efek positif sedang pada hasil belajar. | Tambahkan pertanyaan refleksi terarah setelah kegiatan. | Belum membuktikan formulir singkat meningkatkan kejelasan kecocokan komunitas. |
| **Walton dkk. (2023)** — Social-belonging Intervention in College [10] | Eksperimen pada 26.911 mahasiswa di 22 institusi menunjukkan efektivitas intervensi bergantung pada tersedianya kesempatan untuk merasa menjadi bagian dari lingkungan. | Siapkan fasilitator dan lingkungan kegiatan yang menyambut peserta. | Bukan bukti bahwa aplikasi atau buddy matching ini mengurangi kesepian. |
| **Ghoniem, Fekete & Castagliola (2004)** — Graph Readability [11] | Keterbacaan graf bergantung pada ukuran, kepadatan, dan tugas; node-link membantu penelusuran jalur dalam eksperimen mereka. | Jika memakai konstelasi, batasi kompleksitas dan sediakan alternatif daftar. | Tidak membuktikan konstelasi lebih efektif untuk memilih kegiatan. |

**Preseden produk:** Give it a Go dari Imperial College Union memungkinkan mahasiswa mencoba aktivitas tanpa perlu membeli keanggotaan [12]. Ini contoh operasional, bukan uji kausal efektivitas ClubSprint.

## 8. Cara menguji konsep

### Tahap pertama: wawancara dan pilot manual

Wawancarai mahasiswa yang belum aktif, yang pernah batal ikut kegiatan, dan pengurus organisasi. Cari hambatan yang paling dominan: informasi, jadwal, biaya, ketidakpastian kecocokan, atau interaksi sosial.

Kemudian jalankan pilot dengan sekitar 20–30 mahasiswa dan 3–5 organisasi. Jumlah tersebut adalah target eksplorasi, bukan ukuran sampel yang menjamin signifikansi statistik. Koordinasi awal boleh manual agar tim dapat menguji pengalaman sebelum mengotomatisasi seluruh alur.

### Metrik utama

**Partisipasi pertama terverifikasi:** proporsi mahasiswa dalam kelompok sasaran pilot yang menghadiri setidaknya satu Sprint, dengan kehadiran dikonfirmasi pengurus. Definisikan kelompok sasaran dan periode pengamatan sebelum pilot.

Metrik pendukung:

- Waktu untuk menemukan kegiatan yang dianggap sesuai.
- Pendaftaran dibanding jumlah pengguna yang melihat detail kegiatan.
- Kehadiran dibanding total pendaftar sesi.
- Perubahan kejelasan kecocokan sebelum dan sesudah mencoba.
- Kehadiran pada kegiatan lanjutan dalam periode pengamatan yang ditentukan.
- Waktu kerja pengurus untuk menyiapkan dan mengelola satu sesi.

Jika memungkinkan, bandingkan dengan akses direktori/poster untuk kumpulan organisasi yang sama. Bedakan hasil uji kemudahan penggunaan dari hasil partisipasi aktual.

Memutuskan tidak bergabung setelah mencoba tetap dapat menjadi hasil yang baik jika mahasiswa lebih memahami kebutuhannya. Jangan mengklaim peningkatan retensi, prestasi akademik, atau penurunan kesepian dari demo singkat.

## 9. Pertanyaan untuk keputusan tim

1. Kampus dan kelompok mahasiswa mana yang akan menjadi sasaran awal?
2. Hambatan mana yang paling kuat berdasarkan wawancara lokal?
3. Organisasi mana yang bersedia menyediakan kegiatan dan fasilitator?
4. Aktivitas apa yang cukup singkat sekaligus mewakili pengalaman komunitas?
5. Bagaimana menyambut peserta yang datang sendiri atau belum berpengalaman?
6. Apakah pengurus merasa alur pembuatan Sprint cukup ringan?
7. Bukti apa yang akan membuat kita melanjutkan, mengubah, atau menghentikan konsep?

Usulan fokus kerja pertama: **buat satu alur lengkap dari menemukan Sprint sampai hadir dan merefleksikan pengalaman, lalu uji bersama organisasi mitra.**

## 10. Referensi

### Sumber konsep dan produk pembanding

- ClubSprint Concept Brief — dokumen awal yang disediakan untuk diskusi; berstatus konsep belum tervalidasi.
- [ClubHub — repository dan dokumentasi](https://github.com/hdave07/ClubHub).
- [ClubHub — situs demo](https://club-hub-xi.vercel.app/).
- [Harini Dave — cerita integrasi Dropbox dan ekstraksi poster](https://www.linkedin.com/posts/harinidave_hackmit-dropbox-hackathon-activity-7508233521795284992-rySG).
- [Angela Koo — Match, Drop, dan future social layer](https://www.linkedin.com/posts/angela-koo1_never-thought-wed-win-at-hackmit-2026-placing-activity-7508219176558436353-5Hyx).

### Literatur dan preseden

1. Purwanto, Y., dkk. (2024). *Identifikasi Permasalahan Mahasiswa Evaluasi Semester Program Akademik dan Vokasi di Institut Teknologi Sepuluh Nopember Surabaya*. Jurnal Sosial Humaniora, 17(2). [Artikel](https://iptek.its.ac.id/index.php/jsh/article/download/21982/8898).
2. Felfernig, A., & Burke, R. (2008). *Constraint-based Recommender Systems: Technologies and Research Issues*. ICEC. [DOI](https://doi.org/10.1145/1409540.1409544).
3. Tintarev, N., & Masthoff, J. (2012). *Evaluating the Effectiveness of Explanations for Recommender Systems*. User Modeling and User-Adapted Interaction, 22, 399–439. [DOI](https://doi.org/10.1007/s11257-011-9117-5).
4. Wang, R. Y., & Strong, D. M. (1996). *Beyond Accuracy: What Data Quality Means to Data Consumers*. Journal of Management Information Systems, 12(4), 5–33. [Artikel](https://courses.washington.edu/geog482/resource/14_Beyond_Accuracy.pdf).
5. Kim, G., dkk. (2022). *OCR-Free Document Understanding Transformer*. ECCV. [Paper](https://arxiv.org/abs/2111.15664).
6. Amershi, S., dkk. (2019). *Guidelines for Human-AI Interaction*. CHI. [Paper](https://www.microsoft.com/en-us/research/publication/guidelines-for-human-ai-interaction/).
7. Burch, G. F., dkk. (2019). *A Meta-Analysis of the Relationship Between Experiential Learning and Learning Outcomes*. Decision Sciences Journal of Innovative Education, 17(3), 239–273. [DOI](https://doi.org/10.1111/dsji.12188).
8. Ryan, R. M., & Deci, E. L. (2000). *Self-Determination Theory and the Facilitation of Intrinsic Motivation, Social Development, and Well-Being*. American Psychologist, 55(1), 68–78. [Abstrak](https://pubmed.ncbi.nlm.nih.gov/11392867/).
9. Guo, L. (2022). *How Should Reflection Be Supported in Higher Education? — A Meta-Analysis of Reflection Interventions*. Reflective Practice, 23(1), 118–146; terbit online 2021. [DOI](https://doi.org/10.1080/14623943.2021.1995856).
10. Walton, G. M., dkk. (2023). *Where and with Whom Does a Brief Social-Belonging Intervention Promote Progress in College?* Science. [Abstrak dan tautan erratum 2024](https://pubmed.ncbi.nlm.nih.gov/37141344/).
11. Ghoniem, M., Fekete, J.-D., & Castagliola, P. (2004). *A Comparison of the Readability of Graphs Using Node-Link and Matrix-Based Representations*. IEEE InfoVis. [Paper](https://web.cs.dal.ca/~sbrooks/csci4166-6406/seminars/readings/Ghoniem-GraphReadability_InfoVis04.pdf).
12. Imperial College Union. *Give it a Go*. [Program resmi](https://www.imperialcollegeunion.org/activities/give-it-a-go).

Catatan pembacaan: sebagian sumber diperiksa melalui abstrak atau halaman penerbit, sebagian melalui PDF artikel. Ringkasan ini merupakan kajian awal untuk diskusi produk, bukan tinjauan sistematis literatur.
