import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cocokin/halaman/premium_page.dart';
import 'package:cocokin/halaman/profil_page.dart';
import 'package:cocokin/services/api_service.dart';
import 'package:cocokin/services/midtrans_payment_config.dart';
import 'package:cocokin/services/premium_access_helper.dart';

void main() {
  group('Midtrans Sandbox — Katalog 6 Metode Pembayaran & Validasi', () {
    test('Menyediakan tepat 6 metode pembayaran resmi Midtrans Sandbox & 2 paket', () {
      expect(MidtransPaymentCatalog.plans.length, 2);
      expect(MidtransPaymentCatalog.methods.length, 6);

      final codes = MidtransPaymentCatalog.methods.map((m) => m.code).toList();
      expect(codes, [
        'other_qris',
        'gopay',
        'shopeepay',
        'bca_va',
        'bni_va',
        'bri_va',
      ]);

      expect(MidtransPaymentCatalog.isSupportedPlanCode('bulanan'), isTrue);
      expect(MidtransPaymentCatalog.isSupportedPlanCode('lifetime'), isTrue);
      expect(MidtransPaymentCatalog.isSupportedPlanCode('gratis'), isFalse);

      expect(MidtransPaymentCatalog.isSupportedMethodCode('other_qris'), isTrue);
      expect(MidtransPaymentCatalog.isSupportedMethodCode('bca_va'), isTrue);
      expect(MidtransPaymentCatalog.isSupportedMethodCode('cod'), isFalse);
    });

    test('createMidtransSandboxPayment menolak paket/metode tidak valid & aman saat belum login Supabase', () async {
      final badPlan = await ApiService.createMidtransSandboxPayment(
        planCode: 'invalid',
        paymentMethod: 'other_qris',
      );
      expect(badPlan['success'], isFalse);

      final badMethod = await ApiService.createMidtransSandboxPayment(
        planCode: 'bulanan',
        paymentMethod: 'invalid_method',
      );
      expect(badMethod['success'], isFalse);

      final noSession = await ApiService.createMidtransSandboxPayment(
        planCode: 'bulanan',
        paymentMethod: 'gopay',
      );
      expect(noSession['success'], isFalse);

      final badCheck = await ApiService.checkMidtransPaymentStatus(orderId: '');
      expect(badCheck['success'], isFalse);
    });
  });

  group('Midtrans Sandbox — Widget UI Flow di PremiumPage', () {
    testWidgets('Menampilkan 6 metode pembayaran, membuat tagihan Midtrans Sandbox, dan mengaktifkan Premium setelah lunas', (tester) async {
      AccountType currentType = AccountType.free;
      String? capturedPlan;
      String? capturedMethod;
      int checkCallCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              return Scaffold(
                body: SingleChildScrollView(
                  child: PremiumPage(
                    accountType: currentType,
                    onUpgradePremium: () async {},
                    onPaymentVerified: () {
                      setState(() => currentType = AccountType.premium);
                    },
                    onBack: () {},
                    createPaymentOverride: ({
                      required String planCode,
                      required String paymentMethod,
                    }) async {
                      capturedPlan = planCode;
                      capturedMethod = paymentMethod;
                      return {
                        'success': true,
                        'orderId': 'BYOU-TEST-12345',
                        'planName': 'BYOU Premium Lifetime',
                        'paymentMethodLabel': 'BCA Virtual Account',
                        'amount': 49000,
                        'redirectUrl':
                            'https://app.sandbox.midtrans.com/snap/v4/redirection/test',
                      };
                    },
                    checkPaymentOverride: ({required String orderId}) async {
                      checkCallCount++;
                      if (checkCallCount == 1) {
                        return {
                          'success': true,
                          'orderId': orderId,
                          'status': 'pending',
                          'isPremium': false,
                        };
                      }
                      return {
                        'success': true,
                        'orderId': orderId,
                        'status': 'active',
                        'isPremium': true,
                      };
                    },
                  ),
                ),
              );
            },
          ),
        ),
      );

      // Langkah 1: Hanya pilihan paket yang tampil (6 metode belum muncul)
      expect(find.text('Langkah 1 dari 2 • Pilih Paket Premium'), findsOneWidget);
      expect(find.text('QRIS'), findsNothing);

      // Pilih paket Lifetime lalu lanjut ke Langkah 2
      await tester.tap(find.text('Rp49.000'));
      await tester.pump();
      await tester.ensureVisible(find.text('Upgrade Premium'));
      await tester.tap(find.text('Upgrade Premium'));
      await tester.pumpAndSettle();

      // Langkah 2: Seluruh 6 metode pembayaran Midtrans Sandbox tampil
      expect(find.text('Langkah 2 dari 2 • Pilih Metode Pembayaran'), findsOneWidget);
      expect(find.text('QRIS'), findsOneWidget);
      expect(find.text('GoPay'), findsOneWidget);
      expect(find.text('ShopeePay'), findsOneWidget);
      expect(find.text('BCA Virtual Account'), findsOneWidget);
      expect(find.text('BNI Virtual Account'), findsOneWidget);
      expect(find.text('BRI Virtual Account'), findsOneWidget);

      // Pilih BCA Virtual Account lalu buat tagihan Midtrans Sandbox
      await tester.ensureVisible(find.text('BCA Virtual Account'));
      await tester.tap(find.text('BCA Virtual Account'));
      await tester.pump();

      await tester.ensureVisible(find.text('Bayar Sekarang (Rp49.000)'));
      await tester.tap(find.text('Bayar Sekarang (Rp49.000)'));
      await tester.pumpAndSettle();

      expect(capturedPlan, 'lifetime');
      expect(capturedMethod, 'bca_va');
      // Kartu Tagihan Midtrans Sandbox, Order ID, dan tombol Salin Link Pembayaran tidak lagi tampil
      expect(find.text('Tagihan Midtrans Sandbox'), findsNothing);
      expect(find.text('BYOU-TEST-12345'), findsNothing);
      expect(find.text('Salin Link Pembayaran'), findsNothing);
      // Tombol yang dipertahankan tetap muncul
      expect(find.text('Buka Halaman Bayar Midtrans'), findsOneWidget);
      expect(find.text('Cek Status Pembayaran'), findsOneWidget);
      expect(find.text('Ganti Metode'), findsOneWidget);

      // Cek status pertama: masih Menunggu -> tetap Free
      await tester.ensureVisible(find.text('Cek Status Pembayaran'));
      await tester.tap(find.text('Cek Status Pembayaran'));
      await tester.pumpAndSettle();
      expect(currentType, AccountType.free);
      expect(find.textContaining('Menunggu'), findsOneWidget);

      // Cek status kedua: ACTIVE -> langsung menjadi Premium
      await tester.tap(find.text('Cek Status Pembayaran'));
      await tester.pumpAndSettle();
      expect(currentType, AccountType.premium);
      expect(find.text('Akun kamu sudah berstatus Premium'), findsOneWidget);
    });

    testWidgets('Gagal membuat tagihan Midtrans tidak meloloskan user ke Premium', (tester) async {
      AccountType currentType = AccountType.free;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PremiumPage(
                accountType: currentType,
                onUpgradePremium: () async {
                  currentType = AccountType.premium;
                },
                onPaymentVerified: () {
                  currentType = AccountType.premium;
                },
                onBack: () {},
                createPaymentOverride: ({
                  required String planCode,
                  required String paymentMethod,
                }) async {
                  return {
                    'success': false,
                    'message': 'MIDTRANS_SERVER_KEY belum dikonfigurasi.',
                  };
                },
              ),
            ),
          ),
        ),
      );

      await tester.ensureVisible(find.text('Upgrade Premium'));
      await tester.tap(find.text('Upgrade Premium'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Bayar Sekarang (Rp19.000)'));
      await tester.tap(find.text('Bayar Sekarang (Rp19.000)'));
      await tester.pumpAndSettle();

      expect(currentType, AccountType.free);
      expect(
        find.text('MIDTRANS_SERVER_KEY belum dikonfigurasi.'),
        findsOneWidget,
      );
    });

    testWidgets('Status EXPIRED / FAILED tidak mengaktifkan Premium dan menampilkan tombol Buat Transaksi Baru', (tester) async {
      AccountType currentType = AccountType.free;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PremiumPage(
                accountType: currentType,
                onUpgradePremium: () async {
                  currentType = AccountType.premium;
                },
                onPaymentVerified: () {
                  currentType = AccountType.premium;
                },
                onBack: () {},
                createPaymentOverride: ({
                  required String planCode,
                  required String paymentMethod,
                }) async =>
                    {
                  'success': true,
                  'orderId': 'BYOU-EXP-999',
                  'planName': 'BYOU Premium Bulanan',
                  'paymentMethodLabel': 'QRIS',
                  'amount': 19000,
                  'redirectUrl':
                      'https://app.sandbox.midtrans.com/snap/v4/redirection/exp',
                },
                checkPaymentOverride: ({required String orderId}) async => {
                  'success': true,
                  'orderId': orderId,
                  'status': 'expired',
                  'isPremium': false,
                },
              ),
            ),
          ),
        ),
      );

      await tester.ensureVisible(find.text('Upgrade Premium'));
      await tester.tap(find.text('Upgrade Premium'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Bayar Sekarang (Rp19.000)'));
      await tester.tap(find.text('Bayar Sekarang (Rp19.000)'));
      await tester.pumpAndSettle();

      expect(find.text('Tagihan Midtrans Sandbox'), findsNothing);
      expect(find.text('Salin Link Pembayaran'), findsNothing);
      expect(find.text('Buka Halaman Bayar Midtrans'), findsOneWidget);

      await tester.ensureVisible(find.text('Cek Status Pembayaran'));
      await tester.tap(find.text('Cek Status Pembayaran'));
      await tester.pumpAndSettle();

      expect(currentType, AccountType.free);
      expect(find.textContaining('Gagal'), findsOneWidget);
      expect(find.text('Buat Transaksi Baru'), findsOneWidget);
      expect(find.text('Buka Halaman Bayar Midtrans'), findsNothing);

      // Klik Buat Transaksi Baru kembali ke langkah pilih metode
      await tester.tap(find.text('Buat Transaksi Baru'));
      await tester.pumpAndSettle();
      expect(
        find.text('Langkah 2 dari 2 • Pilih Metode Pembayaran'),
        findsOneWidget,
      );
    });
  });

  group('PAY-01 — Keamanan Aktivasi Premium (Fail-Closed & Anti-Bypass)', () {
    testWidgets(
      'Supabase aktif tetapi sesi login habis TIDAK boleh jatuh ke jalur aktivasi offline',
      (tester) async {
        bool upgradeCalled = false;
        AccountType currentType = AccountType.free;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: PremiumPage(
                  accountType: currentType,
                  isSupabaseConfiguredOverride: true,
                  onUpgradePremium: () async {
                    upgradeCalled = true;
                    currentType = AccountType.premium;
                  },
                  onBack: () {},
                ),
              ),
            ),
          ),
        );

        await tester.ensureVisible(find.text('Upgrade Premium'));
        await tester.tap(find.text('Upgrade Premium'));
        await tester.pumpAndSettle();

        expect(upgradeCalled, isFalse);
        expect(currentType, AccountType.free);
        expect(
          find.textContaining('Sesi login kamu telah berakhir'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Tombol upgrade di ProfilPage mengarah ke halaman Premium (bukan aktivasi gratis langsung)',
      (tester) async {
        bool openedPremiumPage = false;
        bool unlockedDirectly = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ProfilPage(
                  userName: 'Tester BYOU',
                  userEmail: 'tester@byou.id',
                  isPremium: false,
                  onLogin: () {},
                  onLogout: () {},
                  onOpenRiwayat: () {},
                  onOpenCaraKerja: () {},
                  onOpenPremiumPage: () => openedPremiumPage = true,
                  onUnlockPremium: () => unlockedDirectly = true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final upgradeBtn = find.text('Buka');
        expect(upgradeBtn, findsOneWidget);
        await tester.ensureVisible(upgradeBtn);
        await tester.tap(upgradeBtn);
        await tester.pumpAndSettle();

        expect(openedPremiumPage, isTrue);
        expect(unlockedDirectly, isFalse);
      },
    );

    test(
      'Kontrak keamanan activate-premium/index.ts: fail-closed 3-lock, filter midtrans, tanpa .limit(1)',
      () {
        final candidates = [
          File('supabase/functions/activate-premium/index.ts'),
          File(r'd:\Semester 5\IPPL\BYOU\supabase\functions\activate-premium\index.ts'),
        ];
        final file = candidates.firstWhere((f) => f.existsSync());
        final src = file.readAsStringSync();

        // Fail-closed environment checks
        expect(src.contains("getEnv('APP_ENV')"), isTrue);
        expect(src.contains("getEnv('MIDTRANS_IS_PRODUCTION') ?? 'true'"), isTrue);
        expect(src.contains("getEnv('ALLOW_DEV_PREMIUM_SIMULATION') ?? 'false'"), isTrue);
        expect(src.contains("appEnv === 'development'"), isTrue);
        expect(src.contains('!isMidtransProduction'), isTrue);

        // Strict Midtrans source validation & no .limit(1)
        expect(src.contains(".eq('provider', 'midtrans')"), isTrue);
        expect(src.contains("midtransStatus !== 'settlement' && midtransStatus !== 'capture'"), isTrue);
        expect(src.contains('PREMIUM_PLANS[row.plan_code]'), isTrue);
        expect(
          RegExp(r'^\s*\.limit\s*\(', multiLine: true).hasMatch(src),
          isFalse,
        );
        expect(src.contains('403'), isTrue);
      },
    );
  });
}
