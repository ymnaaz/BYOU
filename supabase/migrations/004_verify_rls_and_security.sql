-- ============================================================================
-- COCOKIN Supabase Migration 004: Verifikasi Schema, RLS, Trigger, & Storage
-- Jalankan di Supabase SQL Editor setelah 001, 002, dan 003 selesai diterapkan.
-- Skrip ini bersifat read-only / diagnostik (tidak mengubah data produksi).
-- ============================================================================

-- 1. Pastikan seluruh 6 tabel utama ada dan RLS aktif (`rowsecurity = true`)
SELECT
  schemaname,
  tablename,
  rowsecurity AS rls_enabled
FROM pg_tables
WHERE schemaname = 'public'
  AND tablename IN (
    'profiles',
    'products',
    'shades',
    'analysis_history',
    'analysis_recommendations',
    'premium_subscriptions'
  )
ORDER BY tablename;

-- 2. Pastikan seluruh policy RLS terpasang pada 6 tabel utama
SELECT
  tablename,
  policyname,
  cmd AS operation,
  roles
FROM pg_policies
WHERE schemaname = 'public'
ORDER BY tablename, policyname;

-- 3. Pastikan trigger keamanan `on_auth_user_created` dan `trg_protect_profile_privileged_fields` aktif
SELECT
  trigger_schema,
  event_object_table,
  trigger_name,
  action_timing,
  event_manipulation
FROM information_schema.triggers
WHERE trigger_name IN (
  'on_auth_user_created',
  'trg_protect_profile_privileged_fields',
  'trg_profiles_updated_at',
  'trg_products_updated_at',
  'trg_premium_subs_updated_at'
)
ORDER BY event_object_table, trigger_name;

-- 4. Pastikan constraint idempotensi riwayat analisis `(user_id, analysis_id)` & rekomendasi `(history_id, product_id)` ada
SELECT
  table_name,
  constraint_name,
  constraint_type
FROM information_schema.table_constraints
WHERE table_schema = 'public'
  AND constraint_name IN (
    'uq_analysis_history_user_session',
    'uq_analysis_recs_history_product',
    'uq_shades_product_name'
  )
ORDER BY table_name;

-- 5. Pastikan jumlah seed produk (32) dan shades sudah masuk
SELECT
  (SELECT COUNT(*) FROM public.products WHERE is_active = TRUE) AS active_products_count,
  (SELECT COUNT(*) FROM public.shades) AS total_shades_count;

-- 6. Pastikan bucket Storage bersifat PRIVAT (`public = false`) beserta batas ukuran & MIME type
SELECT
  id,
  name,
  public AS is_public_should_be_false,
  file_size_limit,
  allowed_mime_types
FROM storage.buckets
WHERE id IN ('analysis-images', 'profile-photos')
ORDER BY id;

-- 7. Pastikan policy Storage untuk `analysis-images` dan `profile-photos` aktif
SELECT
  policyname,
  cmd AS operation,
  roles
FROM pg_policies
WHERE schemaname = 'storage'
  AND tablename = 'objects'
  AND (
    policyname LIKE 'analysis_images_%'
    OR policyname LIKE 'profile_photos_%'
  )
ORDER BY policyname;
