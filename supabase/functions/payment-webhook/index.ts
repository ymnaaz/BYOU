// Supabase Edge Function: payment-webhook
// Endpoint webhook pembayaran server-to-server Midtrans (Sandbox & Production).
// Memverifikasi SHA-512 signature + menanyakan ulang ke Midtrans Core API sebelum
// memperbarui `public.premium_subscriptions` & `public.profiles.is_premium`.
//
// Deploy: supabase functions deploy payment-webhook --no-verify-jwt
// Secret wajib: supabase secrets set MIDTRANS_SERVER_KEY=<midtrans-server-key>

import {
  applyMidtransStatus,
  fetchMidtransStatus,
  getMidtransEnv,
  getSupabaseClients,
  jsonResponse,
  MidtransNotificationData,
  verifyMidtransSignature,
} from '../_shared/midtrans.ts';

Deno.serve(async (req: Request) => {
  if (req.method !== 'POST') {
    return jsonResponse({ success: false, message: 'Method not allowed' }, 405);
  }

  const midtrans = getMidtransEnv();
  const clients = getSupabaseClients();
  if (!midtrans.serverKey || !clients) {
    return jsonResponse(
      { success: false, message: 'Webhook secrets not configured' },
      500,
    );
  }

  let notif: MidtransNotificationData;
  try {
    notif = (await req.json()) as MidtransNotificationData;
  } catch {
    return jsonResponse({ success: false, message: 'Invalid JSON body' }, 400);
  }

  // 1. Verifikasi SHA-512 signature Midtrans
  const valid = await verifyMidtransSignature(notif, midtrans.serverKey);
  if (!valid || !notif.order_id) {
    console.warn('[payment-webhook] Signature tidak valid:', notif.order_id);
    return jsonResponse({ success: false, message: 'Invalid signature' }, 403);
  }

  // 2. Sumber kebenaran: tanya ulang status langsung ke Midtrans Core API
  const verifiedData = (await fetchMidtransStatus(notif.order_id)) ?? notif;
  const result = await applyMidtransStatus(
    clients.adminClient,
    notif.order_id,
    verifiedData,
  );

  if (!result.found) {
    // Balas 200 untuk "Test notification" dari dashboard Midtrans agar tidak retry terus-menerus
    return jsonResponse(
      { success: true, message: 'Order tidak dikenal, diabaikan.' },
      200,
    );
  }

  return jsonResponse(
    {
      success: true,
      order_id: notif.order_id,
      status: result.status,
      is_premium: result.isPremium,
    },
    200,
  );
});
