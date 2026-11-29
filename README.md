# Cocokin

Aplikasi mobile Personal Color Analysis & Rekomendasi Makeup untuk mata kuliah Implementasi dan Pengembangan Perangkat Lunak (IPPL).

## Navigasi Aplikasi (4 Tab Utama)
1. **Beranda** — Pengenalan aplikasi, tombol cepat memulai analisis, panduan 3 langkah cara kerja, serta kartu **Hasil Analisis Terakhir** (dengan akses cepat ke Hasil & Riwayat).
2. **Analisis** — Pengambilan foto wajah dari kamera HP (dengan normalisasi orientasi/non-mirror & penanganan izin) atau galeri HP, halaman proses analisis dengan auto-transisi, serta halaman hasil yang menampilkan foto analisis, Skin Tone, Undertone, dan Personal Color.
3. **Produk** — Katalog produk makeup (Complexion, Lip Product, Blush, Eye Makeup) dengan filter kategori dan budget. Mendukung **State A** (katalog umum tanpa analisis & tanpa wajib login) serta **State B** (rekomendasi terpersonalisasi dengan scoring deterministik `+3` Personal Color, `+2` Undertone, `+2` Skin Tone & pemilihan shade terbaik), serta tautan eksternal langsung ke Shopee & Tokopedia.
4. **Akun** — Profil pengguna (foto profil dari kamera/galeri, **Pengaturan Profil** nama & email), aktivasi **Akses Premium**, ubah/lupa password, hapus akun, serta **Riwayat Analisis** sesi persisten (detail sesi, hapus riwayat, & pilih/gunakan hasil analisis terbaru).

## Fitur Reguler vs Akses Premium
- **Akun Reguler (Gratis):**
  - Deteksi warna dasar kulit: **Skin Tone** (*Light, Medium, Deep*) dan **Undertone** (*Warm, Cool, Neutral*).
  - Menjelajahi katalog produk umum dan maksimal 2 rekomendasi produk per kategori.
- **Akses Premium:**
  - Membuka kunci hasil kategori **Personal Color** musiman (*Warm Autumn, Cool Summer, Warm Spring, Cool Winter*).
  - Membuka palet warna lengkap, deskripsi karakteristik kulit, dan seluruh rekomendasi produk.
  - Dapat diaktifkan melalui kartu **Buka Kunci Personal Color** di halaman **Akun** atau langsung pada kartu yang terkunci di halaman **Hasil Analisis**.

## Konsistensi Desain & Prinsip Anti-Regresi
1. **Design System Baku:**
   - Seluruh halaman mengacu pada sistem warna `CocokinColors` (`primaryMauve`, `bgMain`, `bgCard`, `textDark`, `borderLight`) dengan tipografi serif (`Georgia`) untuk judul dan sans-serif bersih untuk teks isi.
   - Desain mengutamakan tampilan aplikasi mobile kecantikan yang bersih dan natural, tanpa istilah teknis/artifisial pada copywriting pengguna.
2. **Prinsip Anti-Regresi (Fitur Terkunci/Stabil):**
   - Fitur yang telah diuji dan stabil (seperti *Live Camera Viewfinder* dengan panduan oval wajah, *Toggle* visibilitas password, interaksi pan/zoom foto, sistem sesi riwayat `1 analysis_id = 1 record`, dan navigasi 4 tab) **tidak boleh dirusak saat ada pembaruan pada modul lain**.
   - Perubahan baru bersifat modular melalui helper terpisah di `lib/services/`.

## Struktur Kode (`lib/`)
### 1. Halaman Antarmuka (`lib/halaman/`)
- `lib/main.dart` — Shell utama aplikasi, manajemen state sesi, & navigasi 4 tab
- `lib/halaman/beranda_page.dart` — Halaman Beranda, Cara Kerja, & kartu Hasil Analisis Terakhir
- `lib/halaman/auth_page.dart` — Halaman Masuk, Daftar Akun, & Lupa Password
- `lib/halaman/kamera_page.dart` — Halaman Ambil Foto Wajah (Kamera HP, Galeri, & izin kamera)
- `lib/halaman/loading_page.dart` — Halaman Proses Analisis dengan auto-transisi & auto-save sesi
- `lib/halaman/hasil_page.dart` — Halaman Hasil Analisis (menampilkan foto analisis), Buka Kunci Premium, & simpan riwayat
- `lib/halaman/riwayat_page.dart` — Halaman daftar sesi Riwayat Analisis, hapus riwayat, & pilih hasil aktif
- `lib/halaman/detail_riwayat_page.dart` — Halaman Detail Sesi Riwayat (foto, hasil, & rekomendasi sesi tersebut)
- `lib/halaman/rekomendasi_page.dart` — Halaman Katalog Produk State A/B, Filter Kategori/Budget, & Ranking Shade
- `lib/halaman/detail_produk_page.dart` — Halaman Detail Produk, Pilihan Shade, & Tautan Eksternal Shopee/Tokopedia
- `lib/halaman/premium_page.dart` — Halaman informasi & aktivasi COCOKIN Premium
- `lib/halaman/profil_page.dart` — Halaman Akun, Foto Profil (Kamera/Galeri), Pengaturan Profil, Ubah Password, & Hapus Akun

### 2. Backend, Service, & Model (`lib/backend/`, `lib/services/`, `lib/models/`)
- `lib/backend/server.dart` — Server HTTP REST API utama & router
- `lib/backend/database_helper.dart` — Pengelola pembacaan & penyimpanan database JSON lokal
- `lib/backend/auth_controller.dart` — Controller backend untuk login, registrasi, lupa/ubah password, update profil, & hapus akun
- `lib/backend/analysis_controller.dart` — Controller backend untuk analisis warna, riwayat idempoten, hapus riwayat, & fitur premium
- `lib/backend/product_controller.dart` — Controller backend untuk katalog produk, filter budget, & CRUD admin
- `lib/backend/db.json` — Database JSON lokal
- `lib/services/api_service.dart` — Penghubung HTTP client antara Flutter, Local Dart Backend, Python AI Service, & Supabase Cloud
- `lib/services/password_security_helper.dart` — Hashing salted & verifikasi password (dengan auto-migrasi akun legacy)
- `lib/services/analysis_history_store.dart` — Penyimpanan sesi riwayat idempoten & foto analisis lokal
- `lib/services/app_storage_helper.dart` — Resolusi direktori penyimpanan lokal aplikasi & foto profil
- `lib/services/camera_image_helper.dart` — Normalisasi orientasi & un-mirror foto kamera depan
- `lib/services/premium_access_helper.dart` — Pembatasan akses Free vs Premium & prioritas sinkronisasi membership
- `lib/services/product_matching_helper.dart` — Pemisahan State A/B katalog & scoring deterministik shade (`+3/+2/+2`)
- `lib/models/product_model.dart` — Model data produk, hasil analisis, & sesi riwayat (`AnalysisHistorySession`)

## Pengujian & Verifikasi
Jalankan perintah berikut untuk verifikasi kualitas kode dan suite pengujian:
```bash
flutter analyze
flutter test
```
Cakupan pengujian di `test/`:
- `test/auth_account_step2_test.dart` — Validasi email, hashing password, autentikasi, sinkronisasi membership, & UI Auth/Profil
- `test/analysis_history_step3_test.dart` — Idempotensi riwayat, isolasi pengguna, penyimpanan foto, & UI Riwayat/Detail Riwayat
- `test/camera_step4_test.dart` — Un-mirror kamera depan, switch kamera, izin kamera, & `AppStorageHelper`
- `test/product_catalog_step5_test.dart` — State A/B katalog, scoring `+3/+2/+2`, hapus riwayat, & pergantian hasil analisis aktif
- `test/loading_ui_step6_test.dart` — Auto-transisi halaman Loading & pembersihan copywriting teknis/AI
- `test/premium_feature_test.dart` — Pembatasan akses & UI Free vs Premium
- `test/widget_test.dart` — Smoke test aplikasi utama
