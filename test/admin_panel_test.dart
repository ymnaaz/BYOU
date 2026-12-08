import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cocokin/halaman/admin_page.dart';
import 'package:cocokin/halaman/profil_page.dart';
import 'package:cocokin/main.dart';
import 'package:cocokin/models/product_model.dart';
import 'package:cocokin/services/admin_catalog_constants.dart';
import 'package:cocokin/services/admin_data_service.dart';
import 'package:cocokin/services/api_service.dart';
import 'package:cocokin/services/product_matching_helper.dart';

/// 1x1 transparent PNG valid (67 bytes) untuk pengujian upload foto perangkat tanpa jaringan.
final Uint8List kValid1x1PngBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);

class FakeAdminGateway implements AdminDataGateway {
  bool isAdmin;
  final List<Map<String, dynamic>> products;
  final List<Map<String, dynamic>> users;
  final List<Map<String, dynamic>> transactions;
  final List<Map<String, dynamic>> activities = [];
  final List<String> uploadedPaths = [];
  int _idCounter = 100;

  FakeAdminGateway({
    required this.isAdmin,
    List<Map<String, dynamic>>? initialProducts,
    List<Map<String, dynamic>>? initialUsers,
    List<Map<String, dynamic>>? initialTransactions,
  })  : products = initialProducts ?? [],
        users = initialUsers ?? [],
        transactions = initialTransactions ?? [];

  @override
  Future<bool> verifyCurrentUserIsAdmin() async => isAdmin;

  @override
  Future<List<Map<String, dynamic>>> fetchAllProducts() async {
    if (!isAdmin) return const [];
    return List<Map<String, dynamic>>.from(products);
  }

  @override
  Future<AdminDashboardSnapshot> fetchDashboardSnapshot() async {
    if (!isAdmin) {
      return const AdminDashboardSnapshot(
        products: [],
        users: [],
        transactions: [],
        activities: [],
      );
    }
    return AdminDashboardSnapshot(
      products: List<Map<String, dynamic>>.from(products),
      users: List<Map<String, dynamic>>.from(users),
      transactions: List<Map<String, dynamic>>.from(transactions),
      activities: List<Map<String, dynamic>>.from(activities),
    );
  }

  @override
  Future<AdminActionResult<Map<String, dynamic>>> createProduct(
    Map<String, dynamic> payload,
  ) async {
    if (!isAdmin) {
      return const AdminActionResult(
        success: false,
        message: 'Akses ditolak.',
        errorCode: '42501',
      );
    }
    _idCounter++;
    final created = <String, dynamic>{
      'id': 'prod-test-$_idCounter',
      'name': payload['name'],
      'brand': payload['brand'],
      'category': payload['category'],
      'product_type': AdminCatalogConstants.productTypeForCategory(
        payload['category'].toString(),
      ),
      'price': payload['price'],
      'description': payload['description'] ?? '',
      'shopee_url': payload['shopee_url'] ?? '',
      'tokopedia_url': payload['tokopedia_url'] ?? '',
      'image_url': payload['image_url'] ?? '',
      'is_active': payload['is_active'] != false,
      'created_at': '2026-12-08T12:00:00Z',
      'shades': <Map<String, dynamic>>[],
    };
    products.insert(0, created);
    activities.insert(0, {
      'id': 'act-$_idCounter',
      'admin_email': 'admin@byou.id',
      'action_type': 'create_product',
      'entity_type': 'product',
      'entity_name': '${created['brand']} — ${created['name']}',
      'details': 'Tambah produk pada pengujian',
      'created_at': '2026-12-08T12:00:00Z',
    });
    return AdminActionResult(
      success: true,
      message: 'Produk "${created['name']}" berhasil ditambahkan.',
      data: created,
    );
  }

  @override
  Future<AdminActionResult<Map<String, dynamic>>> updateProduct(
    String productId,
    Map<String, dynamic> updates, {
    String? previousImageUrl,
  }) async {
    final idx = products.indexWhere((p) => p['id'] == productId);
    if (idx < 0) {
      return const AdminActionResult(
        success: false,
        message: 'Produk tidak ditemukan.',
      );
    }
    final next = <String, dynamic>{
      ...products[idx],
      ...updates,
    };
    products[idx] = next;
    activities.insert(0, {
      'id': 'act-upd-$productId',
      'admin_email': 'admin@byou.id',
      'action_type': 'update_product',
      'entity_type': 'product',
      'entity_name': '${next['brand']} — ${next['name']}',
      'details': 'Edit produk pada pengujian',
      'created_at': '2026-12-08T12:05:00Z',
    });
    return AdminActionResult(
      success: true,
      message: 'Produk "${next['name']}" berhasil diperbarui.',
      data: next,
    );
  }

  @override
  Future<AdminActionResult<void>> deleteProduct(String productId) async {
    products.removeWhere((p) => p['id'] == productId);
    activities.insert(0, {
      'id': 'act-del-$productId',
      'admin_email': 'admin@byou.id',
      'action_type': 'delete_product',
      'entity_type': 'product',
      'entity_name': productId,
      'details': 'Hapus produk',
      'created_at': '2026-12-08T12:10:00Z',
    });
    return const AdminActionResult(
      success: true,
      message: 'Produk berhasil dihapus.',
    );
  }

  @override
  Future<AdminActionResult<Map<String, dynamic>>> createShade(
    Map<String, dynamic> payload,
  ) async {
    final prodId = payload['product_id'].toString();
    final idx = products.indexWhere((p) => p['id'] == prodId);
    if (idx < 0) {
      return const AdminActionResult(
        success: false,
        message: 'Produk induk tidak ditemukan.',
      );
    }
    _idCounter++;
    final newShade = <String, dynamic>{
      'id': 'shade-test-$_idCounter',
      ...payload,
    };
    final shades = List<Map<String, dynamic>>.from(
      (products[idx]['shades'] as List).cast<Map<String, dynamic>>(),
    )..add(newShade);
    products[idx] = {
      ...products[idx],
      'shades': shades,
    };
    activities.insert(0, {
      'id': 'act-sh-$_idCounter',
      'admin_email': 'admin@byou.id',
      'action_type': 'create_shade',
      'entity_type': 'shade',
      'entity_name': newShade['name'].toString(),
      'details': 'Tambah shade',
      'created_at': '2026-12-08T12:15:00Z',
    });
    return AdminActionResult(
      success: true,
      message: 'Shade "${newShade['name']}" berhasil ditambahkan.',
      data: newShade,
    );
  }

  @override
  Future<AdminActionResult<Map<String, dynamic>>> updateShade(
    String shadeId,
    Map<String, dynamic> updates, {
    String? previousImageUrl,
  }) async {
    for (int pIdx = 0; pIdx < products.length; pIdx++) {
      final shades = List<Map<String, dynamic>>.from(
        (products[pIdx]['shades'] as List).cast<Map<String, dynamic>>(),
      );
      final sIdx = shades.indexWhere((s) => s['id'] == shadeId);
      if (sIdx >= 0) {
        final updated = <String, dynamic>{...shades[sIdx], ...updates};
        shades[sIdx] = updated;
        products[pIdx] = {...products[pIdx], 'shades': shades};
        return AdminActionResult(
          success: true,
          message: 'Shade "${updated['name']}" berhasil diperbarui.',
          data: updated,
        );
      }
    }
    return const AdminActionResult(
      success: false,
      message: 'Shade tidak ditemukan.',
    );
  }

  @override
  Future<AdminActionResult<void>> deleteShade(String shadeId) async {
    for (int pIdx = 0; pIdx < products.length; pIdx++) {
      final shades = List<Map<String, dynamic>>.from(
        (products[pIdx]['shades'] as List).cast<Map<String, dynamic>>(),
      );
      final before = shades.length;
      shades.removeWhere((s) => s['id'] == shadeId);
      if (shades.length != before) {
        products[pIdx] = {...products[pIdx], 'shades': shades};
        return const AdminActionResult(
          success: true,
          message: 'Shade berhasil dihapus.',
        );
      }
    }
    return const AdminActionResult(
      success: false,
      message: 'Shade tidak ditemukan.',
    );
  }

  @override
  Future<AdminActionResult<String>> uploadCatalogPhoto({
    required Uint8List bytes,
    required String folder,
    required String entityKey,
    String? fileName,
    String? previousUrl,
  }) async {
    final check = AdminCatalogConstants.validateCatalogPhotoBytes(
      bytes,
      fileName: fileName,
    );
    if (!check.isValid) {
      return AdminActionResult(
        success: false,
        message: check.errorMessage ?? 'Foto tidak valid.',
      );
    }
    final path = '$folder/${entityKey}_uploaded.${check.extension}';
    uploadedPaths.add(path);
    return AdminActionResult(
      success: true,
      message: 'Foto berhasil diunggah.',
      data: 'storage://catalog-images/$path',
    );
  }
}

Widget _wrapInShell(Widget child) {
  return MaterialApp(
    home: Scaffold(
      backgroundColor: CocokinColors.bgMain,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    ),
  );
}

void main() {
  tearDown(() {
    AdminDataService.debugGatewayOverride = null;
  });

  group('1. Unit Test Validasi, Matching CSV, Premium & Storage Path', () {
    test('Validator foto menolak file kosong, format bukan gambar, dan > 5 MB', () {
      expect(
        AdminCatalogConstants.validateCatalogPhotoBytes(Uint8List(0)).isValid,
        isFalse,
      );
      expect(
        AdminCatalogConstants.validateCatalogPhotoBytes(
          Uint8List.fromList('bukan_gambar_valid'.codeUnits),
        ).isValid,
        isFalse,
      );
      expect(
        AdminCatalogConstants.validateCatalogPhotoBytes(kValid1x1PngBytes).isValid,
        isTrue,
      );
      final over5Mb = Uint8List(AdminCatalogConstants.maxPhotoSizeBytes + 10)
        ..[0] = 0x89
        ..[1] = 0x50
        ..[2] = 0x4E
        ..[3] = 0x47;
      expect(
        AdminCatalogConstants.validateCatalogPhotoBytes(over5Mb).isValid,
        isFalse,
      );
    });

    test('Ekstraksi path Storage hanya untuk bucket catalog-images internal', () {
      const supaBase = 'https://izgfxqikndcuhrepcjjd.supabase.co';
      expect(
        AdminCatalogConstants.extractCatalogStorageObjectPath(
          '$supaBase/storage/v1/object/public/catalog-images/products/lip_1.png',
          supabaseBaseUrl: supaBase,
        ),
        equals('products/lip_1.png'),
      );
      // URL CDN eksternal (mis. Guardian) tidak pernah dianggap objek Storage internal
      expect(
        AdminCatalogConstants.extractCatalogStorageObjectPath(
          'https://guardianindonesia.co.id/media/catalog/product/31/3121126.jpg',
          supabaseBaseUrl: supaBase,
        ),
        isNull,
      );
    });

    test('Multi-select Personal Color Matching kompatibel penuh dengan ProductMatchingHelper', () {
      final skinCsv = AdminCatalogConstants.joinCsvTokens(
        {'Medium', 'Light'},
        AdminCatalogConstants.skinToneOptions,
      );
      final utCsv = AdminCatalogConstants.joinCsvTokens(
        {'Warm'},
        AdminCatalogConstants.undertoneOptions,
      );
      final pcCsv = AdminCatalogConstants.joinCsvTokens(
        {'Warm Autumn', 'Warm Spring'},
        AdminCatalogConstants.personalColorOptions,
      );

      expect(skinCsv, equals('Light, Medium'));
      expect(utCsv, equals('Warm'));
      expect(pcCsv, equals('Warm Spring, Warm Autumn'));

      final mappedProduct = ApiService.mapSupabaseProductRow({
        'id': '9aae545b-b8e8-402b-8cd3-be48a09418ca',
        'name': 'Staylock Lip Matte',
        'brand': 'Wardah',
        'category': 'Lip Product',
        'product_type': 'lip',
        'price': 79000,
        'description': 'Lip matte tahan lama.',
        'shopee_url': '',
        'tokopedia_url': '',
        'image_url': '',
        'shades': [
          {
            'id': 'da015053-f880-4a45-9181-dec9a8f512cb',
            'name': '06 Poeme',
            'color_hex': '#98253A',
            'skin_tone': skinCsv,
            'undertone': utCsv,
            'personal_color': pcCsv,
            'shade_image_url': '',
            'sort_order': 1,
          },
        ],
      });

      const analysis = AnalysisResultModel(
        skinTone: 'Medium',
        skinToneHex: 0xFFC59B7B,
        undertone: 'Warm',
        undertoneHex: 0xFFD9A773,
        personalColor: 'Warm Autumn',
      );

      final ranked = ProductMatchingHelper.evaluateCatalogProducts(
        [mappedProduct],
        analysis: analysis,
      );
      expect(ranked.first['recommendedShade'], equals('06 Poeme'));
      // +3 (Personal Color) + 2 (Undertone) + 2 (Skin Tone) = 7
      expect(ranked.first['matchScore'], equals(7));
    });
  });

  group('2. Pengujian Keamanan Role & Pemisahan Hak Akses', () {
    testWidgets('Pengguna biasa tidak melihat menu Admin di ProfilPage dan ditolak di AdminPage', (tester) async {
      await tester.pumpWidget(
        _wrapInShell(
          ProfilPage(
            userName: 'Pengguna Biasa',
            userEmail: 'user@gmail.com',
            isPremium: false,
            isAdmin: false,
            onLogin: () {},
            onLogout: () {},
            onOpenRiwayat: () {},
            onOpenCaraKerja: () {},
            onUnlockPremium: () {},
          ),
        ),
      );
      expect(find.text('Admin Panel BYOU'), findsNothing);

      AdminDataService.debugGatewayOverride = FakeAdminGateway(isAdmin: false);
      bool exited = false;
      await tester.pumpWidget(
        _wrapInShell(
          AdminPage(
            adminName: 'User',
            adminEmail: 'user@gmail.com',
            onExitAdmin: () => exited = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Akses Ditolak'), findsOneWidget);
      expect(find.text('Ringkasan Real-Time Supabase'), findsNothing);
      await tester.tap(find.text('Kembali ke Aplikasi BYOU'));
      await tester.pump();
      expect(exited, isTrue);
    });

    testWidgets('Akun Admin melihat menu Admin Panel BYOU di ProfilPage', (tester) async {
      bool opened = false;
      await tester.pumpWidget(
        _wrapInShell(
          ProfilPage(
            userName: 'Admin BYOU',
            userEmail: 'admin@byou.id',
            isPremium: true,
            isAdmin: true,
            onLogin: () {},
            onLogout: () {},
            onOpenRiwayat: () {},
            onOpenCaraKerja: () {},
            onUnlockPremium: () {},
            onOpenAdminPanel: () => opened = true,
          ),
        ),
      );

      expect(find.text('Admin Panel BYOU'), findsOneWidget);
      await tester.tap(find.text('Admin Panel BYOU'));
      await tester.pump();
      expect(opened, isTrue);
    });
  });

  group('3. Dashboard, CRUD Produk/Shade Dinamis (>8 Shade), Upload Foto & Monitoring', () {
    late FakeAdminGateway fakeGateway;

    setUp(() {
      // Buat 10 shade pada produk pertama untuk membuktikan jumlah shade dinamis (> 8 shade)
      final tenShades = List.generate(
        10,
        (i) => <String, dynamic>{
          'id': 'sh-init-${i + 1}',
          'product_id': 'prod-1',
          'name': '${(i + 1).toString().padLeft(2, '0')} Shade Varian ${i + 1}',
          'color_hex': '#C77977',
          'skin_tone': 'Light, Medium',
          'undertone': 'Warm',
          'personal_color': 'Warm Spring',
          'shade_image_url': '',
          'sort_order': i + 1,
        },
      );

      fakeGateway = FakeAdminGateway(
        isAdmin: true,
        initialProducts: [
          {
            'id': 'prod-1',
            'name': 'Wardah Glasting Liquid Lip',
            'brand': 'Wardah',
            'category': 'Lip Product',
            'product_type': 'lip',
            'price': 89000,
            'description': 'Glossy liquid lip.',
            'shopee_url': '',
            'tokopedia_url': '',
            'image_url': '',
            'is_active': true,
            'created_at': '2026-12-08T08:00:00Z',
            'shades': tenShades,
          },
        ],
        initialUsers: [
          {
            'id': 'u-admin',
            'full_name': 'Admin BYOU',
            'email': 'admin@byou.id',
            'role': 'admin',
            'is_premium': true,
            'premium_expires_at': null,
            'isActivePremium': true,
            'premiumPlanKind': 'lifetime',
            'created_at': '2026-12-01T00:00:00Z',
          },
          {
            'id': 'u-monthly',
            'full_name': 'Siti Bulanan',
            'email': 'siti@gmail.com',
            'role': 'user',
            'is_premium': true,
            'premium_expires_at': '2099-01-01T00:00:00Z',
            'isActivePremium': true,
            'premiumPlanKind': 'bulanan',
            'created_at': '2026-12-02T00:00:00Z',
          },
          {
            'id': 'u-expired',
            'full_name': 'Budi Expired',
            'email': 'budi@gmail.com',
            'role': 'user',
            'is_premium': true,
            'premium_expires_at': '2020-01-01T00:00:00Z',
            'isActivePremium': false,
            'premiumPlanKind': 'expired',
            'created_at': '2026-11-01T00:00:00Z',
          },
        ],
        initialTransactions: [
          {
            'id': 'tx-1',
            'user_id': 'u-monthly',
            'user_email': 'siti@gmail.com',
            'external_order_id': 'BYOU-BULANAN-001',
            'plan_name': 'BYOU Premium Bulanan',
            'payment_method': 'other_qris',
            'amount': 19000,
            'status': 'active',
            'midtrans_status': 'settlement',
            'paid_at': '2026-12-02T01:00:00Z',
            'created_at': '2026-12-02T00:55:00Z',
          },
          {
            'id': 'tx-2',
            'user_id': 'u-expired',
            'user_email': 'budi@gmail.com',
            'external_order_id': 'BYOU-PENDING-002',
            'plan_name': 'BYOU Premium Lifetime',
            'payment_method': 'gopay',
            'amount': 49000,
            'status': 'pending',
            'midtrans_status': 'pending',
            'paid_at': null,
            'created_at': '2026-12-08T01:00:00Z',
          },
        ],
      );
      AdminDataService.debugGatewayOverride = fakeGateway;
    });

    testWidgets('Dashboard menghitung statistik terverifikasi tanpa menganggap pending/expired sebagai Premium aktif', (tester) async {
      await tester.pumpWidget(
        _wrapInShell(
          AdminPage(
            adminName: 'Admin BYOU',
            adminEmail: 'admin@byou.id',
            onExitAdmin: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ringkasan Real-Time Supabase'), findsOneWidget);
      // Total pengguna = 3, Premium Aktif = 2 (1 Lifetime + 1 Bulanan; expired tidak dihitung)
      expect(find.text('3'), findsWidgets);
      expect(find.text('2'), findsWidgets);
      // Total shade awal = 10
      expect(find.text('10'), findsWidgets);
      expect(find.text('Produk tanpa foto utama: 1'), findsOneWidget);
      expect(find.text('Shade tanpa foto spesifik: 10'), findsOneWidget);
    });

    testWidgets('Tambah produk + upload foto perangkat, kelola >10 shade dinamis + multi-select matching, dan monitoring read-only', (tester) async {
      await tester.binding.setSurfaceSize(const Size(820, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _wrapInShell(
          AdminPage(
            adminName: 'Admin BYOU',
            adminEmail: 'admin@byou.id',
            onExitAdmin: () {},
            debugPickImage: () async => PickedCatalogImage(
              bytes: kValid1x1PngBytes,
              fileName: 'produk_baru.png',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Buka Menu Katalog
      await tester.tap(find.text('Katalog'));
      await tester.pumpAndSettle();

      expect(find.text('Detail & Shade (10)'), findsOneWidget);

      // Tambah Produk Baru beserta upload foto dari perangkat
      await tester.tap(find.text('Tambah Produk Baru'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Unggah Foto'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Preview foto baru: produk_baru.png'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Nama Produk *'),
        'Emina Glow Blush',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Brand *'),
        'Emina',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Harga (IDR) *'),
        '56000',
      );
      await tester.tap(find.text('Simpan Produk'));
      await tester.pumpAndSettle();

      expect(fakeGateway.products.length, equals(2));
      expect(fakeGateway.uploadedPaths.length, equals(1));
      expect(find.text('Emina Glow Blush'), findsOneWidget);

      // Buka Detail & Shade pada produk pertama yang sudah memiliki 10 shade, lalu tambah shade ke-11
      await tester.tap(find.text('Detail & Shade (10)'));
      await tester.pumpAndSettle();
      expect(find.text('Daftar Shade (10)'), findsOneWidget);

      await tester.tap(find.widgetWithText(ElevatedButton, 'Tambah Shade'));
      await tester.pumpAndSettle();

      // Upload foto shade dari perangkat
      await tester.tap(find.text('Unggah Foto'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Nama & Nomor/Kode Shade *'),
        '11 Mauve Harmony',
      );
      // Pilih multi-select Personal Color Matching
      await tester.tap(find.widgetWithText(FilterChip, 'Light'));
      await tester.tap(find.widgetWithText(FilterChip, 'Medium'));
      await tester.tap(find.widgetWithText(FilterChip, 'Cool'));
      await tester.tap(find.widgetWithText(FilterChip, 'Cool Summer'));
      await tester.pump();

      await tester.tap(find.widgetWithText(ElevatedButton, 'Tambah Shade').last);
      await tester.pumpAndSettle();

      // Kini produk memiliki 11 shade (dinamis, tidak dibatasi 8) + foto shade terunggah
      expect(find.text('Daftar Shade (11)'), findsOneWidget);
      expect(fakeGateway.uploadedPaths.length, equals(2));
      final createdShade = (fakeGateway.products
              .firstWhere((p) => p['id'] == 'prod-1')['shades'] as List)
          .last as Map<String, dynamic>;
      expect(createdShade['name'], equals('11 Mauve Harmony'));
      expect(createdShade['skin_tone'], equals('Light, Medium'));
      expect(createdShade['undertone'], equals('Cool'));
      expect(createdShade['personal_color'], equals('Cool Summer'));
      expect(
        createdShade['shade_image_url'].toString(),
        contains('shades/prod-1/'),
      );

      // Kembali ke daftar produk lalu uji Hapus Produk dengan dialog konfirmasi pada produk baru
      await tester.tap(find.text('Kembali ke Daftar Produk'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus').first);
      await tester.pumpAndSettle();
      expect(find.text('Hapus Produk?'), findsOneWidget);
      await tester.tap(find.text('Ya, Hapus Permanen'));
      await tester.pumpAndSettle();
      expect(fakeGateway.products.length, equals(1));

      // Cek Menu Pengguna
      await tester.tap(find.text('Pengguna'));
      await tester.pumpAndSettle();
      expect(find.text('Siti Bulanan'), findsOneWidget);

      // Cek Menu Premium bersifat read-only monitoring (tanpa tombol aktivasi manual)
      await tester.tap(find.text('Premium').first);
      await tester.pumpAndSettle();
      expect(
        find.text('Mode Monitoring Entitlement Terverifikasi'),
        findsOneWidget,
      );
      expect(find.text('Siti Bulanan'), findsOneWidget);

      // Cek Menu Transaksi, Aktivitas Admin & Pengaturan
      await tester.tap(find.text('Transaksi').first);
      await tester.pumpAndSettle();
      expect(find.text('BYOU-BULANAN-001'), findsOneWidget);
      expect(find.text('BYOU-PENDING-002'), findsOneWidget);

      await tester.ensureVisible(find.text('Aktivitas Admin').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aktivitas Admin').first);
      await tester.pumpAndSettle();
      expect(find.textContaining('Tambah Produk — Emina — Emina Glow Blush'), findsOneWidget);
      expect(find.textContaining('Tambah Shade — 11 Mauve Harmony'), findsOneWidget);

      await tester.ensureVisible(find.text('Pengaturan').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pengaturan').first);
      await tester.pumpAndSettle();
      expect(find.text('Status Kesiapan Infrastruktur Admin'), findsOneWidget);
    });
  });
}
