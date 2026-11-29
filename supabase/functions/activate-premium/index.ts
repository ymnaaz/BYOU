// Supabase Edge Function: activate-premium
// Mengaktifkan status Premium pengguna secara tervalidasi di sisi server.
// Client TIDAK BOLEH memperbarui `profiles.is_premium` secara langsung (diblokir oleh trigger DB).
//
// Deploy: supabase functions deploy activate-premium
// Env production: supabase secrets set ALLOW_DEV_PREMIUM_SIMULATION=false
// Env dev/simulasi IPPL: ALLOW_DEV_PREMIUM_SIMULATION=true (default bila belum diset)

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders: Record<string, string> = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function jsonResponse(body: Record<string, unknown>, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...corsHeaders,
      'Content-Type': 'application/json',
    },
  });
}

Deno.serve(async (req: Request) => {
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
  const allowDevSimulation =
    (Deno.env.get('ALLOW_DEV_PREMIUM_SIMULATION') ?? 'true').toLowerCase() ===
    'true';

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

  // 2. Cek apakah pengguna sudah memiliki langganan aktif terverifikasi (misal dari webhook pembayaran)
  const { data: activeSub } = await adminClient
    .from('premium_subscriptions')
    .select('id, status, expires_at')
    .eq('user_id', user.id)
    .eq('status', 'active')
    .limit(1)
    .maybeSingle();

  const hasVerifiedActiveSub =
    activeSub !== null &&
    (activeSub.expires_at === null ||
      new Date(activeSub.expires_at).getTime() > Date.now());

  if (!hasVerifiedActiveSub && !allowDevSimulation) {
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

  // 3. Jika dalam mode simulasi dev & belum ada subscription aktif, catat audit trail di premium_subscriptions
  if (!hasVerifiedActiveSub && allowDevSimulation) {
    const simOrderId = `dev_sim_${user.id.slice(0, 8)}_${Date.now()}`;
    const { error: subErr } = await adminClient
      .from('premium_subscriptions')
      .insert({
        user_id: user.id,
        plan_name: 'Cocokin Premium (Simulasi)',
        provider: 'dev_simulation',
        external_order_id: simOrderId,
        status: 'active',
        started_at: new Date().toISOString(),
      });

    if (subErr) {
      return jsonResponse(
        { success: false, message: 'Gagal mencatat transaksi langganan.' },
        500,
      );
    }
  }

  // 4. Perbarui flag is_premium di public.profiles menggunakan service_role (diizinkan oleh trigger DB)
  const { error: profileErr } = await adminClient
    .from('profiles')
    .update({ is_premium: true })
    .eq('id', user.id);

  if (profileErr) {
    return jsonResponse(
      { success: false, message: 'Gagal mengaktifkan status Premium.' },
      500,
    );
  }

  return jsonResponse(
    {
      success: true,
      isPremium: true,
      message:
        'Upgrade berhasil! Personal Color dan semua rekomendasi produk kini terbuka.',
    },
    200,
  );
});
