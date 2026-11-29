-- ============================================================================
-- COCOKIN Supabase Migration 001: Initial PostgreSQL Schema, Indexes & Triggers
-- Target: PostgreSQL 15+ (Supabase Cloud)
-- Idempotent: Safe to run on a fresh project or alongside legacy tables.
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ----------------------------------------------------------------------------
-- 1. PROFILES (1:1 with auth.users — NO password stored in application tables)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name TEXT NOT NULL CHECK (char_length(trim(full_name)) > 0),
  email TEXT NOT NULL UNIQUE,
  avatar_path TEXT, -- Storage path in bucket 'profile-photos': {user_id}/avatar.jpg
  role TEXT NOT NULL DEFAULT 'user' CHECK (role IN ('user', 'admin')),
  is_premium BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 2. PRODUCTS (Preserves existing 32 seeded products via legacy_id 101..132)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.products (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  legacy_id INTEGER UNIQUE,
  name TEXT NOT NULL,
  brand TEXT NOT NULL,
  category TEXT NOT NULL CHECK (
    category IN ('Complexion', 'Lip Product', 'Blush', 'Eye Makeup')
  ),
  product_type TEXT NOT NULL CHECK (
    product_type IN ('cushion', 'lip', 'blush', 'eyeshadow')
  ),
  description TEXT NOT NULL DEFAULT '',
  price INTEGER NOT NULL CHECK (price >= 0),
  shopee_url TEXT NOT NULL DEFAULT '',
  tokopedia_url TEXT NOT NULL DEFAULT '',
  image_url TEXT,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 3. SHADES (Child of products; retains multi-value matching metadata)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.shades (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id UUID NOT NULL REFERENCES public.products(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  color_hex TEXT NOT NULL CHECK (color_hex ~ '^#[0-9A-Fa-f]{6}$'),
  skin_tone TEXT NOT NULL DEFAULT '',
  undertone TEXT NOT NULL DEFAULT '',
  personal_color TEXT NOT NULL DEFAULT '',
  shade_image_url TEXT,
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT uq_shades_product_name UNIQUE (product_id, name)
);

-- ----------------------------------------------------------------------------
-- 4. ANALYSIS HISTORY (Strict DB-enforced idempotency: 1 analysis_id = 1 row)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.analysis_history (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  analysis_id TEXT NOT NULL,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  photo_path TEXT, -- Storage path in bucket 'analysis-images': {user_id}/{analysis_id}.jpg
  skin_tone TEXT NOT NULL,
  skin_tone_hex INTEGER NOT NULL,
  undertone TEXT NOT NULL,
  undertone_hex INTEGER NOT NULL,
  personal_color TEXT NOT NULL,
  summary TEXT NOT NULL DEFAULT '',
  confidence TEXT NOT NULL DEFAULT '85.0%',
  palette JSONB NOT NULL DEFAULT '[]'::jsonb,
  metrics JSONB,
  source TEXT NOT NULL DEFAULT 'ai_model',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT uq_analysis_history_user_session UNIQUE (user_id, analysis_id)
);

-- ----------------------------------------------------------------------------
-- 5. ANALYSIS RECOMMENDATIONS (References only — avoids duplicating products)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.analysis_recommendations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  history_id UUID NOT NULL REFERENCES public.analysis_history(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  product_id UUID NOT NULL REFERENCES public.products(id) ON DELETE CASCADE,
  shade_id UUID REFERENCES public.shades(id) ON DELETE SET NULL,
  shade_name TEXT NOT NULL,
  shade_hex INTEGER NOT NULL,
  ranking INTEGER NOT NULL CHECK (ranking >= 1),
  score INTEGER NOT NULL CHECK (score >= 0 AND score <= 7),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT uq_analysis_recs_history_product UNIQUE (history_id, product_id)
);

-- ----------------------------------------------------------------------------
-- 6. PREMIUM SUBSCRIPTIONS (Server-managed entitlement & audit trail)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.premium_subscriptions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  plan_name TEXT NOT NULL DEFAULT 'Cocokin Premium',
  provider TEXT NOT NULL DEFAULT 'midtrans',
  external_order_id TEXT UNIQUE,
  status TEXT NOT NULL CHECK (
    status IN ('pending', 'active', 'expired', 'cancelled')
  ),
  started_at TIMESTAMPTZ,
  expires_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- INDEXES
-- ----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_products_category_price
  ON public.products (category, price)
  WHERE is_active = TRUE;

CREATE INDEX IF NOT EXISTS idx_shades_product_id
  ON public.shades (product_id, sort_order);

CREATE INDEX IF NOT EXISTS idx_analysis_history_user_created
  ON public.analysis_history (user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_analysis_recs_history_rank
  ON public.analysis_recommendations (history_id, ranking ASC);

CREATE INDEX IF NOT EXISTS idx_premium_subs_user_status
  ON public.premium_subscriptions (user_id, status);

-- ----------------------------------------------------------------------------
-- FUNCTIONS & TRIGGERS
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_profiles_updated_at ON public.profiles;
CREATE TRIGGER trg_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_products_updated_at ON public.products;
CREATE TRIGGER trg_products_updated_at
  BEFORE UPDATE ON public.products
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

DROP TRIGGER IF EXISTS trg_premium_subs_updated_at ON public.premium_subscriptions;
CREATE TRIGGER trg_premium_subs_updated_at
  BEFORE UPDATE ON public.premium_subscriptions
  FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- Auto-create profile row when a new Supabase Auth user signs up.
-- Always enforces role = 'user' and is_premium = FALSE (never trusts client metadata).
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, full_name, email, role, is_premium)
  VALUES (
    NEW.id,
    COALESCE(
      NULLIF(trim(NEW.raw_user_meta_data->>'full_name'), ''),
      split_part(NEW.email, '@', 1)
    ),
    LOWER(NEW.email),
    'user',
    FALSE
  )
  ON CONFLICT (id) DO NOTHING;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Server-side admin check helper for RLS (cannot be spoofed from client).
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE id = auth.uid()
      AND role = 'admin'
  );
$$;

-- Prevent authenticated/anon clients from altering role or is_premium.
-- Allows service_role (Edge Functions) and direct SQL Editor (postgres owner).
CREATE OR REPLACE FUNCTION public.protect_profile_privileged_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  jwt_role TEXT := COALESCE(
    NULLIF(auth.role(), ''),
    NULLIF(current_setting('request.jwt.claim.role', true), '')
  );
BEGIN
  IF jwt_role IN ('authenticated', 'anon') THEN
    IF NEW.role IS DISTINCT FROM OLD.role
       OR NEW.is_premium IS DISTINCT FROM OLD.is_premium THEN
      RAISE EXCEPTION 'Forbidden: role and is_premium cannot be modified by client';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_profile_privileged_fields ON public.profiles;
CREATE TRIGGER trg_protect_profile_privileged_fields
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.protect_profile_privileged_fields();
