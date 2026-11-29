# Panduan Lengkap Migrasi & Setup Supabase Cloud — COCOKIN

> **Untuk siapa panduan ini?**
> Panduan ini ditulis khusus agar **orang yang baru pertama kali memakai Supabase** tetap bisa menyelesaikan seluruh setup database, keamanan (RLS), storage foto, Edge Functions, hingga menghubungkan aplikasi Flutter **COCOKIN** dengan aman dan berurutan.

---

## 1. Gambaran Singkat & Istilah Penting (Wajib Baca 2 Menit)

Agar tidak bingung saat melihat menu di Supabase, ini arti istilah yang akan kamu temui:

| Istilah | Penjelasan Singkat (Bahasa Sederhana) |
| :--- | :--- |
| **Supabase Dashboard** | Halaman web kontrol Supabase di [https://supabase.com/dashboard](https://supabase.com/dashboard). |
| **SQL Editor** | Menu untuk menempel (*copy-paste*) dan menjalankan file `.sql` guna membuat tabel & aturan keamanan secara otomatis. |
| **RLS (Row Level Security)** | Aturan keamanan database agar User A **tidak bisa** melihat atau menghapus data milik User B. |
| **Storage Bucket** | Tempat menyimpan file foto (foto analisis wajah & foto profil). Kita membuatnya **Privat** agar tidak bisa dibuka sembarang orang. |
| **Edge Functions** | Kode server kecil di Supabase untuk aksi sensitif: **Hapus Akun permanen**, **Aktivasi Premium**, dan **Webhook Pembayaran**. |
| **`SUPABASE_URL`** | Alamat project Supabase kita, bentuknya `https://xxxxx.supabase.co`. |
| **`SUPABASE_ANON_KEY` / Publishable Key** | Kunci publik yang **aman** dipakai di aplikasi Flutter (tetap dilindungi oleh RLS). |
| **`SERVICE_ROLE_KEY`** | **Kunci master rahasia!** HANYA boleh hidup di server Supabase (Edge Functions). **DILARANG KERAS** dimasukkan ke kode Flutter, file `.env.json`, atau dikirim ke GitHub. |

> [!CAUTION]
> **Aturan Emas Keamanan:**
> 1. Jangan pernah mem-push file `.env.json` ke GitHub (sudah otomatis diabaikan oleh `.gitignore`).
> 2. Jangan pernah menaruh `service_role` key di aplikasi Flutter.

---

## 2. Peta File Migrasi yang Sudah Siap di Repository

Semua kode dan skrip SQL sudah selesai disiapkan di repository ini. Kamu **tidak perlu menulis kode dari nol** — cukup menjalankan file-file berikut sesuai urutan:

```text
COCOKIN/
├── .env.example.json                                    ← Template konfigurasi untuk Flutter
├── supabase/
│   ├── migrations/
│   │   ├── 001_initial_schema.sql                       ← Membuat 6 tabel utama, index, & trigger keamanan
│   │   ├── 002_rls_and_storage.sql                      ← Mengaktifkan RLS & membuat 2 bucket Storage privat
│   │   ├── 003_seed_products_shades.sql                 ← Mengisi 32 produk makeup & seluruh varian shade
│   │   └── 004_verify_rls_and_security.sql              ← Query pengecekan (read-only) untuk memastikan setup benar
│   └── functions/
│       ├── delete-account/index.ts                      ← Edge Function hapus akun permanen + bersihkan foto
│       ├── activate-premium/index.ts                    ← Edge Function aktivasi Premium tervalidasi server
│       └── payment-webhook/index.ts                     ← Edge Function webhook Midtrans (siap untuk produksi)
└── PANDUAN_MIGRASI_SUPABASE.md                          ← File panduan yang sedang kamu baca ini
```

---

## 3. Rencana Migrasi Lengkap (Migration Plan 11 Fase)

Berikut adalah peta migrasi bertahap dari backend lokal (`lib/backend/*` + `db.json`) ke **Supabase Cloud**, beserta status pengerjaannya saat ini:

| Fase | Nama Tahap | Ruang Lingkup Utama | Status di Kode | Status di Cloud |
| :---: | :--- | :--- | :---: | :---: |
| **1** | **Database Schema, RLS, Storage, & Seed** | 6 tabel PostgreSQL UUID (`profiles`, `products`, `shades`, `analysis_history`, `analysis_recommendations`, `premium_subscriptions`), RLS ketat, trigger anti-eskalasi, 2 bucket privat, 32 produk seed. | ✅ Selesai | ⏳ Jalankan di Tahap 1 panduan ini |
| **2** | **Supabase Auth SDK & Config** | Paket `supabase_flutter`, `SupabaseConfig` via `--dart-define` (tanpa hardcoded key), login/daftar/reset/ubah password via Supabase Auth, deep link Android, Edge Function `delete-account`. | ✅ Selesai | ⏳ Setup di Tahap 2 & 3 panduan ini |
| **3** | **Manajemen Profil** | Baca/ubah `full_name`, `email` (`auth.updateUser`), dan `avatar_path` di tabel `public.profiles`. | ✅ Selesai | ⏳ Otomatis aktif setelah Tahap 1–4 |
| **4** | **Katalog Produk & Shades** | Baca `products` + `shades` dari Supabase (tetap mempertahankan scoring `+3/+2/+2` & State A/B tanpa ubah UI). | ✅ Selesai | ⏳ Otomatis aktif setelah Tahap 1 & 4 |
| **5** | **Riwayat Analisis Idempoten** | `upsert` ke `analysis_history` dengan constraint unik `(user_id, analysis_id)` (`1 analysis_id = 1 record`), fetch & delete terisolasi per user. | ✅ Selesai | ⏳ Otomatis aktif setelah Tahap 1 & 4 |
| **6** | **Rekomendasi Historis** | Simpan referensi produk & shade ke `analysis_recommendations` (UUID + kompatibel `legacyId`) dan tampilkan di Detail Riwayat. | ✅ Selesai | ⏳ Otomatis aktif setelah Tahap 1 & 4 |
| **7** | **Storage Privat & Signed URL** | Upload foto wajah ke `analysis-images/{uid}/{analysisId}.jpg`, foto profil ke `profile-photos/{uid}/avatar.jpg`, tampilkan lewat Signed URL, hapus otomatis saat riwayat dihapus. | ✅ Selesai | ⏳ Otomatis aktif setelah Tahap 1 & 4 |
| **8** | **Validasi Premium Server-Side** | Client dilarang ubah `is_premium` langsung; aktivasi lewat Edge Function `activate-premium` (mendukung mode simulasi dev & mode pembayaran produksi via `payment-webhook`). | ✅ Selesai | ⏳ Deploy di Tahap 3 panduan ini |
| **9** | **Operasi Admin & Audit RLS** | Cek admin dari `profiles.role` di server (`public.is_admin()`), bukan dari nama email; skrip verifikasi `004_verify_rls_and_security.sql`. | ✅ Selesai | ⏳ Cek di Tahap 1.4 panduan ini |
| **10** | **Penghapusan Local Backend** | Menghapus `lib/backend/*` (`server.dart`, `db.json`, `auth_controller.dart`, dll.) dan fallback lokal. | ⏸️ **Sengaja Ditunda** | ⏸️ Dikerjakan **hanya setelah** Tahap 5 (uji langsung Supabase) lulus 100% |
| **11** | **Verifikasi & Testing** | `flutter analyze` (0 isu) & `flutter test` (64/64 test lulus) + uji end-to-end di HP dengan Supabase Cloud aktif. | ✅ Kode teruji (64/64 pass) | ⏳ Lengkapi checklist Tahap 5 |

> [!NOTE]
> **Kenapa Fase 10 sengaja ditunda?**
> Selama kamu belum selesai setup & uji Supabase Cloud, local backend tetap dipertahankan sebagai cadangan. Jadi aplikasi tidak akan rusak dan tetap bisa dijalankan kapan saja.

---

## 4. Persiapan Sebelum Mulai (Langkah 0)

1. Buka browser dan login ke **[https://supabase.com/dashboard](https://supabase.com/dashboard)**.
2. Pilih **Project COCOKIN** (atau klik **New Project** jika ingin membuat project baru, pilih region terdekat misal **Southeast Asia (Singapore)**, lalu tunggu ±2 menit sampai statusnya **Active**).
3. Catat 2 informasi penting berikut di Notepad sementara (nanti dipakai di Tahap 4):
   - Di sidebar kiri, klik ikon gerigi **Project Settings** (paling bawah) → klik **API** (atau **Data API** / **API Keys**).
   - Salin **Project URL** (contoh: `https://abcdefghijklm.supabase.co`).
   - Salin **Publishable key** atau **anon public key** (bukan `service_role`!).
   - Catat juga **Project Reference ID** (bagian acak sebelum `.supabase.co`, contoh: `abcdefghijklm`, juga bisa dilihat di **Project Settings → General → Reference ID**).

---

## 5. Tahap 1 — Setup Database, Keamanan (RLS), Storage, & Seed Produk

Seluruh tahap ini dilakukan lewat **browser saja** (tidak perlu mengetik perintah terminal). Semua file SQL sudah bersifat **idempoten**, artinya aman dijalankan ulang jika terjadi kesalahan klik.

### Langkah 1.1 — Buka SQL Editor
1. Di sidebar kiri Supabase Dashboard, klik menu **SQL Editor** (ikon `>_` / terminal).
2. Klik tombol **+ New query** (pojok kiri atas panel SQL Editor).

### Langkah 1.2 — Jalankan `001_initial_schema.sql` (Buat Tabel & Trigger)
1. Buka file `supabase/migrations/001_initial_schema.sql` di laptop (bisa pakai VS Code atau Notepad).
2. Tekan **`Ctrl + A`** lalu **`Ctrl + C`** untuk menyalin **semua** isinya.
3. Kembali ke **SQL Editor** Supabase, tekan **`Ctrl + V`** di kotak editor.
4. Klik tombol hijau **Run** (atau tekan `Ctrl + Enter`).
5. **Hasil yang benar:** Muncul pesan hijau **`Success. No rows returned`**.

### Langkah 1.3 — Jalankan `002_rls_and_storage.sql` (Keamanan RLS & Bucket Foto)
1. Klik **+ New query** lagi (atau hapus isi kotak editor sebelumnya).
2. Buka file `supabase/migrations/002_rls_and_storage.sql`, salin seluruh isinya (`Ctrl + A` → `Ctrl + C`), lalu tempel (`Ctrl + V`) di SQL Editor.
3. Klik **Run**.
4. **Hasil yang benar:** Muncul pesan hijau **`Success. No rows returned`**.

### Langkah 1.4 — Jalankan `003_seed_products_shades.sql` (Isi 32 Produk & Shades)
1. Buka query baru di SQL Editor.
2. Buka file `supabase/migrations/003_seed_products_shades.sql`, salin seluruh isinya, lalu tempel di SQL Editor.
3. Klik **Run**.
4. **Hasil yang benar:** Muncul pesan hijau **`Success. No rows returned`**.

### Langkah 1.5 — Verifikasi Hasil dengan `004_verify_rls_and_security.sql`
1. Buka query baru di SQL Editor.
2. Buka file `supabase/migrations/004_verify_rls_and_security.sql`, salin seluruh isinya, tempel di SQL Editor, lalu klik **Run**.
3. Akan muncul beberapa tab/tabel hasil (*Results*). Pastikan semuanya cocok dengan tabel pengecekan berikut:

| Nomor Query | Yang Harus Kamu Lihat |
| :---: | :--- |
| **Query 1** | 6 tabel (`analysis_history`, `analysis_recommendations`, `premium_subscriptions`, `products`, `profiles`, `shades`) semuanya memiliki **`rls_enabled = true`**. |
| **Query 2** | Daftar policy RLS muncul untuk keenam tabel (total 19 policy). |
| **Query 3** | Trigger `on_auth_user_created` dan `trg_protect_profile_privileged_fields` muncul di daftar. |
| **Query 4** | 3 constraint unik muncul: `uq_analysis_history_user_session`, `uq_analysis_recs_history_product`, `uq_shades_product_name`. |
| **Query 5** | **`active_products_count = 32`** dan **`total_shades_count`** bernilai **> 180** (189 shade). |
| **Query 6** | 2 bucket (`analysis-images` dan `profile-photos`) muncul dengan **`is_public_should_be_false = false`** (artinya bucket sudah privat). |
| **Query 7** | 2 policy storage muncul (`analysis_images_owner_all` dan `profile_photos_owner_all`) dengan `operation = ALL` (mencakup SELECT, INSERT, UPDATE, DELETE khusus pemilik folder). |

> [!TIP]
> Kamu juga bisa mengecek secara visual di sidebar kiri:
> - Menu **Table Editor**: harus terlihat 6 tabel baru, dan tabel `products` berisi 32 produk.
> - Menu **Storage**: harus terlihat 2 bucket (`analysis-images` dan `profile-photos`) tanpa label "Public".

---

## 6. Tahap 2 — Konfigurasi Autentikasi (Login, Daftar, Reset Password)

### Langkah 2.1 — Atur Provider Email
1. Di sidebar kiri Supabase Dashboard, klik **Authentication** → **Sign In / Providers** (atau **Providers**).
2. Klik **Email**, pastikan toggle **Enable Email provider** dalam posisi **ON**.
3. Tentang opsi **Confirm email**:
   - **Untuk tahap testing cepat bersama tim:** kamu boleh mematikan sementara **Confirm email (OFF)** agar akun yang baru mendaftar bisa langsung login tanpa menunggu email verifikasi.
   - **Untuk rilis / penilaian akhir:** nyalakan **Confirm email (ON)** agar keamanan email aktif penuh.
4. Klik **Save**.

### Langkah 2.2 — Tambahkan Redirect URL (Wajib agar Link Reset Password Membuka Aplikasi HP)
1. Masih di menu **Authentication**, klik **URL Configuration**.
2. Pada bagian **Redirect URLs**, klik **Add URL** lalu tambahkan **kedua** alamat berikut satu per satu:
   - `io.cocokin.app://reset-callback`
   - `io.cocokin.app://login-callback`
3. Klik **Save**.

### Langkah 2.3 — (Opsional) Cara Menjadikan Akun Tertentu sebagai Admin
Karena demi keamanan sistem tidak lagi menjadikan akun otomatis admin hanya dari email, cara resmi mengangkat admin adalah:
1. Daftarkan akun seperti biasa lewat aplikasi COCOKIN (misal `admin.cocokin@gmail.com`).
2. Buka **SQL Editor** di Supabase, jalankan query ini (ganti email sesuai akunmu):
   ```sql
   UPDATE public.profiles
   SET role = 'admin'
   WHERE email = 'admin.cocokin@gmail.com';
   ```
3. Selesai! Hanya admin inilah yang diizinkan oleh RLS untuk menambah/mengedit/menghapus data produk.

---

## 7. Tahap 3 — Deploy 3 Edge Functions

Aplikasi COCOKIN membutuhkan **3 Edge Functions**:
1. `delete-account` — menghapus akun & semua foto milik user dengan aman.
2. `activate-premium` — mengaktifkan status Premium lewat server (karena trigger database melarang aplikasi mengubah `is_premium` langsung).
3. `payment-webhook` — penerima notifikasi pembayaran Midtrans (opsional dipakai saat integrasi payment gateway produksi).

Pilih **salah satu** cara di bawah ini (**Cara A** pakai terminal lebih cepat; **Cara B** lewat browser jika tidak mau install CLI).

### Cara A — Menggunakan Terminal (Direkomendasikan)

1. Buka **PowerShell** di folder project `COCOKIN`.
2. Login ke Supabase CLI (otomatis membuka browser untuk klik *Authorize*):
   ```powershell
   npx supabase login
   ```
   *(Jika muncul pertanyaan `Ok to proceed? (y)`, ketik `y` lalu Enter. Syarat: sudah terinstall [Node.js](https://nodejs.org)).*
3. Hubungkan folder project ini dengan project Supabase kamu (ganti `<PROJECT_REF>` dengan Reference ID dari Langkah 0):
   ```powershell
   npx supabase link --project-ref <PROJECT_REF>
   ```
   *(Jika diminta database password, masukkan password database yang dulu dibuat saat membuat project Supabase).*
4. Deploy ketiga Edge Functions satu per satu:
   ```powershell
   npx supabase functions deploy delete-account
   npx supabase functions deploy activate-premium
   npx supabase functions deploy payment-webhook --no-verify-jwt
   ```
5. Atur mode simulasi Premium (untuk demo/pengembangan IPPL agar tombol *Upgrade Premium* langsung bisa diuji tanpa kartu kredit):
   ```powershell
   npx supabase secrets set ALLOW_DEV_PREMIUM_SIMULATION=true
   ```
   *(Nanti saat produksi menggunakan Midtrans sungguhan, ubah ke `false` dan tambahkan `MIDTRANS_SERVER_KEY`:)*
   ```powershell
   npx supabase secrets set ALLOW_DEV_PREMIUM_SIMULATION=false
   npx supabase secrets set MIDTRANS_SERVER_KEY=<server-key-midtrans-kamu>
   ```

### Cara B — Lewat Browser Dashboard Supabase (Tanpa Terminal / CLI)

Jika kamu tidak punya Node.js atau kesulitan dengan CLI, lakukan lewat browser:
1. Di sidebar kiri Supabase Dashboard, klik **Edge Functions**.
2. Klik **Deploy a new function** → pilih **Via Editor**.
3. **Function 1 (`delete-account`):**
   - Isi **Function Name**: `delete-account`
   - Pastikan opsi **Verify JWT** = **ON** (default).
   - Buka file lokal `supabase/functions/delete-account/index.ts`, salin semua isinya (`Ctrl + A` → `Ctrl + C`), tempel ke editor Supabase, lalu klik **Deploy function**.
4. **Function 2 (`activate-premium`):**
   - Klik **Deploy a new function** → **Via Editor**.
   - Isi **Function Name**: `activate-premium`
   - Pastikan **Verify JWT** = **ON**.
   - Salin semua isi `supabase/functions/activate-premium/index.ts`, tempel, lalu klik **Deploy function**.
5. **Function 3 (`payment-webhook`):**
   - Klik **Deploy a new function** → **Via Editor**.
   - Isi **Function Name**: `payment-webhook`
   - **Matikan Verify JWT (OFF)** karena webhook dipanggil oleh server Midtrans (bukan user login).
   - Salin semua isi `supabase/functions/payment-webhook/index.ts`, tempel, lalu klik **Deploy function**.
6. *(Opsional)* Untuk mengatur secret lewat browser: klik **Edge Functions → Secrets**, lalu tambahkan `ALLOW_DEV_PREMIUM_SIMULATION` dengan nilai `true`.

> [!NOTE]
> Variabel `SUPABASE_URL`, `SUPABASE_ANON_KEY`, dan `SUPABASE_SERVICE_ROLE_KEY` **otomatis sudah disediakan oleh Supabase** di dalam Edge Functions — kamu **tidak perlu** menambahkannya manual di menu Secrets.

---

## 8. Tahap 4 — Menghubungkan Aplikasi Flutter ke Supabase

Sekarang kita sambungkan aplikasi Flutter ke project Supabase tanpa menaruh kunci di kode sumber.

### Langkah 4.1 — Buat File `.env.json`
1. Di folder utama project `COCOKIN`, cari file `.env.example.json`.
2. **Salin (Copy & Paste)** file tersebut lalu ubah namanya menjadi **`.env.json`** (tepat di folder utama `COCOKIN/.env.json`).
3. Buka `.env.json` dan ganti nilainya dengan data yang kamu catat di **Langkah 0**:
   ```json
   {
     "SUPABASE_URL": "https://abcdefghijklm.supabase.co",
     "SUPABASE_ANON_KEY": "tempel_publishable_atau_anon_key_di_sini",
     "SUPABASE_REDIRECT_URL": "io.cocokin.app://reset-callback"
   }
   ```
4. Simpan file (`Ctrl + S`). Tenang, `.env.json` sudah masuk `.gitignore` sehingga **tidak akan pernah ikut ter-upload ke GitHub**.

### Langkah 4.2 — Jalankan atau Build Aplikasi Flutter
Buka terminal PowerShell di folder `COCOKIN`:

- **Menjalankan langsung di HP / Emulator (Debug):**
  ```powershell
  flutter run --dart-define-from-file=.env.json
  ```
- **Membuat file APK Debug untuk di-install ke HP Android:**
  ```powershell
  flutter build apk --debug --dart-define-from-file=.env.json
  ```
- **Meng-install APK Debug langsung ke HP Android yang tercolok USB:**
  ```powershell
  flutter install --debug
  ```

> [!IMPORTANT]
> **Bagaimana dengan Layanan AI Analisis Wajah (`:8000/predict`)?**
> Layanan AI Python tetap terpisah dari Supabase (sengaja tidak dipindahkan ke database). Jika server Python AI menyala di laptop, aplikasi akan memanggilnya; jika tidak menyala, aplikasi tetap bisa menganalisis secara fallback lokal sehingga tidak error saat pengujian Supabase.

---

## 9. Tahap 5 — Checklist Pengujian End-to-End (Wajib Sebelum Fase 10)

Setelah aplikasi berjalan dengan `--dart-define-from-file=.env.json`, lakukan semua pengujian berikut dan centang satu per satu:

### A. Autentikasi & Profil
- [ ] **Daftar akun baru (User A)** di halaman Daftar → Cek di Supabase Dashboard (**Authentication → Users** dan **Table Editor → `profiles`**): baris User A otomatis terbuat dengan `role = 'user'` dan `is_premium = false`.
- [ ] **Login dengan User A** → Berhasil masuk ke Beranda dengan sapaan `Halo, <Nama>`.
- [ ] **Tutup aplikasi lalu buka lagi** → Sesi login otomatis pulih (tidak perlu login ulang).
- [ ] **Ubah Nama & Foto Profil** di halaman Profil → Cek **Table Editor → `profiles`** (`full_name` & `avatar_path` terisi) dan **Storage → `profile-photos`** (ada folder `<user_id>/avatar.jpg`).
- [ ] **Ubah Password** di halaman Profil → Masukkan password lama salah (harus ditolak), lalu masukkan password lama benar + password baru → Logout → Login ulang dengan password baru (harus berhasil).
- [ ] **Lupa Password** di halaman Masuk → Masukkan email → Cek pesan sukses (dan cek kotak masuk email jika SMTP/email aktif).

### B. Katalog, Analisis, Riwayat, & Foto Privat
- [ ] **Buka halaman Rekomendasi** → Produk muncul lengkap (32 produk dari tabel `products` & `shades`, filter kategori & harga berjalan, State A sebelum analisis & State B setelah analisis).
- [ ] **Lakukan 1 kali Analisis Wajah** (dari kamera atau galeri) → Cek di **Table Editor → `analysis_history`** (tepat 1 baris baru) dan **`analysis_recommendations`** (baris rekomendasi tersimpan) serta **Storage → `analysis-images`** (ada file `<user_id>/<analysis_id>.jpg`).
- [ ] **Cek Idempotensi**: di halaman Hasil, tekan tombol simpan/lihat riwayat → Pastikan di `analysis_history` **TIDAK ada duplikasi** untuk sesi tersebut.
- [ ] **Buka Detail Riwayat** → Foto analisis tampil (melalui Signed URL), Skin Tone, Undertone, dan daftar rekomendasi historis tampil benar.
- [ ] **Hapus 1 Sesi Riwayat** → Baris di `analysis_history` hilang, baris terkait di `analysis_recommendations` ikut hilang (cascade), dan file foto di bucket `analysis-images` ikut terhapus.

### C. Premium & Keamanan Isolasi Data
- [ ] **Uji akun Free** → Personal Color terkunci & rekomendasi dibatasi maksimal 2 produk per kategori.
- [ ] **Upgrade ke Premium** → Menekan tombol Upgrade berhasil → Cek **Table Editor → `profiles`** (`is_premium = true`) dan **`premium_subscriptions`** (ada 1 baris `status = 'active'`).
- [ ] **Uji Isolasi Antar-User**: Logout User A → Daftar & Login **User B** → Buka Riwayat → Pastikan riwayat milik User A **TIDAK muncul sama sekali** di akun User B.
- [ ] **Uji Hapus Akun Permanen** (gunakan akun testing User B) → Masuk Profil → Hapus Akun → Konfirmasi → Cek di Supabase Dashboard: User B hilang dari **Authentication → Users**, hilang dari **`profiles`**, seluruh riwayat & fotonya di Storage bersih.

---

## 10. Tahap 6 — Langkah Selanjutnya (Fase 10)

Jika **semua kotak centang di Tahap 5 sudah lulus**, kabari tim/developer agar kita bisa menjalankan **Fase 10** yaitu membersihkan kode backend lokal lama (`lib/backend/server.dart`, `database_helper.dart`, `auth_controller.dart`, `analysis_controller.dart`, `product_controller.dart`, `db.json`) sehingga arsitektur aplikasi 100% bersih di Supabase Cloud.

---

## 11. Troubleshooting (Jika Menemui Masalah)

| Masalah / Error yang Muncul | Penyebab Umum | Solusi Cepat |
| :--- | :--- | :--- |
| **`Email belum dikonfirmasi`** saat login | Opsi *Confirm email* di Supabase Auth masih ON dan email belum diklik. | Klik link konfirmasi di inbox/spam email, **atau** matikan sementara *Confirm email* di **Authentication → Providers → Email** selama testing. |
| **`Gagal mengaktifkan Premium di server`** | Edge Function `activate-premium` belum di-deploy, atau `ALLOW_DEV_PREMIUM_SIMULATION` diset `false`. | Pastikan `activate-premium` sudah tampil di menu **Edge Functions** Supabase dan secret `ALLOW_DEV_PREMIUM_SIMULATION=true` (untuk mode simulasi). |
| **`Gagal menghapus akun di server`** | Edge Function `delete-account` belum di-deploy. | Deploy `delete-account` sesuai Tahap 3. |
| **`Forbidden: role and is_premium cannot be modified by client`** | Ada percobaan mengubah `role` atau `is_premium` langsung dari client Flutter. | Ini **normal dan disengaja** demi keamanan! Ubah `role` hanya lewat SQL Editor, dan ubah `is_premium` hanya lewat Edge Function. |
| **Aplikasi seolah masih memakai data lokal (tidak masuk ke Supabase)** | Aplikasi dijalankan pakai `flutter run` biasa tanpa `--dart-define-from-file=.env.json`. | Pastikan file `.env.json` sudah terisi benar dan jalankan ulang dengan `flutter run --dart-define-from-file=.env.json`. |
| **Foto riwayat lama tidak muncul setelah >1 jam** | Signed URL bucket privat memang berlaku 1 jam demi keamanan. | Tarik/buka ulang halaman Riwayat agar aplikasi otomatis meminta Signed URL baru. |
| **`npx` atau `supabase` tidak dikenali di PowerShell** | Node.js belum terinstall di laptop. | Gunakan **Cara B (Browser Dashboard Supabase)** di Tahap 3, atau install Node.js LTS dari [nodejs.org](https://nodejs.org) lalu buka ulang PowerShell. |
