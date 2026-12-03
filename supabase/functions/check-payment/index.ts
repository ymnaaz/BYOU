// Supabase Edge Function: check-payment
// Mengecek status pembayaran Midtrans Sandbox langsung ke Midtrans Core API
// untuk order milik pengguna yang sedang login (anti-IDOR via JWT).
//
// Deploy: supabase functions deploy check-payment

import {
  applyMidtransStatus,
  corsHeaders,
  fetchMidtransStatus,
  getMidtransEnv,
  getSupabaseClients,
  jsonResponse,
} from '../_shared/midtrans.ts';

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

  const midtrans = getMidtransEnv();
  if (!midtrans.serverKey) {
    return jsonResponse(
      { success: false, message: 'MIDTRANS_SERVER_KEY belum dikonfigurasi.' },
      500,
    );
  }

  const clients = getSupabaseClients(authHeader);
  if (!clients || !clients.userClient) {
    return jsonResponse(
      { success: false, message: 'Konfigurasi server Supabase belum lengkap.' },
      500,
    );
  }

  // 1. Verifikasi JWT pengguna aktif
  const {
    data: { user },
    error: userErr,
  } = await clients.userClient.auth.getUser();

  if (userErr || !user) {
    return jsonResponse(
      { success: false, message: 'Sesi pengguna tidak valid atau kedaluwarsa.' },
      401,
    );
  }

  const body = (await req.json().catch(() => ({}))) as Record<string, unknown>;
  const orderId = typeof body.order_id === 'string' ? body.order_id.trim() : '';
  if (!orderId) {
    return jsonResponse(
      { success: false, message: 'order_id wajib diisi.' },
      400,
    );
  }

  // 2. Pastikan order tersebut benar-benar milik pengguna yang sedang login (anti-IDOR)
  const { data: ownedOrder } = await clients.adminClient
    .from('premium_subscriptions')
    .select('id')
    .eq('external_order_id', orderId)
    .eq('user_id', user.id)
    .maybeSingle();

  if (!ownedOrder) {
    return jsonResponse(
      { success: false, message: 'Tagihan tidak ditemukan untuk akun ini.' },
      404,
    );
  }

  // 3. Tanya langsung ke Midtrans Core API sebagai sumber kebenaran
  const midtransData = await fetchMidtransStatus(orderId);
  const result = await applyMidtransStatus(
    clients.adminClient,
    orderId,
    midtransData,
  );

  return jsonResponse(
    {
      success: true,
      order_id: orderId,
      status: result.status,
      is_premium: result.isPremium,
      premium_expires_at: result.premiumExpiresAt,
      payment_method: result.paymentMethod,
    },
    200,
  );
});
