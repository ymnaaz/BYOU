# COCOKIN — Project Progress & Remaining Work Report

**Repository:** `ymnaaz/COCOKIN`  
**Branch:** `main`  
**Check date:** 30 November 2026  
**Scope:** Flutter mobile application

> This report is based on the current source visible in the public `main` branch. It separates features that are implemented in code from features that still require implementation or functional/security verification.

---

## 1. Overall Status

| Area | Status |
|---|---|
| Flutter app shell & navigation | DONE |
| Session/page persistence | DONE |
| Android Back handling | DONE |
| Premium Free/Premium | DONE |
| Email validation | DONE |
| Forgot Password | IMPLEMENTED / VERIFY |
| Change Password | IMPLEMENTED / SECURITY REVIEW |
| Delete Account | IMPLEMENTED / SECURITY REVIEW |
| Membership Supabase refresh | IMPLEMENTED / VERIFY |
| Analysis auto-save | PARTIAL |
| One analysis = one history record | NOT DONE |
| Analysis photo persistence | NOT DONE |
| History detail/session | NOT DONE |
| Historical recommendations | NOT DONE |
| Product catalog without analysis | NOT DONE |
| Personalized product state separation | NOT DONE |
| Product scoring +3/+2/+2 | NOT DONE |
| Best matching shade ranking | NOT DONE |
| External marketplace opening | NOT DONE |
| Camera switch cleanup | NEEDS FIX / VERIFY |
| Front camera non-mirrored image | NEEDS FIX / VERIFY |
| Camera permission handling | NEEDS FIX |
| Loading auto-transition | NOT DONE |
| AI/technical copy cleanup | NOT DONE |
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

## 3.3 Change Password

Profile contains an `Ubah Password` dialog with:

- old password
- new password
- confirmation
- minimum 8-character validation
- API request

**Status: IMPLEMENTED — SECURITY REVIEW REQUIRED**

Current code directly reads/comparisons the `password` field in the `pengguna` table and updates that field.

Therefore password handling is currently a major security concern.

This should not yet be considered production-secure.

---

## 3.4 Delete Account

Profile contains:

`Hapus Akun`

with a confirmation dialog.

The current flow attempts to remove related records and then remove the user record, followed by clearing local session/account-tier state.

**Status: IMPLEMENTED — SECURITY & DATABASE VERIFICATION REQUIRED**

Need to verify:

- authorization
- user cannot delete another account
- all related records are handled
- no orphan data remains
- deleted account cannot log in
- local session is cleared
- local Premium status is cleared

---

## 3.5 Membership Synchronization

The application now has a Supabase membership refresh mechanism using `status_premium`.

The login flow calls membership refresh after successful authentication.

Priority should remain:

1. Supabase/server status
2. local account-tier storage
3. local session

**Status: IMPLEMENTED — NEEDS VERIFICATION**

---

# 4. Analysis History

This is currently the biggest unfinished functional area.

## 4.1 Auto-Save

`AnalysisController.handleAnalyzePhoto()` already automatically creates a history record after analysis.

Current record contains information such as:

- generated ID
- user email
- date
- Skin Tone
- Undertone
- Personal Color
- summary
- confidence
- palette
- metrics
- source

**Status: PARTIAL — AUTO-SAVE EXISTS**

---

## 4.2 Unique `analysis_id`

Current history ID is generated from the current timestamp.

It is not yet a proper analysis-session identifier passed consistently through the entire analysis flow.

**Status: NOT DONE**

Required:

```text
analysis_id
```

generated once for one analysis session.

Flow:

```text
Camera
↓
Loading
↓
Analysis
↓
Save
↓
Result
↓
History
```

All of these should refer to the same `analysis_id`.

---

## 4.3 Duplicate Prevention

Current backend inserts the history record directly.

There is no confirmed idempotency mechanism guaranteeing:

```text
1 analysis_id = 1 history record
```

Required:

- save once → 1 record
- save twice → 1 record
- save 10 times → 1 record

Protection should exist as much as practical in:

- client/UI
- service/backend
- database

**Status: NOT DONE**

---

# 5. Analysis Photo History

The desired behavior is:

```text
Take photo
↓
Analyze
↓
Upload photo to Supabase Storage
↓
Save photo reference in history
↓
User can reopen the old analysis later
```

Recommended conceptual storage:

```text
analysis-images/
    {user_id}/
        {analysis_id}.jpg
```

The database should store:

`photo_url`

rather than the binary image itself.

**Status: NOT DONE**

---

# 6. History Detail

Current `RiwayatPage` can fetch and display history cards containing information such as date, Skin Tone, and Undertone.

However, it is not yet a complete historical analysis-detail system.

The current recommendation button navigates to the general recommendation page rather than opening a specific historical analysis session.

**Status: NOT DONE**

Desired:

```text
Riwayat
↓
Pilih analisis 30 Nov
↓
Detail Riwayat
├── Foto saat analisis
├── Skin Tone
├── Undertone
├── Personal Color
└── Rekomendasi saat itu
```

---

# 7. Historical Recommendations

Each analysis session should preserve which product/shade was recommended at that time.

Recommended conceptual relation:

```text
analysis_history
    analysis_id
    user_id
    photo_url
    skin_tone
    undertone
    personal_color
    created_at

analysis_recommendations
    id
    analysis_id
    product_id
    shade_id
    ranking
    score
```

Do not duplicate all product information inside every history record.

Use product/shade IDs as references.

**Status: NOT DONE**

---

# 8. Product Catalog

The application already has a product catalog foundation and a `ProductModel` containing:

- product ID
- name
- brand
- selected shade
- price
- category
- description
- match explanation
- all shades
- Shopee URL
- Tokopedia URL

There is also a backend product fetch.

However, the final catalog behavior still needs correction.

**Status: PARTIAL**

---

# 9. Product State A — No Analysis

Required:

```text
Produk
↓
General catalog
```

A user who has never analyzed must still be able to browse:

- product
- brand
- category
- price
- shades
- product detail
- marketplace link

But must NOT see personal claims such as:

- `Cocok untuk Warm Autumn`
- `Sesuai dengan undertone kamu`
- `Rekomendasi untuk kulitmu`

### Current problem

`main.dart` still initializes the latest analysis with a default result:

- Medium
- Warm
- Warm Autumn

Therefore the app does not yet have a true:

```text
latestAnalysis = null
```

state.

**Status: NOT DONE**

---

# 10. Product State B — Already Analyzed

After a real analysis exists, the product catalog should show personalized matching.

Example:

```text
Skin Tone: Medium
Undertone: Warm
Personal Color: Warm Autumn
```

Then products can show:

`Rekomendasi untukmu`

and identify the best matching shade.

**Status: PARTIAL / NOT FINAL**

---

# 11. Product Matching

Target deterministic scoring:

```text
Personal Color = +3
Undertone      = +2
Skin Tone      = +2
```

Example:

```text
Product A / Shade 120 = 7
Product B / Shade 23N = 5
Product C / Shade 02  = 2
```

The product should appear only once in the catalog.

The highest-scoring matching shade should become the main shade for the product card.

**Status: NOT DONE**

No need to introduce unnecessary machine-learning complexity here.

---

# 12. Product Detail & Shades

Current product detail already supports selecting different shades from `allShades`.

**Status: PARTIAL — SHADE SELECTION EXISTS**

Still needed:

- real shade image support
- matching status based on actual analysis
- no personal matching claims if no analysis exists
- historical recommendation should preserve the relevant product/shade reference

---

# 13. Marketplace Links

Current Shopee/Tokopedia buttons exist.

However, the current implementation displays a SnackBar containing the URL rather than actually opening the external link.

**Status: NOT DONE**

Required:

```text
Tap Shopee
↓
Open Shopee URL externally
```

and similarly for Tokopedia.

---

# 14. Camera

## Camera Switch

The audit identified duplicate switch-camera controls.

**Status: NEEDS FIX / VERIFY**

Keep only one switch-camera control.

---

## Front Camera Mirroring

The final analysis photo must not be horizontally mirrored.

**Status: NEEDS FIX / VERIFY**

Must be tested on the physical Android device.

---

## Camera Permission

Permission handling needs explicit states for:

- granted
- denied
- permanently denied

Avoid repeated permission request loops.

**Status: NEEDS FIX**

---

# 15. Loading Analysis

Current LoadingPage still contains:

- `COCOKIN AI COLOR ANALYSIS`
- CIE-Lab terminology
- ITA terminology
- RGB/HSV/CIE-Lab copy
- `Yang akan kamu dapatkan`
- `Lihat hasil analisis`

The analysis finishes, but the user still has to press a button to continue.

**Status: NOT DONE**

Desired:

```text
Camera
↓
Loading
↓
Analysis finishes
↓
Automatically open Result
```

No additional `Lihat hasil` button after completion.

---

# 16. UI / Copywriting Cleanup

The application should feel like a clean beauty/personal-color app, not an AI demo.

Technical user-facing copy still exists, for example:

- `COCOKIN AI COLOR ANALYSIS`
- `CIE-L*a*b*`
- `ITA`
- `RGB, HSV, CIE-Lab`
- model confidence terminology

**Status: NOT DONE**

Processing can remain technical internally.

User-facing copy should be simplified, e.g.:

`Menganalisis warna kulitmu...`

---

# 17. Implementation Roadmap

## STEP 2 — Account & Authentication

### Implemented

- [x] Email validation
- [x] Forgot Password UI
- [x] Change Password UI
- [x] Delete Account UI
- [x] Membership refresh mechanism

### Still required

- [ ] Forgot Password end-to-end test
- [ ] Change Password end-to-end test
- [ ] Password storage/security review
- [ ] Delete Account authorization review
- [ ] Foreign-key/dependency verification
- [ ] Membership refresh after app restart
- [ ] Ensure no service-role secret is exposed to Flutter

---

## STEP 3 — Analysis History

- [ ] Generate unique `analysis_id`
- [ ] Pass `analysis_id` through analysis flow
- [ ] Auto-save exactly once
- [ ] Duplicate/idempotency protection
- [ ] Save analysis photo to Supabase Storage
- [ ] Save `photo_url`
- [ ] Preserve analysis result snapshot
- [ ] Save product/shade recommendation references
- [ ] Build history detail
- [ ] Reopen previous analysis
- [ ] Show original photo
- [ ] Show original result
- [ ] Show recommendations belonging to that session
- [ ] Keep old history unchanged when a new analysis is performed

---

## STEP 4 — Camera

- [ ] Remove duplicate switch-camera control
- [ ] Fix/verify front-camera mirroring
- [ ] Normalize orientation
- [ ] Handle denied permission
- [ ] Handle permanently denied permission
- [ ] Avoid permission loops
- [ ] Test on physical Android

---

## STEP 5 — Product Catalog & Matching

- [ ] Allow browsing without analysis
- [ ] Remove dummy default analysis state
- [ ] Use nullable analysis state
- [ ] State A: no analysis → general catalog
- [ ] State B: analyzed → personalized catalog
- [ ] Implement +3/+2/+2 scoring
- [ ] Select best matching shade
- [ ] One card per parent product
- [ ] Preserve shade selection
- [ ] Remove personal claims when no analysis exists
- [ ] Open marketplace URLs externally
- [ ] Keep Free/Premium limits unchanged

### Important

Do NOT perform a large migration from the existing product/shade database to a new five-table schema unless a concrete technical requirement appears.

The existing product/shade data should be preserved.

---

## STEP 6 — Loading & UI Cleanup

- [ ] Auto-transition from Loading to Result
- [ ] Remove unnecessary result button
- [ ] Remove `Yang akan kamu dapatkan`
- [ ] Simplify technical copy
- [ ] Reduce AI-like wording
- [ ] Preserve existing visual identity
- [ ] Avoid large redesign

---

# 18. Important Architecture Findings

## Authentication

The current project uses a custom `pengguna` table and REST API rather than a clean Supabase Auth-only architecture.

The current code directly reads and updates the `password` field in `pengguna`.

This is the most important security concern found during the current source review.

Authentication should not be considered production-ready until this is addressed or explicitly accepted as a project limitation.

---

## Product Database

Do not perform a large product database migration right now.

Preserve the existing product/shade data.

Implement matching and catalog behavior around the existing structure first.

---

## History

The final history concept should be:

```text
ANALYSIS SESSION
├── photo
├── analysis result
└── recommendations
```

One session:

```text
1 analysis_id = 1 history session
```

A new analysis creates a new session and never overwrites an old one.

---

# 19. Recommended Priority

### Priority 1 — Analysis History

Complete:

```text
Camera
↓
Analysis
↓
analysis_id
↓
Save photo
↓
Save result
↓
Save recommendations
↓
Result
↓
History
↓
Reopen previous analysis
```

### Priority 2 — Product State A/B + Matching

Make the catalog work correctly with and without analysis.

### Priority 3 — Camera

Fix photo orientation, duplicate controls, and permission handling.

### Priority 4 — Loading

Make analysis transition directly to the result.

### Priority 5 — Authentication Security

Verify and improve password/account security.

### Priority 6 — Final UI Cleanup

Do this after functional flows are stable.

---

# 20. Final Assessment

COCOKIN is **not starting from zero**.

The following foundations are already present:

- Flutter mobile application
- navigation
- session persistence
- Premium system
- email validation
- authentication UI
- account settings UI
- analysis flow
- product catalog foundation
- product detail/shade selection
- history foundation

The largest remaining functional gap is:

> **A complete persistent Analysis History session system.**

The next implementation target should therefore be **STEP 3 — Analysis History**, followed by Product State A/B and matching.

