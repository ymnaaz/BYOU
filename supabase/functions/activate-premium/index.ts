// Supabase Edge Function: activate-premium
// Menyinkronkan status Premium pengguna secara tervalidasi di sisi server berdasarkan
// transaksi Midtrans yang sah. Client TIDAK BOLEH memperbarui `profiles.is_premium`
// maupun `profiles.premium_expires_at` secara langsung (diblokir oleh trigger DB).
//
// Keamanan (PAY-01):
// - Fail-closed: dev simulation HANYA aktif jika ketiganya eksplisit:
//   APP_ENV=development && MIDTRANS_IS_PRODUCTION=false && ALLOW_DEV_PREMIUM_SIMULATION=true
// - Otoritas aktivasi pembayaran tetap pada payment-webhook & check-payment.
// - Hanya baris `premium_subscriptions` dengan provider='midtrans', status='active',
//   midtrans_status IN ('settlement','capture'), paid_at & external_order_id terisi,
//   serta nominal dan expires_at cocok dengan PREMIUM_PLANS resmi yang diterima.
// - Anti-downgrade & idempoten: tidak pernah menambah hari dan tidak menurunkan Lifetime.

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import {
  corsHeaders,
  isValidPlanCode,
  jsonResponse,
  PREMIUM_PLANS,
} from '../_shared/midtrans.ts';

export interface SubscriptionAuditRow {
  id: string;
  user_id: string;
  provider: string | null;
  plan_code: string | null;
  amount: number | null;
  status: string | null;
  midtrans_status: string | null;
  external_order_id: string | null;
  paid_at: string | null;
  expires_at: string | null;
}

export interface ProfileExpiryState {
  is_premium?: boolean | null;
  premium_expires_at?: string | null;
}

export interface EntitlementResolution {
  valid: boolean;
  expiresAt: string | null;
}

export function evaluateDevSimulationAllowed(
  getEnv: (key: string) => string | undefined = (key) => Deno.env.get(key),
): boolean {
  const appEnv = (getEnv('APP_ENV') ?? '').trim().toLowerCase();

  const isMidtransProduction =
    (getEnv('MIDTRANS_IS_PRODUCTION') ?? 'true')
      .trim()
      .toLowerCase() !== 'false';

  return (
    appEnv === 'development' &&
    !isMidtransProduction &&
    (getEnv('ALLOW_DEV_PREMIUM_SIMULATION') ?? 'false')
      .trim()
      .toLowerCase() === 'true'
  );
}

export function isVerifiedMidtransSubscription(
  row: SubscriptionAuditRow,
  userId: string,
  nowMs: number = Date.now(),
): boolean {
  if (!row || row.user_id !== userId) return false;
  if ((row.provider ?? '').trim().toLowerCase() !== 'midtrans') return false;
  if ((row.status ?? '').trim().toLowerCase() !== 'active') return false;

  const midtransStatus = (row.midtrans_status ?? '').trim().toLowerCase();
  if (midtransStatus !== 'settlement' && midtransStatus !== 'capture') {
    return false;
  }

  const paidAt = (row.paid_at ?? '').trim();
  if (!paidAt || Number.isNaN(Date.parse(paidAt))) return false;

  const orderId = (row.external_order_id ?? '').trim();
  if (!orderId) return false;

  if (!isValidPlanCode(row.plan_code)) return false;

  const officialPlan = PREMIUM_PLANS[row.plan_code];
  if (typeof row.amount !== 'number' || row.amount !== officialPlan.amount) {
    return false;
  }

  if (row.plan_code === 'lifetime') {
    return row.expires_at === null;
  }

  // Paket bulanan wajib memiliki expires_at yang valid dan masih aktif (> now)
  const rawExpiry = typeof row.expires_at === 'string' ? row.expires_at.trim() : '';
  if (!rawExpiry) return false;
  const expiryMs = Date.parse(rawExpiry);
  if (Number.isNaN(expiryMs) || expiryMs <= nowMs) return false;

  return true;
}

export function resolveVerifiedPremiumEntitlement(
  rows: SubscriptionAuditRow[],
  currentProfile: ProfileExpiryState | null,
  userId: string,
  nowMs: number = Date.now(),
): EntitlementResolution {
  const validRows = rows.filter((r) =>
    isVerifiedMidtransSubscription(r, userId, nowMs),
  );

  if (validRows.length === 0) {
    return { valid: false, expiresAt: null };
  }

  const profileAlreadyLifetime =
    currentProfile?.is_premium === true &&
    (currentProfile.premium_expires_at === null ||
      currentProfile.premium_expires_at === undefined);

  const hasValidLifetime = validRows.some((r) => r.plan_code === 'lifetime');
  if (hasValidLifetime || profileAlreadyLifetime) {
    return { valid: true, expiresAt: null };
  }

  // Pilih expires_at paling akhir dari seluruh paket bulanan sah (tanpa menambah hari)
  let maxExpiryMs = 0;
  let maxExpiryIso: string | null = null;
  for (const row of validRows) {
    if (row.expires_at) {
      const ms = Date.parse(row.expires_at);
      if (!Number.isNaN(ms) && ms > maxExpiryMs) {
        maxExpiryMs = ms;
        maxExpiryIso = new Date(ms).toISOString();
      }
    }
  }

  // Jangan memperpendek masa berlaku profil yang sudah lebih panjang
  if (
    currentProfile?.is_premium === true &&
    typeof currentProfile.premium_expires_at === 'string' &&
    currentProfile.premium_expires_at.trim().length > 0
  ) {
    const existingMs = Date.parse(currentProfile.premium_expires_at);
    if (!Number.isNaN(existingMs) && existingMs > maxExpiryMs) {
      maxExpiryIso = new Date(existingMs).toISOString();
    }
  }

  return { valid: true, expiresAt: maxExpiryIso };
}

export async function handleActivatePremiumRequest(req: Request): Promise<Response> {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  if (req.method !== 'POST') {
    return jsonResponse(
      { success: false, message: 'Method tidak didukung.' },
      405,
    );
  }

  const authHeader = req.headers.get('Authorization');
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return jsonResponse(
      { success: false, message: 'Token autentikasi tidak ditemukan.' },
      401,
    );
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
  const supabaseAnonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? '';
  const supabaseServiceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
  const allowDevSimulation = evaluateDevSimulationAllowed();

  if (!supabaseUrl || !supabaseAnonKey || !supabaseServiceRoleKey) {
    return jsonResponse(
      { success: false, message: 'Konfigurasi server Supabase belum lengkap.' },
      500,
    );
  }

  // 1. Verifikasi JWT pengguna pemanggil
  const userClient = createClient(supabaseUrl, supabaseAnonKey, {
    global: { headers: { Authorization: authHeader } },
    auth: { autoRefreshToken: false, persistSession: false },
  });

  const {
    data: { user },
    error: userError,
  } = await userClient.auth.getUser();

  if (userError || !user) {
    return jsonResponse(
      { success: false, message: 'Sesi pengguna tidak valid atau kedaluwarsa.' },
      401,
    );
  }

  const adminClient = createClient(supabaseUrl, supabaseServiceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  // 2. Ambil seluruh langganan Midtrans aktif milik user & profil saat ini (tanpa .limit(1))
  const [
    { data: activeSubs, error: subsErr },
    { data: currentProfile, error: profileReadErr },
  ] = await Promise.all([
      adminClient
        .from('premium_subscriptions')
        .select(
          'id, user_id, provider, plan_code, amount, status, midtrans_status, external_order_id, paid_at, expires_at',
        )
        .eq('user_id', user.id)
        .eq('provider', 'midtrans')
        .eq('status', 'active'),
      adminClient
        .from('profiles')
        .select('is_premium, premium_expires_at')
        .eq('id', user.id)
        .maybeSingle(),
    ]);

  if (subsErr || profileReadErr) {
    return jsonResponse(
      { success: false, message: 'Gagal memeriksa status langganan atau profil.' },
      500,
    );
  }

  const entitlement = resolveVerifiedPremiumEntitlement(
    (activeSubs as SubscriptionAuditRow[] | null) ?? [],
    (currentProfile as ProfileExpiryState | null) ?? null,
    user.id,
  );

  if (!entitlement.valid && !allowDevSimulation) {
    return jsonResponse(
      {
        success: false,
        isPremium: false,
        message:
          'Pembayaran Premium terverifikasi belum ditemukan. Silakan selesaikan pembayaran terlebih dahulu.',
      },
      403,
    );
  }

  // 3. Jalur simulasi hanya untuk environment development eksplisit
  let nextExpiresAt: string | null = entitlement.expiresAt;
  if (!entitlement.valid && allowDevSimulation) {
    const simOrderId = `dev_sim_${user.id.slice(0, 8)}_${Date.now()}`;
    const { error: subErr } = await adminClient
      .from('premium_subscriptions')
      .insert({
        user_id: user.id,
        plan_name: 'BYOU Premium (Dev Simulation)',
        provider: 'dev_simulation',
        external_order_id: simOrderId,
        status: 'active',
        started_at: new Date().toISOString(),
      });

    if (subErr) {
      return jsonResponse(
        { success: false, message: 'Gagal mencatat transaksi simulasi.' },
        500,
      );
    }
    nextExpiresAt = null;
  }

  // 4. Sinkronisasi idempoten ke public.profiles (service_role)
  // Guard kondisional: bila menyinkronkan tanggal Bulanan (nextExpiresAt !== null),
  // cegah penimpaan baris yang sudah Lifetime (is_premium = true AND premium_expires_at IS NULL).
  let updateQuery = adminClient
    .from('profiles')
    .update({
      is_premium: true,
      premium_expires_at: nextExpiresAt,
    })
    .eq('id', user.id);

  if (nextExpiresAt !== null) {
    updateQuery = updateQuery.or(
      'is_premium.is.false,premium_expires_at.not.is.null',
    );
  }

  const { error: profileErr } = await updateQuery;

  if (profileErr) {
    return jsonResponse(
      { success: false, message: 'Gagal menyinkronkan status Premium.' },
      500,
    );
  }

  return jsonResponse(
    {
      success: true,
      isPremium: true,
      premiumExpiresAt: nextExpiresAt,
      message:
        'Upgrade berhasil! Personal Color dan semua rekomendasi produk kini terbuka.',
    },
    200,
  );
}

if (import.meta.main) {
  Deno.serve(handleActivatePremiumRequest);
}
