-- ============================================================================
-- COCOKIN Supabase Migration 002: Row Level Security (RLS) & Storage Policies
-- ============================================================================

-- ----------------------------------------------------------------------------
-- ENABLE RLS ON ALL APPLICATION TABLES
-- ----------------------------------------------------------------------------
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.shades ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.analysis_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.analysis_recommendations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.premium_subscriptions ENABLE ROW LEVEL SECURITY;

-- ----------------------------------------------------------------------------
-- 1. PROFILES POLICIES
-- Owner can read & update non-privileged fields (role & is_premium protected by trigger).
-- Account deletion must go through the authenticated 'delete-account' Edge Function.
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "profiles_select_own" ON public.profiles;
CREATE POLICY "profiles_select_own"
  ON public.profiles FOR SELECT
  TO authenticated
  USING (auth.uid() = id);

DROP POLICY IF EXISTS "profiles_update_own" ON public.profiles;
CREATE POLICY "profiles_update_own"
  ON public.profiles FOR UPDATE
  TO authenticated
  USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id);

-- ----------------------------------------------------------------------------
-- 2. PRODUCTS & SHADES POLICIES
-- Public read supports State A browsing without login.
-- Mutations are strictly restricted to server-verified admins via public.is_admin().
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "products_select_public" ON public.products;
CREATE POLICY "products_select_public"
  ON public.products FOR SELECT
  TO anon, authenticated
  USING (is_active = TRUE OR public.is_admin());

DROP POLICY IF EXISTS "products_admin_insert" ON public.products;
CREATE POLICY "products_admin_insert"
  ON public.products FOR INSERT
  TO authenticated
  WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "products_admin_update" ON public.products;
CREATE POLICY "products_admin_update"
  ON public.products FOR UPDATE
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "products_admin_delete" ON public.products;
CREATE POLICY "products_admin_delete"
  ON public.products FOR DELETE
  TO authenticated
  USING (public.is_admin());

DROP POLICY IF EXISTS "shades_select_public" ON public.shades;
CREATE POLICY "shades_select_public"
  ON public.shades FOR SELECT
  TO anon, authenticated
  USING (TRUE);

DROP POLICY IF EXISTS "shades_admin_insert" ON public.shades;
CREATE POLICY "shades_admin_insert"
  ON public.shades FOR INSERT
  TO authenticated
  WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "shades_admin_update" ON public.shades;
CREATE POLICY "shades_admin_update"
  ON public.shades FOR UPDATE
  TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "shades_admin_delete" ON public.shades;
CREATE POLICY "shades_admin_delete"
  ON public.shades FOR DELETE
  TO authenticated
  USING (public.is_admin());

-- ----------------------------------------------------------------------------
-- 3. ANALYSIS HISTORY POLICIES (Strict per-user isolation)
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "history_select_own" ON public.analysis_history;
CREATE POLICY "history_select_own"
  ON public.analysis_history FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "history_insert_own" ON public.analysis_history;
CREATE POLICY "history_insert_own"
  ON public.analysis_history FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "history_update_own" ON public.analysis_history;
CREATE POLICY "history_update_own"
  ON public.analysis_history FOR UPDATE
  TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "history_delete_own" ON public.analysis_history;
CREATE POLICY "history_delete_own"
  ON public.analysis_history FOR DELETE
  TO authenticated
  USING (auth.uid() = user_id);

-- ----------------------------------------------------------------------------
-- 4. ANALYSIS RECOMMENDATIONS POLICIES (Per-user isolation + history ownership)
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "recs_select_own" ON public.analysis_recommendations;
CREATE POLICY "recs_select_own"
  ON public.analysis_recommendations FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "recs_insert_own" ON public.analysis_recommendations;
CREATE POLICY "recs_insert_own"
  ON public.analysis_recommendations FOR INSERT
  TO authenticated
  WITH CHECK (
    auth.uid() = user_id
    AND EXISTS (
      SELECT 1
      FROM public.analysis_history h
      WHERE h.id = history_id
        AND h.user_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS "recs_update_own" ON public.analysis_recommendations;
CREATE POLICY "recs_update_own"
  ON public.analysis_recommendations FOR UPDATE
  TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (
    auth.uid() = user_id
    AND EXISTS (
      SELECT 1
      FROM public.analysis_history h
      WHERE h.id = history_id
        AND h.user_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS "recs_delete_own" ON public.analysis_recommendations;
CREATE POLICY "recs_delete_own"
  ON public.analysis_recommendations FOR DELETE
  TO authenticated
  USING (auth.uid() = user_id);

-- ----------------------------------------------------------------------------
-- 5. PREMIUM SUBSCRIPTIONS POLICIES
-- Owner can view own subscription history; writes only via service_role / Edge Functions.
-- ----------------------------------------------------------------------------
DROP POLICY IF EXISTS "subs_select_own" ON public.premium_subscriptions;
CREATE POLICY "subs_select_own"
  ON public.premium_subscriptions FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);

-- ----------------------------------------------------------------------------
-- 6. SUPABASE STORAGE BUCKETS & OWNER-ONLY RLS POLICIES
-- ----------------------------------------------------------------------------
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES
  (
    'analysis-images',
    'analysis-images',
    FALSE,
    5242880, -- 5 MB
    ARRAY['image/jpeg', 'image/png', 'image/webp']
  ),
  (
    'profile-photos',
    'profile-photos',
    FALSE,
    2097152, -- 2 MB
    ARRAY['image/jpeg', 'image/png', 'image/webp']
  )
ON CONFLICT (id) DO UPDATE SET
  public = EXCLUDED.public,
  file_size_limit = EXCLUDED.file_size_limit,
  allowed_mime_types = EXCLUDED.allowed_mime_types;

DROP POLICY IF EXISTS "analysis_images_owner_all" ON storage.objects;
CREATE POLICY "analysis_images_owner_all"
  ON storage.objects FOR ALL
  TO authenticated
  USING (
    bucket_id = 'analysis-images'
    AND (storage.foldername(name))[1] = auth.uid()::text
  )
  WITH CHECK (
    bucket_id = 'analysis-images'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

DROP POLICY IF EXISTS "profile_photos_owner_all" ON storage.objects;
CREATE POLICY "profile_photos_owner_all"
  ON storage.objects FOR ALL
  TO authenticated
  USING (
    bucket_id = 'profile-photos'
    AND (storage.foldername(name))[1] = auth.uid()::text
  )
  WITH CHECK (
    bucket_id = 'profile-photos'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );
