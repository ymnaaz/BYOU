-- ============================================================================
-- BYOU / COCOKIN Supabase Migration 005: Midtrans Sandbox Payment Gateway
-- Menambahkan kolom metode pembayaran, nominal, Snap token, & masa aktif
-- pada `public.premium_subscriptions` dan `public.profiles` secara idempoten.
-- ============================================================================

-- 1. Tambah kolom masa berlaku premium di public.profiles (NULL = lifetime)
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS premium_expires_at TIMESTAMPTZ;

-- 2. Tambah kolom detail transaksi Midtrans di public.premium_subscriptions
ALTER TABLE public.premium_subscriptions
  ADD COLUMN IF NOT EXISTS plan_code TEXT DEFAULT 'bulanan',
  ADD COLUMN IF NOT EXISTS payment_method TEXT,
  ADD COLUMN IF NOT EXISTS amount INTEGER DEFAULT 0 CHECK (amount >= 0),
  ADD COLUMN IF NOT EXISTS midtrans_status TEXT,
  ADD COLUMN IF NOT EXISTS snap_token TEXT,
  ADD COLUMN IF NOT EXISTS redirect_url TEXT,
  ADD COLUMN IF NOT EXISTS paid_at TIMESTAMPTZ;

-- 3. Perluas CHECK constraint status untuk mendukung 'failed' & 'refunded'
ALTER TABLE public.premium_subscriptions
  DROP CONSTRAINT IF EXISTS premium_subscriptions_status_check;

ALTER TABLE public.premium_subscriptions
  ADD CONSTRAINT premium_subscriptions_status_check
  CHECK (status IN ('pending', 'active', 'expired', 'cancelled', 'failed', 'refunded'));

-- 4. Perkuat trigger proteksi agar client tidak dapat mengubah `premium_expires_at`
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
       OR NEW.is_premium IS DISTINCT FROM OLD.is_premium
       OR NEW.premium_expires_at IS DISTINCT FROM OLD.premium_expires_at THEN
      RAISE EXCEPTION 'Forbidden: role, is_premium, and premium_expires_at cannot be modified by client';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

-- 5. Index bantu untuk pencarian order Midtrans & langganan aktif user
CREATE INDEX IF NOT EXISTS idx_premium_subs_external_order
  ON public.premium_subscriptions (external_order_id);
