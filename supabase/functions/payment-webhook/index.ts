// Supabase Edge Function: payment-webhook
// Endpoint webhook pembayaran server-to-server (Midtrans) untuk aktivasi Premium produksi.
// Memverifikasi signature SHA-512 Midtrans sebelum mengubah `premium_subscriptions` & `profiles.is_premium`.
//
// Deploy: supabase functions deploy payment-webhook --no-verify-jwt
// Secret wajib: supabase secrets set MIDTRANS_SERVER_KEY=<midtrans-server-key>

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

function jsonResponse(body: Record<string, unknown>, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  });
}

async function sha512Hex(input: string): Promise<string> {
  const bytes = new TextEncoder().encode(input);
  const digest = await crypto.subtle.digest('SHA-512', bytes);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

Deno.serve(async (req: Request) => {
  if (req.method !== 'POST') {
    return jsonResponse({ success: false, message: 'Method not allowed' }, 405);
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
  const supabaseServiceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
  const midtransServerKey = Deno.env.get('MIDTRANS_SERVER_KEY') ?? '';

  if (!supabaseUrl || !supabaseServiceRoleKey || !midtransServerKey) {
    return jsonResponse(
      { success: false, message: 'Webhook secrets not configured' },
      500,
    );
  }

  let payload: Record<string, unknown>;
  try {
    payload = (await req.json()) as Record<string, unknown>;
  } catch {
    return jsonResponse({ success: false, message: 'Invalid JSON body' }, 400);
  }

  const orderId = String(payload.order_id ?? '');
  const statusCode = String(payload.status_code ?? '');
  const grossAmount = String(payload.gross_amount ?? '');
  const signatureKey = String(payload.signature_key ?? '');
  const transactionStatus = String(payload.transaction_status ?? '');
  const fraudStatus = String(payload.fraud_status ?? '');

  if (!orderId || !statusCode || !grossAmount || !signatureKey) {
    return jsonResponse({ success: false, message: 'Missing required fields' }, 400);
  }

  // 1. Verifikasi SHA-512 signature Midtrans: sha512(order_id + status_code + gross_amount + server_key)
  const expectedSignature = await sha512Hex(
    `${orderId}${statusCode}${grossAmount}${midtransServerKey}`,
  );
  if (signatureKey.toLowerCase() !== expectedSignature.toLowerCase()) {
    return jsonResponse({ success: false, message: 'Invalid signature' }, 403);
  }

  const adminClient = createClient(supabaseUrl, supabaseServiceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  // 2. Cari pesanan di tabel premium_subscriptions berdasarkan external_order_id
  const { data: subRow, error: lookupError } = await adminClient
    .from('premium_subscriptions')
    .select('id, user_id')
    .eq('external_order_id', orderId)
    .maybeSingle();

  if (lookupError || !subRow) {
    return jsonResponse({ success: false, message: 'Order not found' }, 404);
  }

  // 3. Tentukan status langganan berdasarkan notifikasi terverifikasi
  let nextStatus: 'pending' | 'active' | 'expired' | 'cancelled' = 'pending';
  if (
    transactionStatus === 'settlement' ||
    (transactionStatus === 'capture' && fraudStatus === 'accept')
  ) {
    nextStatus = 'active';
  } else if (transactionStatus === 'expire') {
    nextStatus = 'expired';
  } else if (transactionStatus === 'cancel' || transactionStatus === 'deny') {
    nextStatus = 'cancelled';
  }

  const updateFields: Record<string, unknown> = { status: nextStatus };
  if (nextStatus === 'active') {
    updateFields.started_at = new Date().toISOString();
  }

  await adminClient
    .from('premium_subscriptions')
    .update(updateFields)
    .eq('id', subRow.id);

  if (nextStatus === 'active') {
    await adminClient
      .from('profiles')
      .update({ is_premium: true })
      .eq('id', subRow.user_id);
  }

  return jsonResponse({ success: true, status: nextStatus }, 200);
});
