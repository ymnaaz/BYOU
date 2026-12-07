// Shared Midtrans Sandbox / Production helper untuk Edge Functions BYOU Premium.
// Semua secret (MIDTRANS_SERVER_KEY, SUPABASE_SERVICE_ROLE_KEY) dibaca dari Deno.env
// dan TIDAK PERNAH dikirim ke aplikasi Flutter.

import {
  createClient,
  type SupabaseClient,
} from 'https://esm.sh/@supabase/supabase-js@2';

type ProfileRow = {
  id: string;
  full_name: string;
  email: string;
  avatar_path: string | null;
  role: string;
  is_premium: boolean;
  premium_expires_at: string | null;
  created_at: string;
  updated_at: string;
};

type PremiumSubscriptionRow = {
  id: string;
  user_id: string;
  plan_name: string;
  plan_code: string | null;
  provider: string;
  payment_method: string | null;
  amount: number;
  external_order_id: string | null;
  status: string;
  midtrans_status: string | null;
  snap_token: string | null;
  redirect_url: string | null;
  started_at: string | null;
  expires_at: string | null;
  paid_at: string | null;
  created_at: string;
  updated_at: string;
};

export type MidtransDatabase = {
  public: {
    Tables: {
      profiles: {
        Row: ProfileRow;
        Insert: Partial<ProfileRow> & Pick<ProfileRow, 'id' | 'full_name' | 'email'>;
        Update: Partial<ProfileRow>;
        Relationships: [];
      };
      premium_subscriptions: {
        Row: PremiumSubscriptionRow;
        Insert: Partial<PremiumSubscriptionRow> &
          Pick<PremiumSubscriptionRow, 'user_id' | 'status'>;
        Update: Partial<PremiumSubscriptionRow>;
        Relationships: [];
      };
    };
    Views: Record<string, never>;
    Functions: Record<string, never>;
    Enums: Record<string, never>;
    CompositeTypes: Record<string, never>;
  };
};

export type MidtransAdminClient = SupabaseClient<MidtransDatabase>;

export const PREMIUM_PLANS = {
  bulanan: {
    code: 'bulanan',
    name: 'BYOU Premium Bulanan',
    amount: 19000,
    durationDays: 30,
  },
  lifetime: {
    code: 'lifetime',
    name: 'BYOU Premium Lifetime',
    amount: 49000,
    durationDays: null,
  },
} as const;

export type PlanCode = keyof typeof PREMIUM_PLANS;

export function isValidPlanCode(v: unknown): v is PlanCode {
  return typeof v === 'string' && v in PREMIUM_PLANS;
}

// 6 metode pembayaran resmi Midtrans Snap Sandbox
export const SUPPORTED_PAYMENT_METHODS = {
  other_qris: { code: 'other_qris', label: 'QRIS' },
  gopay: { code: 'gopay', label: 'GoPay' },
  shopeepay: { code: 'shopeepay', label: 'ShopeePay' },
  bca_va: { code: 'bca_va', label: 'BCA Virtual Account' },
  bni_va: { code: 'bni_va', label: 'BNI Virtual Account' },
  bri_va: { code: 'bri_va', label: 'BRI Virtual Account' },
} as const;

export type PaymentMethodCode = keyof typeof SUPPORTED_PAYMENT_METHODS;

export function isValidPaymentMethod(v: unknown): v is PaymentMethodCode {
  return typeof v === 'string' && v in SUPPORTED_PAYMENT_METHODS;
}

export const corsHeaders: Record<string, string> = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

export function jsonResponse(
  body: Record<string, unknown>,
  status = 200,
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...corsHeaders,
      'Content-Type': 'application/json',
    },
  });
}

export function getMidtransEnv() {
  const serverKey = (Deno.env.get('MIDTRANS_SERVER_KEY') ?? '').trim();
  const isProduction =
    (Deno.env.get('MIDTRANS_IS_PRODUCTION') ?? 'false').toLowerCase() === 'true';
  return {
    serverKey,
    isProduction,
    mode: isProduction ? 'production' : 'sandbox',
    snapUrl: isProduction
      ? 'https://app.midtrans.com/snap/v1/transactions'
      : 'https://app.sandbox.midtrans.com/snap/v1/transactions',
    coreApiUrl: isProduction
      ? 'https://api.midtrans.com'
      : 'https://api.sandbox.midtrans.com',
    authHeader: 'Basic ' + btoa(`${serverKey}:`),
  };
}

export function getSupabaseClients(authHeader?: string | null) {
  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
  const supabaseAnonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? '';
  const supabaseServiceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';

  if (!supabaseUrl || !supabaseAnonKey || !supabaseServiceRoleKey) {
    return null;
  }

  const adminClient = createClient<MidtransDatabase>(
    supabaseUrl,
    supabaseServiceRoleKey,
    {
      auth: { autoRefreshToken: false, persistSession: false },
    },
  );

  const userClient = authHeader
    ? createClient<MidtransDatabase>(supabaseUrl, supabaseAnonKey, {
        global: { headers: { Authorization: authHeader } },
        auth: { autoRefreshToken: false, persistSession: false },
      })
    : null;

  return { adminClient, userClient };
}

export interface MidtransNotificationData {
  order_id?: string;
  status_code?: string;
  gross_amount?: string;
  transaction_status?: string;
  fraud_status?: string;
  payment_type?: string;
  signature_key?: string;
}

export type SubscriptionStatus =
  | 'pending'
  | 'active'
  | 'expired'
  | 'cancelled'
  | 'failed'
  | 'refunded';

export function mapMidtransStatus(
  data: MidtransNotificationData,
): SubscriptionStatus {
  switch (data.transaction_status) {
    case 'settlement':
      return 'active';
    case 'capture':
      if (data.fraud_status === 'accept') return 'active';
      if (data.fraud_status === 'deny') return 'failed';
      return 'pending';
    case 'deny':
    case 'failure':
      return 'failed';
    case 'cancel':
      return 'cancelled';
    case 'expire':
      return 'expired';
    case 'refund':
    case 'partial_refund':
    case 'chargeback':
    case 'partial_chargeback':
      return 'refunded';
    default:
      return 'pending';
  }
}

export async function verifyMidtransSignature(
  data: MidtransNotificationData,
  serverKey: string,
): Promise<boolean> {
  if (
    !data.order_id ||
    !data.status_code ||
    !data.gross_amount ||
    !data.signature_key ||
    !serverKey
  ) {
    return false;
  }
  const raw = `${data.order_id}${data.status_code}${data.gross_amount}${serverKey}`;
  const bytes = new TextEncoder().encode(raw);
  const digest = await crypto.subtle.digest('SHA-512', bytes);
  const expected = Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
  return expected.toLowerCase() === data.signature_key.toLowerCase();
}

export async function fetchMidtransStatus(
  orderId: string,
): Promise<MidtransNotificationData | null> {
  const env = getMidtransEnv();
  if (!env.serverKey) return null;

  const res = await fetch(
    `${env.coreApiUrl}/v2/${encodeURIComponent(orderId)}/status`,
    {
      headers: {
        Accept: 'application/json',
        Authorization: env.authHeader,
      },
    },
  );
  const data = (await res.json().catch(() => null)) as
    | MidtransNotificationData
    | null;
  // status_code "404" = pengguna belum menyelesaikan pemilihan metode di halaman Snap
  if (!data || data.status_code === '404') return null;
  return data;
}

export interface ApplyStatusResult {
  found: boolean;
  status: SubscriptionStatus;
  isPremium: boolean;
  premiumExpiresAt: string | null;
  paymentMethod: string | null;
}

export async function applyMidtransStatus(
  adminClient: MidtransAdminClient,
  orderId: string,
  midtransData: MidtransNotificationData | null,
): Promise<ApplyStatusResult> {
  const { data: sub } = await adminClient
    .from('premium_subscriptions')
    .select('id, user_id, plan_code, payment_method, amount, status')
    .eq('external_order_id', orderId)
    .maybeSingle();

  if (!sub) {
    return {
      found: false,
      status: 'pending',
      isPremium: false,
      premiumExpiresAt: null,
      paymentMethod: null,
    };
  }

  let nextStatus: SubscriptionStatus = midtransData
    ? mapMidtransStatus(midtransData)
    : 'pending';

  // Validasi nominal pembayaran agar tidak dapat dimanipulasi
  if (
    nextStatus === 'active' &&
    midtransData?.gross_amount !== undefined &&
    sub.amount > 0 &&
    Math.round(Number(midtransData.gross_amount)) !== sub.amount
  ) {
    console.error(
      `[Midtrans] Nominal tidak cocok untuk ${orderId}: ${midtransData.gross_amount} vs ${sub.amount}`,
    );
    nextStatus = 'failed';
  }

  const nowIso = new Date().toISOString();

  if (nextStatus === 'active') {
    // Update bersyarat idempoten: hanya pemanggilan pertama yang mengaktifkan & memperpanjang masa aktif
    const { data: newlyActivated } = await adminClient
      .from('premium_subscriptions')
      .update({
        status: 'active',
        midtrans_status: midtransData?.transaction_status ?? 'settlement',
        payment_method: midtransData?.payment_type ?? sub.payment_method,
        started_at: nowIso,
        paid_at: nowIso,
      })
      .eq('id', sub.id)
      .neq('status', 'active')
      .select('id');

    if (newlyActivated && newlyActivated.length > 0) {
      await activateUserPremium(
        adminClient,
        sub.user_id,
        (sub.plan_code as PlanCode) ?? 'bulanan',
        sub.id,
      );
    }
  } else if (nextStatus === 'refunded') {
    await adminClient
      .from('premium_subscriptions')
      .update({
        status: 'refunded',
        midtrans_status: midtransData?.transaction_status ?? 'refund',
      })
      .eq('id', sub.id);

    // Cabut is_premium jika tidak ada langganan aktif lain milik user
    const { data: otherActive } = await adminClient
      .from('premium_subscriptions')
      .select('id')
      .eq('user_id', sub.user_id)
      .eq('status', 'active')
      .limit(1)
      .maybeSingle();

    if (!otherActive) {
      await adminClient
        .from('profiles')
        .update({ is_premium: false, premium_expires_at: null })
        .eq('id', sub.user_id);
    }
  } else if (sub.status !== 'active') {
    await adminClient
      .from('premium_subscriptions')
      .update({
        status: nextStatus,
        midtrans_status: midtransData?.transaction_status ?? null,
        payment_method: midtransData?.payment_type ?? sub.payment_method,
      })
      .eq('id', sub.id);
  }

  const { data: profile } = await adminClient
    .from('profiles')
    .select('is_premium, premium_expires_at')
    .eq('id', sub.user_id)
    .maybeSingle();

  const expiresAt = (profile?.premium_expires_at as string | null) ?? null;
  const isPremium =
    profile?.is_premium === true &&
    (expiresAt === null || new Date(expiresAt).getTime() > Date.now());

  return {
    found: true,
    status: sub.status === 'active' && nextStatus !== 'refunded'
      ? 'active'
      : nextStatus,
    isPremium,
    premiumExpiresAt: expiresAt,
    paymentMethod:
      (midtransData?.payment_type as string | undefined) ??
      (sub.payment_method as string | null),
  };
}

async function activateUserPremium(
  adminClient: MidtransAdminClient,
  userId: string,
  planCode: PlanCode,
  subscriptionId: string,
) {
  const { data: profile } = await adminClient
    .from('profiles')
    .select('is_premium, premium_expires_at')
    .eq('id', userId)
    .maybeSingle();

  const alreadyLifetime =
    profile?.is_premium === true && profile?.premium_expires_at === null;

  let nextExpiresAt: string | null = null;
  if (planCode === 'bulanan' && !alreadyLifetime) {
    const existingExpiry = profile?.premium_expires_at
      ? new Date(profile.premium_expires_at)
      : null;
    const baseDate =
      existingExpiry && existingExpiry.getTime() > Date.now()
        ? existingExpiry
        : new Date();
    baseDate.setDate(baseDate.getDate() + (PREMIUM_PLANS.bulanan.durationDays ?? 30));
    nextExpiresAt = baseDate.toISOString();
  }

  await adminClient
    .from('premium_subscriptions')
    .update({ expires_at: nextExpiresAt })
    .eq('id', subscriptionId);

  await adminClient
    .from('profiles')
    .update({
      is_premium: true,
      premium_expires_at: nextExpiresAt,
    })
    .eq('id', userId);
}
