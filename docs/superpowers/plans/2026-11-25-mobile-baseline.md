# UniTRY Mobile Baseline Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Aplikasi Flutter UniTRY (bagian Alfredo) yang fungsional end-to-end di atas data mock, siap ditukar ke API asli lewat satu flag.

**Architecture:** Bottom-up: kontrak API → core (config, HTTP, state) → model → repository (Fake + Http) → controller (ChangeNotifier) → layar baseline (Material polos) → router. Layar hanya bicara ke controller, controller ke interface repository. UI dipoles di fase terpisah setelah backend jadi.

**Tech Stack:** Flutter 3.47 / Dart 3.13, `http`, `provider`, `go_router`, `flutter_secure_storage`, `mobile_scanner`, `intl`, `flutter_lints`.

**Spec:** `~/Downloads/UNITRY/prd_source/UniTRY_PRD.html` (PRD v0.2), `docs/ATURAN_KERJA.md`.

## Global Constraints

- Folder: semua kode di `mobile/`; test mencerminkan `lib/` di `test/`.
- Kontrak: `docs/api.md` adalah sumber kebenaran; field `snake_case`, waktu ISO 8601 UTC, error `{"error": "..."}`.
- Tampilan waktu selalu WIB (UTC+7, tanpa DST), tidak bergantung zona waktu HP.
- Email daftar hanya `@mahasiswa.itb.ac.id` (FR-01); dicek di klien juga, server tetap penentu.
- Flag: `--dart-define=USE_MOCK=true|false` (default `true`), `--dart-define=API_BASE_URL=...`.
- Setiap layar data punya state memuat, kosong, error dengan tombol "Coba lagi".
- Target sentuh ≥ 44 px; teks Bahasa Indonesia.
- Model penyelenggara bernama `Organizer` di Dart (menghindari bentrok dengan `package:provider`), path API tetap `/providers`.
- Branch `fe/<fitur>`, Conventional Commits, PR ≤ ~400 baris.

## Review Focus

1. **Server Render baru bangun (~1 menit)** → request lambat tidak boleh crash; timeout 75 detik, pesan "Server sedang bangun, coba lagi". Test di Task 3.
2. **Body error bukan JSON** (HTML 502 saat server bangun) → `ApiException` dengan pesan umum, bukan exception parsing. Test di Task 3.
3. **Token kedaluwarsa/dicabut (401 di endpoint mana pun)** → sesi dihapus dan user diarahkan ke login. Test di Task 7.
4. **Zona waktu HP bukan WIB** → jam sesi tetap tampil WIB. Test di Task 5.
5. **Tap booking dua kali cepat** → hanya satu request terkirim. Test di Task 13.

---

## Peta Commit dan PR

| PR (branch) | Task | Commit |
|---|---|---|
| 1 `docs/kontrak-api` | 1 | 1 |
| 2 `fe/fondasi` | 2, 3, 4, 5 | 4 |
| 3 `fe/auth` | 6, 7 | 2 |
| 4 `fe/matchmaker` | 8, 9 | 2 |
| 5 `fe/jelajah` | 10, 11 | 2 |
| 6 `fe/booking-checkin` | 12, 13, 14 | 3 |
| 7 `fe/pasca-sesi` | 15, 16, 17 | 3 |
| 8 `fe/home-integrasi` | 18, 19 | 2 |
| **Total** | **19 task** | **19 commit, 8 PR** |

Di luar baseline (P1): FR-04 hapus akun, FR-07 kurang cocok, FR-16 pengingat, FR-32 sampai 35. Setelah baseline: plan terpisah untuk (a) peta dungeon (menunggu keputusan tema), (b) poles UI/UX, (c) fitur P1 v0.2.

---

## File Structure

```
mobile/
  lib/
    main.dart                      # bootstrap: pilih Fake/Http repo, MultiProvider, router
    core/
      config.dart                  # AppConfig dari dart-define
      api/api_client.dart          # http wrapper, token, timeout, mapping error
      api/api_exception.dart
      auth/token_store.dart        # interface + SecureTokenStore + MemoryTokenStore
      state/async_state.dart       # sealed AsyncState<T>
      widgets/async_view.dart      # render loading/empty/error/data
      format/wib.dart              # format waktu WIB
      router/app_router.dart       # go_router + redirect
    models/                        # satu file per model, fromJson/toJson
    data/
      mock/mock_store.dart         # state in-memory dari assets/mock/*.json
      <fitur>_repository.dart      # interface + Http + Fake per fitur
    features/<fitur>/              # controller + page per fitur
  assets/mock/*.json               # salinan contoh dari docs/api.md
  test/ (mencerminkan lib/) + test/support/fixtures.dart
```

---

### Task 1: Kontrak API draf

**Files:** Create `docs/api.md`

- [ ] **Step 1:** Tulis kontrak dengan bentuk berikut (status draf, menunggu persetujuan Danar). Semua daftar berupa array.

| Endpoint | Request | Respons sukses | Error |
|---|---|---|---|
| `POST /api/auth/register` | `{email, password, consent_version}` | 201 `{id, email}` | 400 domain/sandi |
| `POST /api/auth/verify` | `{email, code}` | 200 `{token, user:{id,email}}` | 400 kode salah/kedaluwarsa |
| `POST /api/auth/login` | `{email, password}` | 200 `{token, user}` | 400 salah, 403 belum verifikasi |
| `POST /api/auth/logout` | | 204 | |
| `GET /api/tags` | | `[{slug,label,kind}]` kind `interest\|goal` | |
| `GET/PUT /api/me/profile` | Profile | Profile atau `null` | 400 |
| `GET /api/me/recommendations` | | `[{session, activity, score, reasons:[str]}]` | |
| `GET /api/providers/{id}` | | Organizer + `activities:[Activity]` | 404 |
| `GET /api/activities?kind&q&tag&level&campus` | | `[Activity]` | |
| `GET /api/activities/{id}` | | Activity | 404 |
| `PUT/DELETE /api/sessions/{id}/booking` | | 204 | 409 `sesi penuh` / `booking ditutup` |
| `GET /api/me/bookings` | | `[{session, activity, status, attended_at, reflection_done}]` | |
| `POST /api/sessions/{id}/checkin` | `{code}` | 200 `{attended_at}` (idempoten) | 400 kode, 403 belum booking |
| `PUT /api/sessions/{id}/reflection` | `{fit_clarity 1-5, note, next_step}` | 204 | 403 belum hadir/selesai |
| `GET /api/me/passport` | | `[{session_id, activity_title, provider_name, category, attended_at}]` | |
| `GET /api/me/notifications` | | `[{id, kind, session_id, message, created_at, read}]` | |
| `POST /api/events` | `{type:"view_activity", activity_id}` | 204 | |
| `POST /api/reports` | `{activity_id, reason}` | 201 | 400 alasan kosong |

Objek: **Profile** `{interests:[slug], goals:[slug], experience_level: beginner|intermediate|advanced, campus: ganesha|jatinangor|cirebon, max_duration_min, format_prefs:[small_group|large_group|offline|online], slots:[{weekday 0-6, part: pagi|siang|sore|malam}]}` · **Organizer** `{id, type: ukm|community, name, description, category, cover_url?, join_url?, oprec_until?}` · **Activity** `{id, provider:{id,name,type}, kind: sprint|meetup, title, description, expectations, requirements, level: beginner|all|intermediate, duration_min, tags:[slug], cost, bring_items, dress_code, sessions:[Session]}` · **Session** `{id, activity_id, starts_at, ends_at, campus, location, capacity?, remaining?, facilitator, status: published|cancelled, cancel_reason?}` · `next_step`: `join|another_session|explore|undecided|come_again`. **QR check-in** berisi teks `unitry:checkin:<session_id>:<code>`.

- [ ] **Step 2:** Commit `docs: draf kontrak API mobile`.

---

### Task 2: Scaffold aplikasi

**Files:** Create `mobile/` (via `flutter create`), `mobile/analysis_options.yaml`, `.github/workflows/mobile.yml`, `mobile/assets/mock/*.json`

- [ ] **Step 1:** `flutter create --org id.unitry --project-name unitry --platforms android,ios mobile`; hapus counter demo dan test-nya.
- [ ] **Step 2:** `flutter pub add http provider go_router flutter_secure_storage mobile_scanner intl`; daftarkan `assets/mock/` di pubspec.
- [ ] **Step 3:** Salin contoh JSON dari `docs/api.md` ke `assets/mock/` (`tags.json`, `activities.json`, `providers.json`, `bookings.json`, `passport.json`, `notifications.json`, `recommendations.json`); minimal 2 provider (1 UKM, 1 komunitas), 3 aktivitas, 1 sesi penuh, 1 sesi berlangsung, 1 sesi selesai.
- [ ] **Step 4:** Test `test/mock_assets_test.dart`: setiap file di `assets/mock/` ter-decode sebagai JSON valid. Run `flutter test` → PASS.
- [ ] **Step 5:** CI `mobile.yml`: `flutter analyze` + `flutter test` di `mobile/` pada PR yang menyentuh `mobile/**`.
- [ ] **Step 6:** `flutter analyze` bersih → commit `chore(mobile): scaffold app, deps, CI, mock assets`.

### Task 3: Config + ApiClient

**Files:** Create `lib/core/config.dart`, `lib/core/api/api_exception.dart`, `lib/core/api/api_client.dart`; Test `test/core/api/api_client_test.dart`

**Interfaces — Produces:**
- `class AppConfig { final bool useMock; final Uri apiBaseUrl; static AppConfig fromEnvironment(); }`
- `class ApiException implements Exception { final int? status; final String message; }`
- `class ApiClient { ApiClient({required Uri baseUrl, required http.Client client, required TokenReader readToken, void Function()? onUnauthorized, Duration timeout = const Duration(seconds: 75)}); Future<dynamic> get(String path, {Map<String,String>? query}); post/put/delete(String path, {Object? body}); }` dengan `typedef TokenReader = Future<String?> Function();`

- [ ] **Step 1: Test gagal** (pakai `MockClient` dari `package:http/testing.dart`):
  - `sends bearer token and json headers`: header `Authorization == 'Bearer t1'`, `Content-Type` json.
  - `decodes json body on 200`, `returns null on 204`.
  - `maps {"error":"sesi penuh"} 409 to ApiException(409, 'sesi penuh')`.
  - `non-json 502 body gives ApiException with generic message` → pesan `'Server bermasalah, coba lagi sebentar.'`.
  - `timeout gives ApiException('Server sedang bangun, coba lagi.')` (timeout disuntik 10 ms).
  - `401 calls onUnauthorized once`.
- [ ] **Step 2:** `flutter test test/core/api` → FAIL.
- [ ] **Step 3:** Implementasi. `SocketException` → `'Tidak ada koneksi internet.'`.
- [ ] **Step 4:** Test → PASS. **Step 5:** Commit `feat(mobile): api client with error mapping`.

### Task 4: TokenStore

**Files:** Create `lib/core/auth/token_store.dart`; Test `test/core/auth/token_store_test.dart`

**Produces:** `abstract class TokenStore { Future<String?> read(); Future<void> write(String token); Future<void> clear(); }`, `class SecureTokenStore implements TokenStore` (flutter_secure_storage, key `unitry_token`), `class MemoryTokenStore implements TokenStore`.

- [ ] **Step 1:** Test `MemoryTokenStore`: write → read sama; clear → null. FAIL → implement → PASS.
- [ ] **Step 2:** Commit `feat(mobile): token store`.

### Task 5: AsyncState, AsyncView, format WIB

**Files:** Create `lib/core/state/async_state.dart`, `lib/core/widgets/async_view.dart`, `lib/core/format/wib.dart`; Tests mirror.

**Produces:**
- `sealed class AsyncState<T>`: `AsyncLoading<T>`, `AsyncData<T>(T value)`, `AsyncFailure<T>(String message)`.
- `AsyncView<T>({required AsyncState<T> state, required Widget Function(T) builder, required VoidCallback onRetry, bool Function(T)? isEmpty, String emptyText = 'Belum ada data.'})`
- `String formatWib(DateTime utc)` → `'Kam, 3 Des · 16.00 WIB'`; `String formatWibRange(DateTime start, DateTime end)` → `'Kam, 3 Des · 16.00–17.00 WIB'`.

- [ ] **Step 1: Test gagal:**
  - widget: loading tampil `CircularProgressIndicator`; failure tampil pesan + tombol `Coba lagi` yang memanggil `onRetry`; data kosong (`isEmpty` true) tampil `emptyText`.
  - `formatWib(DateTime.utc(2026,12,3,9))` == `'Kam, 3 Des · 16.00 WIB'` (cek hari benar), tidak memakai `toLocal()`.
- [ ] **Step 2:** FAIL → implement (`intl` locale `id`, offset +7 tetap) → PASS.
- [ ] **Step 3:** Commit `feat(mobile): async state view and WIB formatting`.

### Task 6: Model

**Files:** Create `lib/models/{user,tag,profile,organizer,activity,session,booking,recommendation,passport_stamp,app_notification}.dart`; Test `test/models/models_test.dart`, `test/support/fixtures.dart` (memuat `assets/mock/*.json`)

**Produces:** kelas immutable dengan `fromJson` (dan `toJson` untuk `Profile`), nama field Dart camelCase. Enum: `ActivityKind {sprint, meetup}`, `OrganizerType {ukm, community}`, `Campus {ganesha, jatinangor, cirebon}`, `PartOfDay {pagi, siang, sore, malam}`, `NextStep {join, anotherSession, explore, undecided, comeAgain}` (wire `another_session`, `come_again`). Getter: `Session.isFull` (`remaining == 0`), `Session.isUnlimited` (`capacity == null`), `Organizer.isOprecOpen(DateTime now)`.

- [ ] **Step 1: Test gagal:** setiap fixture ter-parse; `Session` dengan `capacity:null` → `isUnlimited`; `remaining:0` → `isFull`; `starts_at` jadi `DateTime` UTC; `Profile.toJson()` round-trip sama dengan input; `NextStep.comeAgain.wire == 'come_again'`; enum tak dikenal → `FormatException`.
- [ ] **Step 2:** FAIL → implement → PASS. **Step 3:** Commit `feat(mobile): domain models`.

### Task 7: Auth repository + controller

**Files:** Create `lib/data/auth_repository.dart`, `lib/data/mock/mock_store.dart`, `lib/features/auth/auth_controller.dart`; Tests mirror.

**Produces:**
- `abstract class AuthRepository { Future<void> register(String email, String password); Future<String> verify(String email, String code); Future<String> login(String email, String password); Future<void> logout(); }` (verify/login mengembalikan token) + `HttpAuthRepository(ApiClient)` + `FakeAuthRepository(MockStore)` (kode OTP fake: `123456`).
- `class MockStore` memuat semua `assets/mock/*.json` sekali, menyimpan state mutable (booking, profile, passport) untuk semua Fake repo.
- `class AuthController extends ChangeNotifier { bool get isLoggedIn; bool get busy; String? error; Future<void> restore(); register/verify/login/logout(...); void handleUnauthorized(); }`
- `String? validateItbEmail(String email)` → `null` jika valid, else `'Pakai email @mahasiswa.itb.ac.id'`.

- [ ] **Step 1: Test gagal:**
  - Http repo (MockClient): `login` POST `/api/auth/login` dengan body persis kontrak, mengembalikan token.
  - Controller + Fake + `MemoryTokenStore`: login sukses → `isLoggedIn` & token tersimpan; login gagal → `error` berisi pesan server, `busy` kembali false; `logout` menghapus token; `restore` membaca token yang ada.
  - **Review Focus 3:** `handleUnauthorized()` → token dihapus, `isLoggedIn` false, `notifyListeners` terpanggil.
  - `validateItbEmail('a@gmail.com')` → pesan; `'A@Mahasiswa.ITB.ac.id'` → null.
- [ ] **Step 2:** FAIL → implement → PASS. **Step 3:** Commit `feat(mobile): auth repository and controller`.

### Task 8: Layar auth + router

**Files:** Create `lib/features/auth/{login_page,register_page,verify_page}.dart`, `lib/core/router/app_router.dart`, update `lib/main.dart`; Tests `test/features/auth/*_test.dart`, `test/core/router/app_router_test.dart`

**Produces:** `GoRouter buildRouter(AuthController auth)` dengan rute `/login /register /verify /quiz /home /explore /schedule /passport /profile /recommendations /providers/:id /activities/:id /tickets/:sessionId /scan /reflect/:sessionId`; redirect: belum login → `/login`; sudah login di `/login` → `/home`. Rute yang layarnya belum dibuat memakai `PlaceholderPage(title)` sampai task pemiliknya. `main.dart` memilih Fake/Http repo dari `AppConfig.useMock`.

- [ ] **Step 1: Test gagal:**
  - Register page: email non-ITB → teks error tampil, tombol tidak memanggil repo; persetujuan data wajib dicentang (FR-03) sebelum tombol aktif.
  - Verify page: kode benar → navigasi `/quiz`; salah → pesan error.
  - Router: belum login buka `/home` → mendarat di `/login`.
- [ ] **Step 2:** FAIL → implement (Material polos) → PASS. **Step 3:** Commit `feat(mobile): auth screens and router redirects`.

### Task 9: Profil + Kuis Matchmaker (M03)

**Files:** Create `lib/data/profile_repository.dart`, `lib/features/matchmaker/{profile_controller,quiz_page}.dart`; Tests mirror.

**Produces:** `abstract class ProfileRepository { Future<Profile?> fetch(); Future<void> save(Profile p); Future<List<Tag>> tags(); }` + Http + Fake. `class ProfileController extends ChangeNotifier { AsyncState<Profile?> state; bool get hasProfile; Future<void> load(); Future<void> save(Profile p); }`. Router menjadi `buildRouter(AuthController auth, ProfileController profile)` dengan redirect tambahan: login tanpa profil → `/quiz`.

- [ ] **Step 1: Test gagal:**
  - Kuis 5 langkah: minat (≥1 tag wajib) → tujuan → pengalaman → kampus + slot (≥1 slot wajib) → format & durasi; tombol "Lanjut" nonaktif bila syarat langkah belum terpenuhi; "Kembali" mempertahankan pilihan.
  - Selesai → `save` dipanggil dengan `Profile` yang sesuai pilihan, lalu navigasi `/recommendations`.
  - Http repo: `PUT /api/me/profile` body == `profile.toJson()`.
  - Router: login tanpa profil buka `/home` → mendarat di `/quiz`.
- [ ] **Step 2:** FAIL → implement → PASS. **Step 3:** Commit `feat(mobile): matchmaker quiz`.

### Task 10: Rekomendasi (M04)

**Files:** Create `lib/data/recommendation_repository.dart`, `lib/features/matchmaker/{recommendation_controller,recommendations_page}.dart`; Tests mirror.

**Produces:** `abstract class RecommendationRepository { Future<List<Recommendation>> fetch(); }`; controller `AsyncState<List<Recommendation>>`.

- [ ] **Step 1: Test gagal:** tiap item menampilkan judul, waktu WIB, maksimal 2 alasan; daftar kosong → `'Belum ada kegiatan yang cocok. Coba ubah preferensi.'` + tombol ke kuis; error → `Coba lagi` memuat ulang; tap item → `/activities/:id`.
- [ ] **Step 2:** FAIL → implement → PASS. **Step 3:** Commit `feat(mobile): recommendations screen`.

### Task 11: Jelajah (M06)

**Files:** Create `lib/data/catalog_repository.dart`, `lib/features/explore/{explore_controller,explore_page}.dart`; Tests mirror.

**Produces:** `abstract class CatalogRepository { Future<List<Activity>> activities({ActivityKind? kind, String? q, String? tag, String? level, Campus? campus}); Future<Activity> activity(int id); Future<Organizer> organizer(int id); Future<void> logView(int activityId); Future<void> report(int activityId, String reason); }` + Http + Fake (Fake memfilter di memori).

- [ ] **Step 1: Test gagal:**
  - Ketik "lari" → satu request setelah jeda 300 ms (debounce), bukan per huruf (pakai `fakeAsync`).
  - Filter jenis Sprint/Kumpul dan kampus mengubah query; default kampus = kampus profil (FR-29).
  - Http repo: query string sesuai kontrak, param kosong tidak dikirim.
- [ ] **Step 2:** FAIL → implement → PASS. **Step 3:** Commit `feat(mobile): explore with search and filters`.

### Task 12: Detail provider (M07) + detail kegiatan (M08)

**Files:** Create `lib/features/explore/{organizer_page,activity_page}.dart`; Tests mirror.

- [ ] **Step 1: Test gagal:**
  - M08 menampilkan ekspektasi, level, durasi, biaya (`Gratis` bila 0), barang dibawa (FR-30), dan sesi dengan sisa kuota; sesi penuh tombolnya nonaktif bertuliskan `Penuh`; meetup tanpa kuota tombolnya `Aku ikut`.
  - Membuka M08 memanggil `logView(id)` tepat sekali.
  - M07 menampilkan badge `Oprec dibuka s.d. <tanggal>` hanya bila `isOprecOpen(now)` (FR-31).
  - Aksi `Laporkan` (FR-26): alasan wajib diisi, lalu `report` dipanggil dan tampil `'Laporan terkirim'`.
- [ ] **Step 2:** FAIL → implement → PASS. **Step 3:** Commit `feat(mobile): organizer and activity detail`.

### Task 13: Booking, Tiket (M09), Jadwal saya (M10)

**Files:** Create `lib/data/booking_repository.dart`, `lib/features/booking/{booking_controller,ticket_page,schedule_page}.dart`, wire tombol di `activity_page.dart`; Tests mirror.

**Produces:** `abstract class BookingRepository { Future<void> book(int sessionId); Future<void> cancel(int sessionId); Future<List<Booking>> mine(); Future<DateTime> checkIn(int sessionId, String code); Future<void> reflect(int sessionId, {required int fitClarity, required String note, required NextStep nextStep}); }`. Fake: menolak bila penuh (`ApiException(409,'sesi penuh')`), mengurangi `remaining`, idempoten untuk booking ganda.

- [ ] **Step 1: Test gagal:**
  - Booking sukses → navigasi `/tickets/:sessionId`; 409 → snackbar `sesi penuh`, daftar sesi dimuat ulang.
  - **Review Focus 5:** dua tap cepat → `book` terpanggil sekali (controller menolak saat `busy`).
  - Jadwal: tab "Akan datang" vs "Riwayat"; batal minta konfirmasi lalu memanggil `cancel`; sesi `cancelled` tampil dengan `cancel_reason` (FR-28).
- [ ] **Step 2:** FAIL → implement → PASS. **Step 3:** Commit `feat(mobile): booking, ticket, and schedule`.

### Task 14: Scan check-in (M11)

**Files:** Create `lib/features/checkin/{checkin_code,scan_page}.dart`; Tests mirror.

**Produces:** `CheckinCode? parseCheckinCode(String raw)` → `(sessionId, code)` untuk `unitry:checkin:<int>:<code>`, else `null`. `ScanPage({Stream<String>? scans})`: stream disuntik di test, `mobile_scanner` dipakai bila null.

- [ ] **Step 1: Test gagal:** parser menerima format valid; menolak `https://...`, id non-angka, bagian kurang; scan teks asing → pesan `'QR ini bukan QR check-in UniTRY.'`; scan valid → `checkIn` dipanggil sekali walau kamera mengirim kode sama berulang; sukses → `'Check-in berhasil'`; 400 → pesan server.
- [ ] **Step 2:** FAIL → implement → PASS. **Step 3:** Commit `feat(mobile): QR check-in`.

### Task 15: Refleksi (M12)

**Files:** Create `lib/features/reflection/reflection_page.dart`; Test mirror.

- [ ] **Step 1: Test gagal:** Sprint: skala 1-5 wajib + pilihan `join/another_session/explore/undecided`; meetup: hanya `come_again/undecided` + catatan opsional; kirim memanggil `reflect` dengan nilai benar; 403 → pesan server; pilihan `join` dengan `join_url` tersedia menampilkan tombol `Buka formulir resmi`.
- [ ] **Step 2:** FAIL → implement → PASS. **Step 3:** Commit `feat(mobile): reflection`.

### Task 16: Passport (M13) + notifikasi

**Files:** Create `lib/data/passport_repository.dart`, `lib/features/passport/passport_page.dart`, `lib/features/notifications/notification_controller.dart`; Tests mirror.

**Produces:** `abstract class PassportRepository { Future<List<PassportStamp>> stamps(); Future<List<AppNotification>> notifications(); }`; `NotificationController.unreadCount`.

- [ ] **Step 1: Test gagal:** stempel tampil urut terbaru; kosong → `'Belum ada stempel. Yuk coba satu kegiatan!'`; `unreadCount` menghitung `read == false`.
- [ ] **Step 2:** FAIL → implement → PASS. **Step 3:** Commit `feat(mobile): passport and notifications`.

### Task 17: Profil (M14)

**Files:** Create `lib/features/profile/profile_page.dart`; Test mirror.

- [ ] **Step 1: Test gagal:** menampilkan ringkasan preferensi; `Ubah preferensi` membuka kuis terisi nilai lama; `Keluar` memanggil `logout` dan router ke `/login`.
- [ ] **Step 2:** FAIL → implement → PASS. **Step 3:** Commit `feat(mobile): profile screen`.

### Task 18: Shell Beranda (M05 baseline)

**Files:** Create `lib/features/home/{home_shell,home_page}.dart`, update router; Test mirror.

- [ ] **Step 1: Test gagal:** bottom nav 5 tab (Beranda, Jelajah, Jadwal, Passport, Profil) berpindah rute; Beranda menampilkan sesi hari ini dari booking + 3 rekomendasi teratas + badge notifikasi; area peta berupa placeholder `PetaPlaceholder` (diganti di plan peta dungeon).
- [ ] **Step 2:** FAIL → implement → PASS. **Step 3:** Commit `feat(mobile): home shell`.

### Task 19: Mode Http + smoke test

**Files:** Create `mobile/integration_test/smoke_test.dart`, `mobile/README.md`

- [ ] **Step 1:** Integration test (jalan hanya bila `USE_MOCK=false`): login akun uji → rekomendasi termuat → buka detail → booking → batal.
- [ ] **Step 2:** README: cara jalan mock vs staging, akun uji di grup (bukan di repo).
- [ ] **Step 3:** Jalankan `flutter test` (semua hijau) dan `flutter test integration_test --dart-define=USE_MOCK=false --dart-define=API_BASE_URL=<staging>` saat staging Danar siap. Commit `test(mobile): staging smoke test and README`.
