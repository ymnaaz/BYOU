# COCOKIN — Project Progress & Remaining Work Report

**Repository:** `ymnaaz/COCOKIN`  
**Branch:** `main` (Commit `2492618`)  
**Check date:** 30 November 2026  
**Scope:** Flutter mobile application

> This report reflects the current source on `main` (up to commit `2492618`), verified with `flutter analyze` (`No issues found!`), `flutter test` (`47` tests passed), and physical Android device testing (`24040RN64Y`).

---

## 1. Overall Status

| Area | Status |
|---|---|
| Flutter app shell & navigation | DONE |
| Session/page persistence (`AppStorageHelper`) | DONE |
| Android Back handling | DONE |
| Beranda latest analysis card & clean AppBar | DONE |
| Premium Free/Premium | DONE |
| Email validation | DONE |
| Password hashing (salted + legacy auto-upgrade) | DONE (LOCAL/CLIENT HASH) |
| Profile settings (name, email, camera/gallery photo) | DONE |
| Forgot Password | IMPLEMENTED / VERIFY |
| Change Password | DONE / RLS REVIEW |
| Delete Account | DONE / RLS REVIEW |
| Membership Supabase refresh (server-first priority) | DONE |
| Analysis auto-save & `analysis_id` | DONE |
| One analysis = one history record (idempotency) | DONE |
| Analysis photo persistence & display on Result | DONE |
| History detail/session (`DetailRiwayatPage`) | DONE |
| Delete history & switch active analysis result | DONE |
| Historical recommendations (`analysis_recommendations` refs) | DONE |
| Product catalog without analysis (State A) | DONE |
| Personalized product state separation (State B) | DONE |
| Product scoring +3/+2/+2 | DONE |
| Best matching shade ranking | DONE |
| External marketplace opening (Shopee / Tokopedia) | DONE |
| Camera switch cleanup | DONE |
| Front camera non-mirrored image | DONE |
| Camera permission handling (`shouldShowCameraRationale`) | DONE |
| Loading auto-transition | DONE |
| AI/technical copy cleanup | DONE |
| Legacy duplicate page cleanup | DONE |
| External AI model & Midtrans (`origin/pembayaran`) | SEPARATE / PENDING MERGE |
| Large UI redesign | NOT REQUIRED |

---

# 2. Features Already Completed

## 2.1 Main Application Shell

Implemented:

- Flutter Material app
- main navigation
- session persistence
- current page persistence
- selected product persistence
- latest analysis persistence
- Android Back handling
- navigation between analysis, result, history, products, profile, and Premium

**Status: DONE**

---

## 2.2 Premium System

The Premium system is already implemented.

### Free

- Skin Tone visible
- Undertone visible
- Personal Color locked
- Maximum 2 products per category

### Premium

- Personal Color unlocked
- Full recommendations available

`premium_access_helper.dart` contains:

- `AccountType.free`
- `AccountType.premium`
- recommendation filtering
- product access protection
- local account tier storage

The upgrade flow also calls the existing Premium API/storage mechanism.

**Status: DONE**

**Instruction:** Do not redesign or rewrite this system unless a regression is found.

---

# 3. Account & Authentication

## 3.1 Email Validation

Current code already has a dedicated `ApiService.isValidEmail()`.

It validates a format similar to:

`local-part@domain.extension`

Invalid examples are rejected:

- `yume`
- `yume@`
- `@gmail.com`
- `yume@gmail`
- `yume.gmail.com`

**Status: DONE**

Still perform manual testing before final submission.

---

## 3.2 Forgot Password

Login currently contains a `Lupa Password` flow.

`ApiService.requestPasswordReset()` exists and attempts to use Supabase Auth recovery.

**Status: IMPLEMENTED — NEEDS END-TO-END VERIFICATION**

Need to verify:

1. Existing email
2. Reset email actually arrives
3. Reset link works
4. User can set a new password
5. New password can be used to login
6. Invalid email behavior is correct

Important: the application still relies heavily on the custom `pengguna` table. Do not assume Supabase Auth recovery automatically updates the password stored in `pengguna`.

---

## 3.3 Change Password & Password Security

Profile contains an `Ubah Password` dialog with:

- old password
- new password
- confirmation
- minimum 8-character validation
- validation rejecting `newPassword == oldPassword`
- API request

**Status: DONE (CLIENT/BACKEND SALTED HASH) — SUPABASE RLS REVIEW RECOMMENDED**

`PasswordSecurityHelper` now hashes passwords with per-password random salt (`ckhash_v1$...`) and constant-time verification across both `AuthController` and `ApiService`, while auto-migrating legacy plaintext passwords upon login. Note: Supabase REST requests still use the custom `pengguna` table with `anon` key, so Supabase Row-Level Security (RLS) or server-side Edge Functions should be reviewed before production deployment.

---

## 3.4 Delete Account & Profile Management

Profile contains:

- `Pengaturan Profil` (edit name, email/account, and profile photo via Camera or Gallery, with local persistence & email migration)
- `Hapus Akun` with a confirmation dialog that surfaces server errors if deletion fails instead of silently clearing local state.

**Status: DONE — RLS VERIFICATION RECOMMENDED**

---

## 3.5 Membership Synchronization

The application has a Supabase membership refresh mechanism using `status_premium` with deterministic priority (`resolveMembershipAccountType`):

1. Supabase/server status (always wins when reachable)
2. local account-tier storage (offline fallback)
3. local session

**Status: DONE**

---

# 4. Analysis History

**Status: DONE**

Implemented in `AnalysisHistoryStore`, `AnalysisController`, `ApiService`, `LoadingPage`, `HasilPage`, `RiwayatPage`, and `DetailRiwayatPage`:

- Unique `analysis_id` (`anl_<micros>_<hex>`) generated once per capture session and passed through Camera → Loading → Analysis → Save → Result → History.
- Idempotent auto-save (`1 analysis_id = 1 history record`) in local store, Dart backend, and Supabase.
- Per-user history isolation (no cross-user leakage when user has 0 records).
- Delete history session with confirmation dialog (and automatic fallback to the next newest session if the active one is deleted).
- Ability to switch/use any history session (or 1-tap "Gunakan Hasil Analisis Terbaru") as the active analysis for product matching.

---

# 5. Analysis Photo History & Result Photo

**Status: DONE**

- Analyzed photos are persisted locally (`analysis-images/{user}/{analysis_id}.jpg`) and uploaded to Supabase Storage (`uploadAnalysisPhoto`) when available.
- `HasilPage` now displays the analyzed face photo directly above the Skin Tone & Undertone cards.

---

# 6. History Detail

**Status: DONE**

`RiwayatPage` opens `DetailRiwayatPage` showing the session's photo, timestamp, `analysis_id`, Skin Tone, Undertone, Personal Color (respecting Free/Premium), and saved product/shade recommendations for that session.

---

# 7. Historical Recommendations

**Status: DONE**

Each `AnalysisHistorySession` stores `AnalysisRecommendationRef` items (`productId`, `shadeName`, `shadeHex`, `ranking`, `score`) without duplicating the full catalog.

---

# 8. Product Catalog & State A/B Matching

**Status: DONE**

Implemented in `ProductMatchingHelper`, `RekomendasiPage`, `DetailProdukPage`, and `MainMobileShell`:

- **State A (`_latestAnalysisResult == null`)**:
  - Users can browse the general product catalog without logging in or running an analysis first.
  - Personal claims (`Cocok untuk:...`, `Rekomendasi untukmu`, `whyMatch`) are hidden when no analysis exists.
- **State B (`_latestAnalysisResult != null`)**:
  - Deterministic scoring (`Personal Color = +3`, `Undertone = +2`, `Skin Tone = +2`) evaluates all shades per parent product.
  - Each parent product appears once, displaying its highest-scoring shade as the primary shade, sorted descending by match score.
  - Automatically re-ranks when a new AI analysis completes or when switching active history sessions.
- **External Marketplace Links (`Shopee` & `Tokopedia`)**:
  - `DetailProdukPage` opens external URLs directly via Android `Intent.ACTION_VIEW` (`cocokin/external_url` MethodChannel) and `<queries>` manifest declarations.

---

# 9. Camera, Loading, & UI Polish

**Status: DONE**

- **Camera**: Single switch control, non-mirrored front camera normalization, and `shouldShowCameraRationale` native permission handling in `MainActivity.kt` + `KameraPage`.
- **Loading**: Auto-transitions directly to `HasilPage` upon completion without extra buttons or `Yang akan kamu dapatkan` blocks.
- **UI Copywriting & Beranda**: Technical/AI-demo terms (`CIE-L*a*b*`, `ITA`, `RGB/HSV`, `model AI`) removed from user-facing screens; Beranda displays the latest analysis card below `Cara Kerja Cocokin`; 7 unused legacy page files removed.

---

# 17. Implementation Roadmap

## STEP 2 — Account & Authentication

- [x] Email validation
- [x] Forgot Password UI
- [x] Change Password UI
- [x] Delete Account UI & error surfacing
- [x] Salted password hashing + legacy auto-migration (`PasswordSecurityHelper`)
- [x] Profile management (name, email, camera/gallery profile photo)
- [x] Membership refresh mechanism (server-first priority)
- [ ] Full Supabase Auth / RLS migration for production (currently uses custom `pengguna` table with `anon` key)

---

## STEP 3 — Analysis History

- [x] Generate unique `analysis_id`
- [x] Pass `analysis_id` through analysis flow
- [x] Auto-save exactly once
- [x] Duplicate/idempotency protection (`1 analysis_id = 1 history record`)
- [x] Save analysis photo (local `analysis-images/` + Supabase Storage upload)
- [x] Display analyzed photo on `HasilPage`
- [x] Preserve analysis result snapshot & product/shade recommendation references
- [x] Build history detail (`DetailRiwayatPage`) & reopen previous analysis
- [x] Delete history session & switch/use latest analysis result

---

## STEP 4 — Camera

- [x] Remove duplicate switch-camera control
- [x] Fix/verify front-camera mirroring
- [x] Normalize orientation
- [x] Handle denied & permanently denied permission (`shouldShowCameraRationale`)
- [x] Avoid permission loops
- [x] Test on physical Android (`24040RN64Y`)

---

## STEP 5 — Product Catalog & Matching

- [x] Allow browsing without analysis
- [x] Remove dummy default analysis state (`_latestAnalysisResult` nullable)
- [x] State A: no analysis → general catalog without personal claims
- [x] State B: analyzed → personalized catalog with `+3/+2/+2` scoring & best shade selection
- [x] One card per parent product & preserve shade selection
- [x] Open Shopee & Tokopedia URLs externally (`Intent.ACTION_VIEW`)
- [x] Keep Free/Premium limits unchanged

---

## STEP 6 — Loading & UI Cleanup

- [x] Auto-transition from Loading to Result
- [x] Remove unnecessary result button & `Yang akan kamu dapatkan`
- [x] Simplify technical/AI copywriting
- [x] Display latest analysis card on Beranda (below Cara Kerja) & clean AppBar
- [x] Remove unused legacy duplicate page files

---

# 18. Verification & Remaining External Scope

- **Automated Verification (`2492618`)**:
  - `flutter analyze`: `No issues found!`
  - `flutter test`: `47` tests passed (`auth_account_step2_test.dart`, `analysis_history_step3_test.dart`, `camera_step4_test.dart`, `product_catalog_step5_test.dart`, `loading_ui_step6_test.dart`, `premium_feature_test.dart`, `widget_test.dart`)
  - Physical Android device install & smoke verification: `24040RN64Y` (Android 16)
- **Remaining Outside Current Scope / Future Work**:
  - External Python AI detection model refinement (developed separately)
  - Review & merge of `origin/pembayaran` (Midtrans sandbox payment gateway & edge functions)
  - Supabase RLS / Auth hardening for production deployment

