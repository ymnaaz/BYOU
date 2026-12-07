// Deno unit test untuk PAY-01 (`supabase/functions/activate-premium/index.ts`)
// Jalankan dengan: deno test supabase/functions/activate-premium/index_test.ts

import { assertEquals } from 'https://deno.land/std@0.224.0/assert/mod.ts';
import {
  evaluateDevSimulationAllowed,
  isVerifiedMidtransSubscription,
  resolveVerifiedPremiumEntitlement,
  type ProfileExpiryState,
  type SubscriptionAuditRow,
} from './index.ts';

const USER_ID = 'user-1111-2222-3333-444444444444';
const NOW_MS = Date.parse('2026-12-06T12:00:00.000Z');
const FUTURE_10D = '2026-12-16T12:00:00.000Z';
const FUTURE_30D = '2027-01-05T12:00:00.000Z';
const FUTURE_45D = '2027-01-20T12:00:00.000Z';
const PAST_5D = '2026-12-01T12:00:00.000Z';

function makeEnv(values: Record<string, string | undefined>) {
  return (key: string) => values[key];
}

function makeSub(overrides: Partial<SubscriptionAuditRow> = {}): SubscriptionAuditRow {
  return {
    id: 'sub-1',
    user_id: USER_ID,
    provider: 'midtrans',
    plan_code: 'bulanan',
    amount: 19000,
    status: 'active',
    midtrans_status: 'settlement',
    external_order_id: 'BYOU-user1111-1700000000000',
    paid_at: '2026-12-06T10:00:00.000Z',
    expires_at: FUTURE_30D,
    ...overrides,
  };
}

// ---------------------------------------------------------------------------
// A. Fail-Closed Environment Tests (Skenario 1 - 7)
// ---------------------------------------------------------------------------

Deno.test('1. APP_ENV kosong -> simulasi ditolak', () => {
  assertEquals(
    evaluateDevSimulationAllowed(
      makeEnv({
        APP_ENV: '',
        MIDTRANS_IS_PRODUCTION: 'false',
        ALLOW_DEV_PREMIUM_SIMULATION: 'true',
      }),
    ),
    false,
  );
});

Deno.test('2. APP_ENV production -> simulasi ditolak', () => {
  assertEquals(
    evaluateDevSimulationAllowed(
      makeEnv({
        APP_ENV: 'production',
        MIDTRANS_IS_PRODUCTION: 'false',
        ALLOW_DEV_PREMIUM_SIMULATION: 'true',
      }),
    ),
    false,
  );
});

Deno.test('3. APP_ENV staging -> simulasi ditolak', () => {
  assertEquals(
    evaluateDevSimulationAllowed(
      makeEnv({
        APP_ENV: 'staging',
        MIDTRANS_IS_PRODUCTION: 'false',
        ALLOW_DEV_PREMIUM_SIMULATION: 'true',
      }),
    ),
    false,
  );
});

Deno.test('4. APP_ENV typo -> simulasi ditolak', () => {
  assertEquals(
    evaluateDevSimulationAllowed(
      makeEnv({
        APP_ENV: 'dev',
        MIDTRANS_IS_PRODUCTION: 'false',
        ALLOW_DEV_PREMIUM_SIMULATION: 'true',
      }),
    ),
    false,
  );
});

Deno.test('5. MIDTRANS_IS_PRODUCTION kosong (fail-closed) -> simulasi ditolak', () => {
  assertEquals(
    evaluateDevSimulationAllowed(
      makeEnv({
        APP_ENV: 'development',
        MIDTRANS_IS_PRODUCTION: undefined,
        ALLOW_DEV_PREMIUM_SIMULATION: 'true',
      }),
    ),
    false,
  );
});

Deno.test('6. Simulasi development tidak diizinkan (false/kosong) -> simulasi ditolak', () => {
  assertEquals(
    evaluateDevSimulationAllowed(
      makeEnv({
        APP_ENV: 'development',
        MIDTRANS_IS_PRODUCTION: 'false',
        ALLOW_DEV_PREMIUM_SIMULATION: 'false',
      }),
    ),
    false,
  );
  assertEquals(
    evaluateDevSimulationAllowed(
      makeEnv({
        APP_ENV: 'development',
        MIDTRANS_IS_PRODUCTION: 'false',
        ALLOW_DEV_PREMIUM_SIMULATION: undefined,
      }),
    ),
    false,
  );
});

Deno.test('7. Ketiga env development dinyatakan eksplisit -> simulasi diizinkan', () => {
  assertEquals(
    evaluateDevSimulationAllowed(
      makeEnv({
        APP_ENV: 'development',
        MIDTRANS_IS_PRODUCTION: 'false',
        ALLOW_DEV_PREMIUM_SIMULATION: 'true',
      }),
    ),
    true,
  );
});

// ---------------------------------------------------------------------------
// B. Validasi Sumber Langganan Midtrans (Skenario 8 - 14)
// ---------------------------------------------------------------------------

Deno.test('8. Provider dev_simulation ditolak sebagai bukti pembayaran sah', () => {
  const row = makeSub({ provider: 'dev_simulation' });
  assertEquals(isVerifiedMidtransSubscription(row, USER_ID, NOW_MS), false);
});

Deno.test('9. Status pembayaran selain settlement/capture ditolak', () => {
  assertEquals(
    isVerifiedMidtransSubscription(makeSub({ midtrans_status: 'pending' }), USER_ID, NOW_MS),
    false,
  );
  assertEquals(
    isVerifiedMidtransSubscription(makeSub({ midtrans_status: 'expire' }), USER_ID, NOW_MS),
    false,
  );
  assertEquals(
    isVerifiedMidtransSubscription(makeSub({ midtrans_status: 'capture' }), USER_ID, NOW_MS),
    true,
  );
});

Deno.test('10. paid_at kosong atau tidak valid ditolak', () => {
  assertEquals(
    isVerifiedMidtransSubscription(makeSub({ paid_at: null }), USER_ID, NOW_MS),
    false,
  );
  assertEquals(
    isVerifiedMidtransSubscription(makeSub({ paid_at: 'bukan-tanggal' }), USER_ID, NOW_MS),
    false,
  );
});

Deno.test('11. external_order_id kosong ditolak', () => {
  assertEquals(
    isVerifiedMidtransSubscription(makeSub({ external_order_id: '' }), USER_ID, NOW_MS),
    false,
  );
  assertEquals(
    isVerifiedMidtransSubscription(makeSub({ external_order_id: null }), USER_ID, NOW_MS),
    false,
  );
});

Deno.test('12. Amount tidak sesuai harga resmi ditolak', () => {
  assertEquals(
    isVerifiedMidtransSubscription(makeSub({ plan_code: 'bulanan', amount: 18000 }), USER_ID, NOW_MS),
    false,
  );
  assertEquals(
    isVerifiedMidtransSubscription(
      makeSub({ plan_code: 'lifetime', amount: 19000, expires_at: null }),
      USER_ID,
      NOW_MS,
    ),
    false,
  );
});

Deno.test('13. Bulanan dengan expires_at null atau expired ditolak', () => {
  assertEquals(
    isVerifiedMidtransSubscription(makeSub({ plan_code: 'bulanan', expires_at: null }), USER_ID, NOW_MS),
    false,
  );
  assertEquals(
    isVerifiedMidtransSubscription(makeSub({ plan_code: 'bulanan', expires_at: PAST_5D }), USER_ID, NOW_MS),
    false,
  );
});

Deno.test('14. Lifetime dengan expires_at tidak null ditolak; Lifetime sah diterima', () => {
  assertEquals(
    isVerifiedMidtransSubscription(
      makeSub({ plan_code: 'lifetime', amount: 49000, expires_at: FUTURE_30D }),
      USER_ID,
      NOW_MS,
    ),
    false,
  );
  assertEquals(
    isVerifiedMidtransSubscription(
      makeSub({ plan_code: 'lifetime', amount: 49000, expires_at: null }),
      USER_ID,
      NOW_MS,
    ),
    true,
  );
});

// ---------------------------------------------------------------------------
// C. Resolusi Masa Berlaku & Anti-Downgrade (Skenario 15 - 17+)
// ---------------------------------------------------------------------------

Deno.test('15. Lifetime menang atas Bulanan saat keduanya tersedia', () => {
  const rows: SubscriptionAuditRow[] = [
    makeSub({ id: 'sub-bulanan', plan_code: 'bulanan', amount: 19000, expires_at: FUTURE_30D }),
    makeSub({ id: 'sub-lifetime', plan_code: 'lifetime', amount: 49000, expires_at: null }),
  ];
  const res = resolveVerifiedPremiumEntitlement(rows, null, USER_ID, NOW_MS);
  assertEquals(res, { valid: true, expiresAt: null });
});

Deno.test('16. Bulanan memilih expiry paling panjang yang masih aktif & tidak memperpendek profil', () => {
  const rows: SubscriptionAuditRow[] = [
    makeSub({ id: 'sub-a', expires_at: FUTURE_10D }),
    makeSub({ id: 'sub-b', expires_at: FUTURE_30D }),
  ];
  const res1 = resolveVerifiedPremiumEntitlement(rows, null, USER_ID, NOW_MS);
  assertEquals(res1, { valid: true, expiresAt: FUTURE_30D });

  // Profil saat ini lebih panjang (45 hari) -> tidak diperpendek
  const longerProfile: ProfileExpiryState = {
    is_premium: true,
    premium_expires_at: FUTURE_45D,
  };
  const res2 = resolveVerifiedPremiumEntitlement(rows, longerProfile, USER_ID, NOW_MS);
  assertEquals(res2, { valid: true, expiresAt: FUTURE_45D });

  // Profil sudah Lifetime -> tidak diturunkan ke Bulanan
  const lifetimeProfile: ProfileExpiryState = {
    is_premium: true,
    premium_expires_at: null,
  };
  const res3 = resolveVerifiedPremiumEntitlement(rows, lifetimeProfile, USER_ID, NOW_MS);
  assertEquals(res3, { valid: true, expiresAt: null });
});

Deno.test('17. Pemanggilan berulang (3x) bersifat idempoten dan tidak menambah masa berlaku', () => {
  const rows: SubscriptionAuditRow[] = [makeSub({ expires_at: FUTURE_30D })];
  let profile: ProfileExpiryState = { is_premium: false, premium_expires_at: null };

  for (let i = 0; i < 3; i++) {
    const res = resolveVerifiedPremiumEntitlement(rows, profile, USER_ID, NOW_MS);
    assertEquals(res, { valid: true, expiresAt: FUTURE_30D });
    profile = { is_premium: true, premium_expires_at: res.expiresAt };
  }
  assertEquals(profile.premium_expires_at, FUTURE_30D);
});
