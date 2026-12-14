import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cocokin/halaman/admin_page.dart';
import 'package:cocokin/services/admin_catalog_constants.dart';
import 'package:cocokin/services/admin_data_service.dart';
import 'package:cocokin/services/payment_status_helper.dart';

class _FakeStatusAdminGateway implements AdminDataGateway {
  final AdminDashboardSnapshot snapshot;

  _FakeStatusAdminGateway(this.snapshot);

  @override
  Future<bool> verifyCurrentUserIsAdmin() async => true;

  @override
  Future<AdminDashboardSnapshot> fetchDashboardSnapshot() async => snapshot;

  @override
  Future<List<Map<String, dynamic>>> fetchAllProducts() async =>
      snapshot.products;

  @override
  Future<AdminActionResult<Map<String, dynamic>>> createProduct(
    Map<String, dynamic> payload,
  ) async =>
      const AdminActionResult(success: true, message: 'OK');

  @override
  Future<AdminActionResult<Map<String, dynamic>>> updateProduct(
    String productId,
    Map<String, dynamic> updates, {
    String? previousImageUrl,
  }) async =>
      const AdminActionResult(success: true, message: 'OK');

  @override
  Future<AdminActionResult<void>> deleteProduct(String productId) async =>
      const AdminActionResult(success: true, message: 'OK');

  @override
  Future<AdminActionResult<Map<String, dynamic>>> createShade(
    Map<String, dynamic> payload,
  ) async =>
      const AdminActionResult(success: true, message: 'OK');

  @override
  Future<AdminActionResult<Map<String, dynamic>>> updateShade(
    String shadeId,
    Map<String, dynamic> updates, {
    String? previousImageUrl,
  }) async =>
      const AdminActionResult(success: true, message: 'OK');

  @override
  Future<AdminActionResult<void>> deleteShade(String shadeId) async =>
      const AdminActionResult(success: true, message: 'OK');

  @override
  Future<AdminActionResult<String>> uploadCatalogPhoto({
    required Uint8List bytes,
    required String folder,
    required String entityKey,
    String? fileName,
    String? previousUrl,
  }) async =>
      const AdminActionResult(success: true, message: 'OK');
}

void main() {
  group('Penyeragaman Status Pembayaran & Langganan Premium (Skenario 1-5, 9-10)', () {
    final now = DateTime.utc(2026, 12, 14, 12, 0, 0);

    test('Skenario 1: Transaksi belum dibayar -> Transaksi Menunggu, Langganan Menunggu', () {
      final tx = {
        'status': 'pending',
        'midtrans_status': 'pending',
        'paid_at': null,
      };
      expect(
        PaymentStatusHelper.resolveTransactionStatus(tx),
        PaymentTransactionStatus.menunggu,
      );
      expect(
        PaymentStatusHelper.resolveSubscriptionStatus(tx, now: now),
        PremiumSubscriptionStatus.menunggu,
      );
    });

    test('Skenario 2: Pembayaran berhasil & terverifikasi -> Transaksi Sukses, Langganan Aktif', () {
      final tx = {
        'status': 'active',
        'midtrans_status': 'settlement',
        'paid_at': '2026-12-10T10:00:00Z',
        'expires_at': '2027-01-10T10:00:00Z',
      };
      expect(
        PaymentStatusHelper.resolveTransactionStatus(tx),
        PaymentTransactionStatus.sukses,
      );
      expect(
        PaymentStatusHelper.resolveSubscriptionStatus(tx, now: now),
        PremiumSubscriptionStatus.aktif,
      );
    });

    test('Skenario 3: Batas waktu pembayaran habis (belum bayar) -> Transaksi Gagal, Langganan tidak Aktif', () {
      final txExpireNew = {
        'status': 'failed',
        'midtrans_status': 'expire',
        'paid_at': null,
      };
      final txExpireLegacy = {
        'status': 'expired',
        'midtrans_status': 'expire',
        'paid_at': null,
      };
      for (final tx in [txExpireNew, txExpireLegacy]) {
        expect(
          PaymentStatusHelper.resolveTransactionStatus(tx),
          PaymentTransactionStatus.gagal,
        );
        expect(
          PaymentStatusHelper.resolveSubscriptionStatus(tx, now: now),
          isNull,
        );
      }
    });

    test('Skenario 4: Transaksi dibatalkan -> Transaksi Dibatalkan, Langganan tidak Aktif', () {
      final tx = {
        'status': 'cancelled',
        'midtrans_status': 'cancel',
        'paid_at': null,
      };
      expect(
        PaymentStatusHelper.resolveTransactionStatus(tx),
        PaymentTransactionStatus.dibatalkan,
      );
      expect(
        PaymentStatusHelper.resolveSubscriptionStatus(tx, now: now),
        isNull,
      );
    });

    test('Skenario 5 & 9: Masa aktif Premium berakhir -> Transaksi TETAP Sukses, Langganan menjadi Kedaluwarsa', () {
      final txExpiredSub = {
        'status': 'expired',
        'midtrans_status': 'settlement',
        'paid_at': '2026-11-01T10:00:00Z',
        'expires_at': '2026-12-01T10:00:00Z',
      };
      expect(
        PaymentStatusHelper.resolveTransactionStatus(txExpiredSub),
        PaymentTransactionStatus.sukses,
      );
      expect(
        PaymentStatusHelper.resolveSubscriptionStatus(txExpiredSub, now: now),
        PremiumSubscriptionStatus.kedaluwarsa,
      );
    });

    test('Skenario 10: Pengguna yang langganannya Kedaluwarsa tidak lagi memperoleh akses Premium', () {
      const pastExpiry = '2026-12-01T00:00:00Z';
      expect(
        AdminCatalogConstants.isVerifiedActivePremium(
          isPremiumFlag: true,
          premiumExpiresAt: pastExpiry,
        ),
        isFalse,
      );
      expect(
        PaymentStatusHelper.resolveProfileSubscriptionStatus(
          isPremiumFlag: true,
          premiumExpiresAt: pastExpiry,
          now: now,
        ),
        PremiumSubscriptionStatus.kedaluwarsa,
      );
    });
  });

  group('Skenario 7 & 8: Konsistensi Bahasa Indonesia & Filter Status di Admin Panel', () {
    tearDown(() {
      AdminDataService.debugGatewayOverride = null;
    });

    testWidgets('Admin Dashboard, Manajemen Premium, dan Filter Transaksi 100% Bahasa Indonesia', (tester) async {
      const snapshot = AdminDashboardSnapshot(
        products: [],
        users: [
          {
            'id': 'u-aktif',
            'full_name': 'Siti Aktif',
            'email': 'siti@byou.id',
            'role': 'user',
            'is_premium': true,
            'premium_expires_at': '2027-01-15T00:00:00Z',
            'isActivePremium': true,
            'premiumPlanKind': 'bulanan',
          },
          {
            'id': 'u-kedaluwarsa',
            'full_name': 'Budi Kedaluwarsa',
            'email': 'budi@byou.id',
            'role': 'user',
            'is_premium': false,
            'premium_expires_at': '2026-11-01T00:00:00Z',
            'isActivePremium': false,
            'premiumPlanKind': 'expired',
          },
        ],
        transactions: [
          {
            'id': 'tx-1',
            'user_id': 'u-aktif',
            'user_email': 'siti@byou.id',
            'external_order_id': 'BYOU-SUKSES-01',
            'plan_name': 'BYOU Premium Bulanan',
            'payment_method': 'bca_va',
            'amount': 19000,
            'status': 'active',
            'midtrans_status': 'settlement',
            'paid_at': '2026-12-13T10:00:00Z',
            'expires_at': '2027-01-13T10:00:00Z',
            'created_at': '2026-12-13T09:55:00Z',
          },
          {
            'id': 'tx-2',
            'user_id': 'u-kedaluwarsa',
            'user_email': 'budi@byou.id',
            'external_order_id': 'BYOU-KEDALUWARSA-02',
            'plan_name': 'BYOU Premium Bulanan',
            'payment_method': 'other_qris',
            'amount': 19000,
            'status': 'expired',
            'midtrans_status': 'settlement',
            'paid_at': '2026-10-01T10:00:00Z',
            'expires_at': '2026-11-01T10:00:00Z',
            'created_at': '2026-10-01T09:55:00Z',
          },
          {
            'id': 'tx-3',
            'user_id': 'u-kedaluwarsa',
            'user_email': 'budi@byou.id',
            'external_order_id': 'BYOU-MENUNGGU-03',
            'plan_name': 'BYOU Premium Bulanan',
            'payment_method': 'gopay',
            'amount': 19000,
            'status': 'pending',
            'midtrans_status': 'pending',
            'paid_at': null,
            'created_at': '2026-12-14T00:10:00Z',
          },
          {
            'id': 'tx-4',
            'user_id': 'u-kedaluwarsa',
            'user_email': 'budi@byou.id',
            'external_order_id': 'BYOU-GAGAL-04',
            'plan_name': 'BYOU Premium Bulanan',
            'payment_method': 'bni_va',
            'amount': 19000,
            'status': 'failed',
            'midtrans_status': 'expire',
            'paid_at': null,
            'created_at': '2026-12-12T00:10:00Z',
          },
          {
            'id': 'tx-5',
            'user_id': 'u-kedaluwarsa',
            'user_email': 'budi@byou.id',
            'external_order_id': 'BYOU-BATAL-05',
            'plan_name': 'BYOU Premium Lifetime',
            'payment_method': 'shopeepay',
            'amount': 49000,
            'status': 'cancelled',
            'midtrans_status': 'cancel',
            'paid_at': null,
            'created_at': '2026-12-11T00:10:00Z',
          },
        ],
        activities: [],
      );

      AdminDataService.debugGatewayOverride = _FakeStatusAdminGateway(snapshot);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AdminPage(
                adminName: 'Admin BYOU',
                adminEmail: 'admin@byou.id',
                onExitAdmin: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Dashboard: istilah Bahasa Indonesia konsisten (tanpa Pending/ACTIVE/settled)
      expect(find.text('Transaksi Sukses'), findsOneWidget);
      expect(find.text('Transaksi Menunggu'), findsOneWidget);
      expect(find.text('Transaksi Pending'), findsNothing);
      expect(find.text('Status settled/active'), findsNothing);
      expect(find.text('ACTIVE'), findsNothing);
      expect(find.text('PENDING'), findsNothing);
      expect(find.text('FAILED'), findsNothing);
      expect(find.text('CANCELLED'), findsNothing);

      // 2. Menu Premium -> Riwayat Status Langganan menampilkan Aktif, Kedaluwarsa, Menunggu
      await tester.tap(find.text('Premium').first);
      await tester.pumpAndSettle();
      expect(find.text('Riwayat Status Langganan'), findsOneWidget);
      expect(find.text('Aktif'), findsWidgets);
      expect(find.text('Kedaluwarsa'), findsWidgets);
      expect(find.text('Menunggu'), findsWidgets);

      // 3. Menu Transaksi -> Filter Status Bahasa Indonesia berfungsi
      await tester.tap(find.text('Transaksi').first);
      await tester.pumpAndSettle();
      expect(find.text('BYOU-SUKSES-01'), findsOneWidget);
      expect(find.text('BYOU-KEDALUWARSA-02'), findsOneWidget);
      expect(find.text('BYOU-MENUNGGU-03'), findsOneWidget);
      expect(find.text('BYOU-GAGAL-04'), findsOneWidget);
      expect(find.text('BYOU-BATAL-05'), findsOneWidget);

      // Filter ke "Sukses": mencakup transaksi yang langganannya aktif & yang sudah kedaluwarsa (tetap Sukses!)
      await tester.tap(find.text('Semua Status'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sukses').last);
      await tester.pumpAndSettle();
      expect(find.text('BYOU-SUKSES-01'), findsOneWidget);
      expect(find.text('BYOU-KEDALUWARSA-02'), findsOneWidget);
      expect(find.text('BYOU-MENUNGGU-03'), findsNothing);
      expect(find.text('BYOU-GAGAL-04'), findsNothing);

      // Filter ke "Gagal": hanya menampilkan BYOU-GAGAL-04 (bukan transaksi yang sudah Sukses)
      await tester.tap(find.text('Sukses').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gagal').last);
      await tester.pumpAndSettle();
      expect(find.text('BYOU-GAGAL-04'), findsOneWidget);
      expect(find.text('BYOU-KEDALUWARSA-02'), findsNothing);
    });
  });
}
