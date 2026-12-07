# BYOU

Aplikasi mobile **Personal Color Analysis & Rekomendasi Makeup** berbasis Flutter untuk mata kuliah Implementasi dan Pengembangan Perangkat Lunak (IPPL).

- **Backend Data & Auth:** Supabase Cloud (Auth, PostgreSQL, Storage, Edge Functions Midtrans)
- **Backend AI:** [BYOU-AI](https://github.com/ymnaaz/BYOU-AI) (FastAPI — Face Detection, Skin Tone, & Personal Color)

---

## Navigasi Aplikasi (4 Tab Utama)
1. **Beranda** — Pengenalan aplikasi, tombol cepat memulai analisis, panduan 3 langkah cara kerja, serta kartu **Hasil Analisis Terakhir**.
2. **Analisis** — Pengambilan foto wajah dari kamera HP atau galeri, pengiriman foto ke server **BYOU-AI**, *quality feedback* (wajah tidak terdeteksi, buram, gelap/terang), serta halaman hasil (**Skin Tone** & **Personal Color**).
3. **Produk** — Katalog produk makeup (Complexion, Lip Product, Blush, Eye Makeup) dari Supabase dengan pilihan *multi-shade* dinamis, filter kategori/budget, rekomendasi terpersonalisasi, dan tautan Shopee/Tokopedia.
4. **Akun** — Profil pengguna, aktivasi **Akses Premium** (Midtrans Sandbox), ubah/lupa password, hapus akun, serta **Riwayat Analisis** sesi persisten.

---

## Cara Menjalankan & Build APK (Singkat)

### 1. Siapkan file `.env.json` di root folder `BYOU`
Gabungkan kredensial **Supabase** dan alamat server **BYOU-AI** dalam **1 file** agar produk Supabase dan AI aktif bersamaan:

- **Opsi A — Beda Wi-Fi / Pakai Paket Data (via ngrok / cloud HTTPS):**
  ```json
  {
    "SUPABASE_URL": "https://<project>.supabase.co",
    "SUPABASE_ANON_KEY": "<supabase_anon_key>",
    "BYOU_AI_URL": "https://<domain-tetap-kamu>.ngrok-free.app"
  }
  ```
- **Opsi B — Satu Wi-Fi Lokal (IP LAN laptop):**
  ```json
  {
    "SUPABASE_URL": "https://<project>.supabase.co",
    "SUPABASE_ANON_KEY": "<supabase_anon_key>",
    "BYOU_AI_HOST": "192.168.1.x"
  }
  ```

### 2. Jalankan atau Build APK
```powershell
# Install dependencies
flutter pub get

# Jalankan di emulator / HP (debug)
flutter run --dart-define-from-file=.env.json

# Build APK release untuk di-install ke HP
flutter build apk --release --dart-define-from-file=.env.json
```
Hasil APK tersimpan di `build\app\outputs\flutter-apk\app-release.apk`.

> **Catatan:** Pastikan server [BYOU-AI](https://github.com/ymnaaz/BYOU-AI) (`uvicorn src.api.app:app --host 0.0.0.0 --port 8000` + `ngrok` jika pakai Opsi A) sudah menyala sebelum melakukan analisis foto di aplikasi.

---

## Struktur Kode (`lib/`)
- `lib/main.dart` — Shell utama aplikasi, manajemen state sesi, & navigasi 4 tab
- `lib/halaman/` — Halaman UI (`beranda`, `auth`, `kamera`, `loading`, `hasil`, `riwayat`, `detail_riwayat`, `rekomendasi`, `detail_produk`, `premium`, `profil`)
- `lib/services/` — Integrasi & helper (`api_service.dart`, `supabase_config.dart`, `midtrans_payment_config.dart`, `analysis_history_store.dart`, `camera_image_helper.dart`, `premium_access_helper.dart`, `product_matching_helper.dart`)
- `lib/models/product_model.dart` — Model data produk, shade, hasil analisis, & sesi riwayat
- `supabase/` — Migrasi SQL katalog/shade & Edge Functions aktivasi premium

---

## Pengujian & Verifikasi
```powershell
flutter analyze
flutter test
```
