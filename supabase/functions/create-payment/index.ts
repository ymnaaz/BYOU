// Supabase Edge Function: create-payment
// Membuat transaksi Midtrans Snap Sandbox untuk paket BYOU Premium dengan 6 pilihan metode pembayaran:
//   other_qris (QRIS), gopay (GoPay), shopeepay (ShopeePay),
//   bca_va (BCA VA), bni_va (BNI VA), bri_va (BRI VA).
//
// Keamanan:
// - Wajib JWT valid (auth.getUser()); user_id & email diambil dari server, bukan dari input client.
// - Harga/nominal paket ditentukan 100% di server.
//
// Deploy: supabase functions deploy create-payment
// Secret wajib: supabase secrets set MIDTRANS_SERVER_KEY=<sandbox-server-key>

import {
  corsHeaders,
  getMidtransEnv,
  getSupabaseClients,
  isValidPaymentMethod,
  isValidPlanCode,
  jsonResponse,
  PREMIUM_PLANS,
  SUPPORTED_PAYMENT_METHODS,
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
      {
        success: false,
        message:
          'MIDTRANS_SERVER_KEY belum dikonfigurasi di Supabase Edge Function Secrets.',
      },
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
  const planCode = body.plan_code ?? 'bulanan';
  const paymentMethod = body.payment_method ?? 'other_qris';

  if (!isValidPlanCode(planCode)) {
    return jsonResponse(
      {
        success: false,
        message: 'Paket tidak valid. Pilih bulanan atau lifetime.',
      },
      400,
    );
  }

  if (!isValidPaymentMethod(paymentMethod)) {
    return jsonResponse(
      {
        success: false,
        message:
          'Metode pembayaran tidak valid. Pilih salah satu dari 6 metode yang tersedia.',
      },
      400,
    );
  }

  // 2. Ambil profil pengguna dari public.profiles
  const { data: profile } = await clients.adminClient
    .from('profiles')
    .select('id, full_name, email, is_premium, premium_expires_at')
    .eq('id', user.id)
    .maybeSingle();

  if (profile?.is_premium === true && profile?.premium_expires_at === null) {
    return jsonResponse(
      { success: false, message: 'Akun kamu sudah berstatus Premium Lifetime.' },
      409,
    );
  }

  const plan = PREMIUM_PLANS[planCode];
  const methodInfo = SUPPORTED_PAYMENT_METHODS[paymentMethod];
  const orderId = `BYOU-${user.id.slice(0, 8)}-${Date.now()}`;

  // 3. Catat order pending ke public.premium_subscriptions
  const { error: insertErr } = await clients.adminClient
    .from('premium_subscriptions')
    .insert({
      user_id: user.id,
      plan_name: plan.name,
      plan_code: plan.code,
      provider: 'midtrans',
      payment_method: methodInfo.code,
      amount: plan.amount,
      external_order_id: orderId,
      status: 'pending',
    });

  if (insertErr) {
    console.error('[create-payment] Gagal insert subscription:', insertErr);
    return jsonResponse(
      { success: false, message: 'Gagal mencatat tagihan pembayaran.' },
      500,
    );
  }

  // 4. Panggil Midtrans Snap Sandbox API dengan `enabled_payments` sesuai pilihan user
  const customerName =
    (profile?.full_name as string | undefined)?.trim() ||
    (user.email?.split('@')[0] ?? 'Pengguna BYOU');
  const customerEmail =
    (profile?.email as string | undefined)?.trim() || user.email || '';

  const snapRes = await fetch(midtrans.snapUrl, {
    method: 'POST',
    headers: {
      Accept: 'application/json',
      'Content-Type': 'application/json',
      Authorization: midtrans.authHeader,
    },
    body: JSON.stringify({
      transaction_details: {
        order_id: orderId,
        gross_amount: plan.amount,
      },
      enabled_payments: [methodInfo.code],
      item_details: [
        {
          id: plan.code,
          price: plan.amount,
          quantity: 1,
          name: plan.name,
        },
      ],
      customer_details: {
        first_name: customerName,
        email: customerEmail,
      },
      expiry: {
        unit: 'minutes',
        duration: 60,
      },
    }),
  });

  const snapJson = (await snapRes.json().catch(() => ({}))) as Record<
    string,
    unknown
  >;

  if (!snapRes.ok || !snapJson.redirect_url) {
    console.error(
      '[create-payment] Midtrans Snap menolak transaksi:',
      snapRes.status,
      snapJson,
    );
    await clients.adminClient
      .from('premium_subscriptions')
      .update({ status: 'failed' })
      .eq('external_order_id', orderId);

    return jsonResponse(
      {
        success: false,
        message:
          'Midtrans Sandbox menolak pembuatan transaksi. Periksa MIDTRANS_SERVER_KEY dan coba lagi.',
      },
      502,
    );
  }

  const snapToken = String(snapJson.token ?? '');
  const redirectUrl = String(snapJson.redirect_url ?? '');

  await clients.adminClient
    .from('premium_subscriptions')
    .update({
      snap_token: snapToken,
      redirect_url: redirectUrl,
    })
    .eq('external_order_id', orderId);

  return jsonResponse(
    {
      success: true,
      mode: midtrans.mode,
      order_id: orderId,
      plan_code: plan.code,
      plan_name: plan.name,
      payment_method: methodInfo.code,
      payment_method_label: methodInfo.label,
      amount: plan.amount,
      snap_token: snapToken,
      redirect_url: redirectUrl,
    },
    200,
  );
});
