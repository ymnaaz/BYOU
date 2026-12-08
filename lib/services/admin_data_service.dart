import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'admin_catalog_constants.dart';
import 'api_service.dart';
import 'product_matching_helper.dart';
import 'supabase_config.dart';

/// Model ringkas hasil operasi Admin (CRUD & upload).
class AdminActionResult<T> {
  final bool success;
  final String message;
  final T? data;
  final String? errorCode;

  const AdminActionResult({
    required this.success,
    required this.message,
    this.data,
    this.errorCode,
  });
}

/// Snapshot lengkap untuk Dashboard & panel monitoring Admin BYOU.
/// Seluruh angka dihitung langsung dari data aktual Supabase (tanpa angka dummy).
class AdminDashboardSnapshot {
  final List<Map<String, dynamic>> products;
  final List<Map<String, dynamic>> users;
  final List<Map<String, dynamic>> transactions;
  final List<Map<String, dynamic>> activities;
  final bool usersAdminRlsReady;
  final bool transactionsAdminRlsReady;
  final bool activityTableReady;
  final bool storageBucketReady;
  final List<String> configurationNotes;

  const AdminDashboardSnapshot({
    required this.products,
    required this.users,
    required this.transactions,
    required this.activities,
    this.usersAdminRlsReady = true,
    this.transactionsAdminRlsReady = true,
    this.activityTableReady = true,
    this.storageBucketReady = true,
    this.configurationNotes = const [],
  });

  int get totalUsers => users.length;

  int get activePremiumUsers =>
      users.where((u) => u['isActivePremium'] == true).length;

  int get lifetimePremiumUsers => users
      .where(
        (u) => u['isActivePremium'] == true && u['premiumPlanKind'] == 'lifetime',
      )
      .length;

  int get monthlyPremiumUsers => users
      .where(
        (u) => u['isActivePremium'] == true && u['premiumPlanKind'] == 'bulanan',
      )
      .length;

  int get totalProducts => products.length;

  int get activeProductsCount =>
      products.where((p) => p['is_active'] != false).length;

  int get totalShades {
    int count = 0;
    for (final p in products) {
      final shades = p['shades'];
      if (shades is List) count += shades.length;
    }
    return count;
  }

  int get successfulTransactions => transactions.where((t) {
        final st = (t['status'] ?? '').toString().toLowerCase();
        final paidAt = (t['paid_at'] ?? '').toString().trim();
        return st == 'active' || paidAt.isNotEmpty;
      }).length;

  int get pendingTransactions => transactions
      .where((t) => (t['status'] ?? '').toString().toLowerCase() == 'pending')
      .length;

  List<Map<String, dynamic>> get productsWithoutImage => products.where((p) {
        final url = (p['image_url'] ?? '').toString().trim();
        return !ProductMatchingHelper.isValidHttpImageUrl(url);
      }).toList();

  List<Map<String, dynamic>> get shadesWithoutImage {
    final missing = <Map<String, dynamic>>[];
    for (final p in products) {
      final shades = (p['shades'] as List? ?? const []).whereType<Map>();
      for (final s in shades) {
        final url = (s['shade_image_url'] ?? '').toString().trim();
        if (!ProductMatchingHelper.isValidHttpImageUrl(url)) {
          missing.add({
            ...Map<String, dynamic>.from(s),
            'product_name': p['name'] ?? '-',
            'product_brand': p['brand'] ?? '-',
          });
        }
      }
    }
    return missing;
  }

  List<Map<String, dynamic>> get recentProducts {
    final copy = List<Map<String, dynamic>>.from(products);
    copy.sort((a, b) {
      final ca = (a['created_at'] ?? '').toString();
      final cb = (b['created_at'] ?? '').toString();
      return cb.compareTo(ca);
    });
    return copy.take(5).toList();
  }

  List<Map<String, dynamic>> get recentTransactions {
    final copy = List<Map<String, dynamic>>.from(transactions);
    copy.sort((a, b) {
      final ca = (a['created_at'] ?? '').toString();
      final cb = (b['created_at'] ?? '').toString();
      return cb.compareTo(ca);
    });
    return copy.take(5).toList();
  }

  List<Map<String, dynamic>> get recentActivities =>
      activities.take(8).toList();
}

/// Kontrak gateway data Admin agar seluruh operasi Admin dapat diuji deterministik
/// pada unit/widget test tanpa menyentuh data produksi.
abstract class AdminDataGateway {
  Future<bool> verifyCurrentUserIsAdmin();

  Future<AdminDashboardSnapshot> fetchDashboardSnapshot();

  Future<List<Map<String, dynamic>>> fetchAllProducts();

  Future<AdminActionResult<Map<String, dynamic>>> createProduct(
    Map<String, dynamic> payload,
  );

  Future<AdminActionResult<Map<String, dynamic>>> updateProduct(
    String productId,
    Map<String, dynamic> updates, {
    String? previousImageUrl,
  });

  Future<AdminActionResult<void>> deleteProduct(String productId);

  Future<AdminActionResult<Map<String, dynamic>>> createShade(
    Map<String, dynamic> payload,
  );

  Future<AdminActionResult<Map<String, dynamic>>> updateShade(
    String shadeId,
    Map<String, dynamic> updates, {
    String? previousImageUrl,
  });

  Future<AdminActionResult<void>> deleteShade(String shadeId);

  Future<AdminActionResult<String>> uploadCatalogPhoto({
    required Uint8List bytes,
    required String folder,
    required String entityKey,
    String? fileName,
    String? previousUrl,
  });
}

/// Layanan pusat Admin BYOU yang berbicara langsung ke Supabase Cloud
/// menggunakan sesi Supabase Auth pengguna aktif (divalidasi oleh RLS `public.is_admin()`).
///
/// TIDAK PERNAH menyimpan atau memakai `service_role` key di sisi client.
class AdminDataService {
  AdminDataService._();

  static final SupabaseAdminDataGateway _defaultGateway =
      SupabaseAdminDataGateway();

  @visibleForTesting
  static AdminDataGateway? debugGatewayOverride;

  static AdminDataGateway get gateway => debugGatewayOverride ?? _defaultGateway;
}

class SupabaseAdminDataGateway implements AdminDataGateway {
  final List<Map<String, dynamic>> _sessionActivities = [];
  bool _activityTableMissingDetected = false;
  bool _storageBucketMissingDetected = false;

  static const String _adminProductSelect =
      'id, legacy_id, name, brand, category, product_type, description, '
      'price, shopee_url, tokopedia_url, image_url, is_active, created_at, updated_at, '
      'shades(id, product_id, name, color_hex, skin_tone, undertone, personal_color, shade_image_url, sort_order, created_at)';

  @override
  Future<bool> verifyCurrentUserIsAdmin() {
    return ApiService.isCurrentUserAdmin();
  }

  SupabaseClient? _requireAuthenticatedClient() {
    final client = SupabaseConfig.clientOrNull;
    if (client == null || client.auth.currentSession == null) return null;
    return client;
  }

  @override
  Future<List<Map<String, dynamic>>> fetchAllProducts() async {
    final client = _requireAuthenticatedClient();
    if (client == null) return const [];
    final isAdmin = await verifyCurrentUserIsAdmin();
    if (!isAdmin) return const [];

    final rows = await client
        .from('products')
        .select(_adminProductSelect)
        .order('created_at', ascending: false)
        .order('legacy_id', ascending: true);

    return (rows as List)
        .whereType<Map>()
        .map((r) => _normalizeAdminProductRow(Map<String, dynamic>.from(r)))
        .toList();
  }

  Map<String, dynamic> _normalizeAdminProductRow(Map<String, dynamic> row) {
    final rawShades = (row['shades'] as List? ?? const [])
        .whereType<Map>()
        .map((s) => Map<String, dynamic>.from(s))
        .toList();
    rawShades.sort((a, b) {
      final ao = (a['sort_order'] as num?)?.toInt() ?? 0;
      final bo = (b['sort_order'] as num?)?.toInt() ?? 0;
      if (ao != bo) return ao.compareTo(bo);
      return (a['name'] ?? '').toString().compareTo((b['name'] ?? '').toString());
    });
    return {
      ...row,
      'is_active': row['is_active'] != false,
      'price': (row['price'] as num?)?.toInt() ?? 0,
      'shades': rawShades,
    };
  }

  @override
  Future<AdminDashboardSnapshot> fetchDashboardSnapshot() async {
    final client = _requireAuthenticatedClient();
    if (client == null || !(await verifyCurrentUserIsAdmin())) {
      return const AdminDashboardSnapshot(
        products: [],
        users: [],
        transactions: [],
        activities: [],
      );
    }

    final notes = <String>[];
    List<Map<String, dynamic>> products = const [];
    try {
      products = await fetchAllProducts();
    } catch (e) {
      debugPrint('[AdminDataService] fetchAllProducts error: $e');
    }

    // 1. Fetch Users dari public.profiles (aman tanpa password/token)
    bool usersRlsReady = true;
    final users = <Map<String, dynamic>>[];
    final userById = <String, Map<String, dynamic>>{};
    try {
      List<dynamic> profileRows;
      try {
        profileRows = await client
            .from('profiles')
            .select(
              'id, full_name, email, role, is_premium, premium_expires_at, created_at, updated_at',
            )
            .order('created_at', ascending: false);
      } catch (_) {
        profileRows = await client
            .from('profiles')
            .select('id, full_name, email, role, is_premium, created_at, updated_at')
            .order('created_at', ascending: false);
      }

      for (final raw in profileRows.whereType<Map>()) {
        final u = _enrichProfileRow(Map<String, dynamic>.from(raw));
        users.add(u);
        final uid = (u['id'] ?? '').toString();
        if (uid.isNotEmpty) userById[uid] = u;
      }

      final currentUid = client.auth.currentUser?.id ?? '';
      if (users.length <= 1 &&
          users.every((u) => (u['id'] ?? '').toString() == currentUid)) {
        usersRlsReady = false;
        notes.add(
          'Policy RLS "profiles_select_admin" belum diaktifkan di Supabase, sehingga daftar pengguna baru menampilkan akun Admin yang sedang login.',
        );
      }
    } catch (e) {
      usersRlsReady = false;
      notes.add('Gagal memuat seluruh profil pengguna dari Supabase: $e');
    }

    // 2. Fetch Transaksi & Langganan dari public.premium_subscriptions (tanpa snap_token)
    bool txRlsReady = true;
    final transactions = <Map<String, dynamic>>[];
    try {
      List<dynamic> subRows;
      try {
        subRows = await client
            .from('premium_subscriptions')
            .select(
              'id, user_id, plan_name, plan_code, provider, payment_method, amount, '
              'external_order_id, status, midtrans_status, started_at, expires_at, paid_at, created_at, updated_at',
            )
            .order('created_at', ascending: false);
      } catch (_) {
        subRows = await client
            .from('premium_subscriptions')
            .select(
              'id, user_id, plan_name, provider, external_order_id, status, started_at, expires_at, created_at, updated_at',
            )
            .order('created_at', ascending: false);
      }

      for (final raw in subRows.whereType<Map>()) {
        final tx = Map<String, dynamic>.from(raw);
        final uid = (tx['user_id'] ?? '').toString();
        final matchedUser = userById[uid];
        tx['user_email'] = matchedUser?['email'] ?? '';
        tx['user_name'] = matchedUser?['full_name'] ?? '';
        transactions.add(tx);
      }

      if (!usersRlsReady) {
        txRlsReady = false;
        notes.add(
          'Policy RLS "subs_select_admin" pada premium_subscriptions direkomendasikan diaktifkan agar seluruh transaksi lintas pengguna tampil di panel Admin.',
        );
      }
    } catch (e) {
      txRlsReady = false;
      notes.add('Gagal memuat riwayat transaksi dari Supabase: $e');
    }

    // 3. Fetch Aktivitas Admin dari public.admin_activity_logs (jika tabel sudah disetujui & dibuat)
    bool activityReady = !_activityTableMissingDetected;
    List<Map<String, dynamic>> activities = List.from(_sessionActivities);
    try {
      final logRows = await client
          .from('admin_activity_logs')
          .select(
            'id, admin_id, admin_email, action_type, entity_type, entity_id, entity_name, details, created_at',
          )
          .order('created_at', ascending: false)
          .limit(50);
      _activityTableMissingDetected = false;
      activityReady = true;
      activities = (logRows as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } on PostgrestException catch (e) {
      if (e.code == '42P01' || e.message.contains('admin_activity_logs')) {
        _activityTableMissingDetected = true;
        activityReady = false;
        notes.add(
          'Tabel audit "public.admin_activity_logs" belum dibuat di Supabase. Aktivitas tercatat pada sesi aktif dan siap disimpan permanen setelah migrasi disetujui.',
        );
      }
    } catch (_) {}

    if (_storageBucketMissingDetected) {
      notes.add(
        'Bucket Supabase Storage "${AdminCatalogConstants.catalogImagesBucket}" belum dibuat atau policy upload Admin belum aktif.',
      );
    }

    return AdminDashboardSnapshot(
      products: products,
      users: users,
      transactions: transactions,
      activities: activities,
      usersAdminRlsReady: usersRlsReady,
      transactionsAdminRlsReady: txRlsReady,
      activityTableReady: activityReady,
      storageBucketReady: !_storageBucketMissingDetected,
      configurationNotes: notes,
    );
  }

  Map<String, dynamic> _enrichProfileRow(Map<String, dynamic> row) {
    final isPremFlag = row['is_premium'] == true;
    final rawExp = (row['premium_expires_at'] ?? '').toString().trim();
    final isActivePrem = AdminCatalogConstants.isVerifiedActivePremium(
      isPremiumFlag: isPremFlag,
      premiumExpiresAt: rawExp,
    );
    String planKind = 'free';
    if (isActivePrem) {
      planKind = rawExp.isEmpty ? 'lifetime' : 'bulanan';
    } else if (isPremFlag && rawExp.isNotEmpty) {
      planKind = 'expired';
    }
    return {
      ...row,
      'isActivePremium': isActivePrem,
      'premiumPlanKind': planKind,
    };
  }

  @override
  Future<AdminActionResult<Map<String, dynamic>>> createProduct(
    Map<String, dynamic> payload,
  ) async {
    final client = _requireAuthenticatedClient();
    if (client == null) {
      return const AdminActionResult(
        success: false,
        message: 'Operasi admin memerlukan sesi Supabase yang aktif.',
      );
    }
    if (!(await verifyCurrentUserIsAdmin())) {
      return const AdminActionResult(
        success: false,
        message: 'Akses ditolak: akun ini tidak memiliki hak Admin.',
        errorCode: '42501',
      );
    }

    final cleanName = (payload['name'] ?? '').toString().trim();
    final cleanBrand = (payload['brand'] ?? '').toString().trim();
    final cleanCat = (payload['category'] ?? '').toString().trim();
    final price = (payload['price'] as num?)?.toInt() ?? -1;

    if (cleanName.isEmpty || cleanBrand.isEmpty) {
      return const AdminActionResult(
        success: false,
        message: 'Nama produk dan brand wajib diisi.',
      );
    }
    if (!AdminCatalogConstants.officialCategories.contains(cleanCat)) {
      return AdminActionResult(
        success: false,
        message: 'Kategori "$cleanCat" tidak sesuai standar BYOU.',
      );
    }
    if (price < 0) {
      return const AdminActionResult(
        success: false,
        message: 'Harga produk harus berupa angka >= 0.',
      );
    }

    final dbPayload = <String, dynamic>{
      'name': cleanName,
      'brand': cleanBrand,
      'category': cleanCat,
      'product_type': AdminCatalogConstants.productTypeForCategory(cleanCat),
      'description': (payload['description'] ?? '').toString().trim(),
      'price': price,
      'shopee_url': (payload['shopee_url'] ?? '').toString().trim(),
      'tokopedia_url': (payload['tokopedia_url'] ?? '').toString().trim(),
      'image_url': (payload['image_url'] ?? '').toString().trim().isEmpty
          ? null
          : (payload['image_url'] ?? '').toString().trim(),
      'is_active': payload['is_active'] != false,
    };

    try {
      final inserted = await client
          .from('products')
          .insert(dbPayload)
          .select(_adminProductSelect)
          .maybeSingle();
      if (inserted == null) {
        return const AdminActionResult(
          success: false,
          message: 'Akses ditolak oleh kebijakan keamanan server (RLS).',
          errorCode: '42501',
        );
      }
      final normalized =
          _normalizeAdminProductRow(Map<String, dynamic>.from(inserted));
      await _recordActivity(
        actionType: 'create_product',
        entityType: 'product',
        entityId: normalized['id']?.toString(),
        entityName: '$cleanBrand — $cleanName',
        details: 'Menambahkan produk kategori $cleanCat',
      );
      return AdminActionResult(
        success: true,
        message: 'Produk "$cleanName" berhasil ditambahkan.',
        data: normalized,
      );
    } on PostgrestException catch (e) {
      return AdminActionResult(
        success: false,
        errorCode: e.code,
        message: e.code == '42501'
            ? 'Akses ditolak: hanya akun Admin yang dapat menambah produk.'
            : 'Gagal menambah produk: ${e.message}',
      );
    } catch (e) {
      return AdminActionResult(
        success: false,
        message: 'Gagal menambah produk ke server: $e',
      );
    }
  }

  @override
  Future<AdminActionResult<Map<String, dynamic>>> updateProduct(
    String productId,
    Map<String, dynamic> updates, {
    String? previousImageUrl,
  }) async {
    final client = _requireAuthenticatedClient();
    final cleanId = productId.trim();
    if (client == null || cleanId.isEmpty) {
      return const AdminActionResult(
        success: false,
        message: 'Sesi Admin atau ID produk tidak valid.',
      );
    }
    if (!(await verifyCurrentUserIsAdmin())) {
      return const AdminActionResult(
        success: false,
        message: 'Akses ditolak: akun ini tidak memiliki hak Admin.',
        errorCode: '42501',
      );
    }

    final dbUpdates = <String, dynamic>{};
    if (updates.containsKey('name')) {
      final n = (updates['name'] ?? '').toString().trim();
      if (n.isEmpty) {
        return const AdminActionResult(
          success: false,
          message: 'Nama produk tidak boleh kosong.',
        );
      }
      dbUpdates['name'] = n;
    }
    if (updates.containsKey('brand')) {
      final b = (updates['brand'] ?? '').toString().trim();
      if (b.isEmpty) {
        return const AdminActionResult(
          success: false,
          message: 'Brand tidak boleh kosong.',
        );
      }
      dbUpdates['brand'] = b;
    }
    if (updates.containsKey('category')) {
      final cat = (updates['category'] ?? '').toString().trim();
      if (!AdminCatalogConstants.officialCategories.contains(cat)) {
        return AdminActionResult(
          success: false,
          message: 'Kategori "$cat" tidak sesuai standar BYOU.',
        );
      }
      dbUpdates['category'] = cat;
      dbUpdates['product_type'] =
          AdminCatalogConstants.productTypeForCategory(cat);
    }
    if (updates.containsKey('description')) {
      dbUpdates['description'] =
          (updates['description'] ?? '').toString().trim();
    }
    if (updates.containsKey('price')) {
      final p = (updates['price'] as num?)?.toInt() ?? -1;
      if (p < 0) {
        return const AdminActionResult(
          success: false,
          message: 'Harga produk harus >= 0.',
        );
      }
      dbUpdates['price'] = p;
    }
    if (updates.containsKey('shopee_url')) {
      dbUpdates['shopee_url'] = (updates['shopee_url'] ?? '').toString().trim();
    }
    if (updates.containsKey('tokopedia_url')) {
      dbUpdates['tokopedia_url'] =
          (updates['tokopedia_url'] ?? '').toString().trim();
    }
    if (updates.containsKey('image_url')) {
      final img = (updates['image_url'] ?? '').toString().trim();
      dbUpdates['image_url'] = img.isEmpty ? null : img;
    }
    if (updates.containsKey('is_active')) {
      dbUpdates['is_active'] = updates['is_active'] == true;
    }

    try {
      final updated = await client
          .from('products')
          .update(dbUpdates)
          .eq('id', cleanId)
          .select(_adminProductSelect)
          .maybeSingle();
      if (updated == null) {
        return const AdminActionResult(
          success: false,
          message: 'Gagal memperbarui produk: akses ditolak atau produk tidak ditemukan.',
          errorCode: '42501',
        );
      }

      final newImg = (updated['image_url'] ?? '').toString().trim();
      if (previousImageUrl != null &&
          previousImageUrl.trim().isNotEmpty &&
          previousImageUrl.trim() != newImg) {
        await _cleanupCatalogObjectIfUnreferenced(client, previousImageUrl);
      }

      final normalized =
          _normalizeAdminProductRow(Map<String, dynamic>.from(updated));
      await _recordActivity(
        actionType: 'update_product',
        entityType: 'product',
        entityId: cleanId,
        entityName: '${normalized['brand']} — ${normalized['name']}',
        details: 'Memperbarui informasi produk',
      );
      return AdminActionResult(
        success: true,
        message: 'Produk "${normalized['name']}" berhasil diperbarui.',
        data: normalized,
      );
    } on PostgrestException catch (e) {
      return AdminActionResult(
        success: false,
        errorCode: e.code,
        message: e.code == '42501'
            ? 'Akses ditolak: hanya akun Admin yang dapat mengubah produk.'
            : 'Gagal memperbarui produk: ${e.message}',
      );
    } catch (e) {
      return AdminActionResult(
        success: false,
        message: 'Gagal memperbarui produk di server: $e',
      );
    }
  }

  @override
  Future<AdminActionResult<void>> deleteProduct(String productId) async {
    final client = _requireAuthenticatedClient();
    final cleanId = productId.trim();
    if (client == null || cleanId.isEmpty) {
      return const AdminActionResult(
        success: false,
        message: 'Sesi Admin atau ID produk tidak valid.',
      );
    }
    if (!(await verifyCurrentUserIsAdmin())) {
      return const AdminActionResult(
        success: false,
        message: 'Akses ditolak: akun ini tidak memiliki hak Admin.',
        errorCode: '42501',
      );
    }

    try {
      // Ambil daftar URL gambar milik produk & shade sebelum dihapus untuk pembersihan Storage aman
      final existing = await client
          .from('products')
          .select('id, name, brand, image_url, shades(shade_image_url)')
          .eq('id', cleanId)
          .maybeSingle();

      final deleted = await client
          .from('products')
          .delete()
          .eq('id', cleanId)
          .select('id')
          .maybeSingle();

      if (deleted == null) {
        return const AdminActionResult(
          success: false,
          message:
              'Produk gagal dihapus (akses ditolak oleh RLS atau produk sudah tidak ada).',
          errorCode: '42501',
        );
      }

      if (existing != null) {
        final candidateUrls = <String>[];
        final pImg = (existing['image_url'] ?? '').toString().trim();
        if (pImg.isNotEmpty) candidateUrls.add(pImg);
        final shList = (existing['shades'] as List? ?? const []).whereType<Map>();
        for (final s in shList) {
          final sImg = (s['shade_image_url'] ?? '').toString().trim();
          if (sImg.isNotEmpty) candidateUrls.add(sImg);
        }
        for (final url in candidateUrls.toSet()) {
          await _cleanupCatalogObjectIfUnreferenced(client, url);
        }
      }

      final label = existing != null
          ? '${existing['brand'] ?? ''} — ${existing['name'] ?? cleanId}'
          : cleanId;
      await _recordActivity(
        actionType: 'delete_product',
        entityType: 'product',
        entityId: cleanId,
        entityName: label,
        details: 'Menghapus produk beserta shade terkait',
      );
      return const AdminActionResult(
        success: true,
        message: 'Produk beserta seluruh shade terkait berhasil dihapus.',
      );
    } on PostgrestException catch (e) {
      return AdminActionResult(
        success: false,
        errorCode: e.code,
        message: e.code == '42501'
            ? 'Akses ditolak: hanya akun Admin yang dapat menghapus produk.'
            : 'Gagal menghapus produk: ${e.message}',
      );
    } catch (e) {
      return AdminActionResult(
        success: false,
        message: 'Gagal menghapus produk di server: $e',
      );
    }
  }

  @override
  Future<AdminActionResult<Map<String, dynamic>>> createShade(
    Map<String, dynamic> payload,
  ) async {
    final client = _requireAuthenticatedClient();
    if (client == null) {
      return const AdminActionResult(
        success: false,
        message: 'Operasi admin memerlukan sesi Supabase yang aktif.',
      );
    }
    if (!(await verifyCurrentUserIsAdmin())) {
      return const AdminActionResult(
        success: false,
        message: 'Akses ditolak: akun ini tidak memiliki hak Admin.',
        errorCode: '42501',
      );
    }

    final prodId = (payload['product_id'] ?? '').toString().trim();
    final name = (payload['name'] ?? '').toString().trim();
    final rawHex = (payload['color_hex'] ?? '').toString().trim();
    if (prodId.isEmpty || name.isEmpty) {
      return const AdminActionResult(
        success: false,
        message: 'ID produk dan nama shade wajib diisi.',
      );
    }
    final normalizedHex =
        rawHex.startsWith('#') ? rawHex.toUpperCase() : '#${rawHex.toUpperCase()}';
    if (!AdminCatalogConstants.isValidHexColor(normalizedHex)) {
      return const AdminActionResult(
        success: false,
        message: 'Kode warna shade harus berformat #RRGGBB (contoh: #C77977).',
      );
    }

    final shadeImg = (payload['shade_image_url'] ?? '').toString().trim();
    final dbPayload = <String, dynamic>{
      'product_id': prodId,
      'name': name,
      'color_hex': normalizedHex,
      'skin_tone': (payload['skin_tone'] ?? '').toString().trim(),
      'undertone': (payload['undertone'] ?? '').toString().trim(),
      'personal_color': (payload['personal_color'] ?? '').toString().trim(),
      'shade_image_url': shadeImg.isEmpty ? null : shadeImg,
      'sort_order': (payload['sort_order'] as num?)?.toInt() ?? 0,
    };

    try {
      final inserted = await client
          .from('shades')
          .insert(dbPayload)
          .select()
          .maybeSingle();
      if (inserted == null) {
        return const AdminActionResult(
          success: false,
          message: 'Akses ditolak oleh RLS saat menambah shade.',
          errorCode: '42501',
        );
      }
      final row = Map<String, dynamic>.from(inserted);
      await _recordActivity(
        actionType: 'create_shade',
        entityType: 'shade',
        entityId: row['id']?.toString(),
        entityName: name,
        details:
            'Matching: ST=[${dbPayload['skin_tone']}] UT=[${dbPayload['undertone']}] PC=[${dbPayload['personal_color']}]',
      );
      return AdminActionResult(
        success: true,
        message: 'Shade "$name" berhasil ditambahkan.',
        data: row,
      );
    } on PostgrestException catch (e) {
      final friendly = e.code == '23505'
          ? 'Nama shade "$name" sudah terdaftar pada produk ini.'
          : (e.code == '42501'
              ? 'Akses ditolak: hanya akun Admin yang dapat menambah shade.'
              : 'Gagal menambah shade: ${e.message}');
      return AdminActionResult(
        success: false,
        errorCode: e.code,
        message: friendly,
      );
    } catch (e) {
      return AdminActionResult(
        success: false,
        message: 'Gagal menambah shade ke server: $e',
      );
    }
  }

  @override
  Future<AdminActionResult<Map<String, dynamic>>> updateShade(
    String shadeId,
    Map<String, dynamic> updates, {
    String? previousImageUrl,
  }) async {
    final client = _requireAuthenticatedClient();
    final cleanId = shadeId.trim();
    if (client == null || cleanId.isEmpty) {
      return const AdminActionResult(
        success: false,
        message: 'Sesi Admin atau ID shade tidak valid.',
      );
    }
    if (!(await verifyCurrentUserIsAdmin())) {
      return const AdminActionResult(
        success: false,
        message: 'Akses ditolak: akun ini tidak memiliki hak Admin.',
        errorCode: '42501',
      );
    }

    final dbUpdates = <String, dynamic>{};
    if (updates.containsKey('name')) {
      final n = (updates['name'] ?? '').toString().trim();
      if (n.isEmpty) {
        return const AdminActionResult(
          success: false,
          message: 'Nama shade tidak boleh kosong.',
        );
      }
      dbUpdates['name'] = n;
    }
    if (updates.containsKey('color_hex')) {
      final rawHex = (updates['color_hex'] ?? '').toString().trim();
      final normHex =
          rawHex.startsWith('#') ? rawHex.toUpperCase() : '#${rawHex.toUpperCase()}';
      if (!AdminCatalogConstants.isValidHexColor(normHex)) {
        return const AdminActionResult(
          success: false,
          message: 'Kode warna shade harus berformat #RRGGBB.',
        );
      }
      dbUpdates['color_hex'] = normHex;
    }
    if (updates.containsKey('skin_tone')) {
      dbUpdates['skin_tone'] = (updates['skin_tone'] ?? '').toString().trim();
    }
    if (updates.containsKey('undertone')) {
      dbUpdates['undertone'] = (updates['undertone'] ?? '').toString().trim();
    }
    if (updates.containsKey('personal_color')) {
      dbUpdates['personal_color'] =
          (updates['personal_color'] ?? '').toString().trim();
    }
    if (updates.containsKey('shade_image_url')) {
      final img = (updates['shade_image_url'] ?? '').toString().trim();
      dbUpdates['shade_image_url'] = img.isEmpty ? null : img;
    }
    if (updates.containsKey('sort_order')) {
      dbUpdates['sort_order'] = (updates['sort_order'] as num?)?.toInt() ?? 0;
    }

    try {
      final updated = await client
          .from('shades')
          .update(dbUpdates)
          .eq('id', cleanId)
          .select()
          .maybeSingle();
      if (updated == null) {
        return const AdminActionResult(
          success: false,
          message: 'Gagal memperbarui shade: akses ditolak atau shade tidak ditemukan.',
          errorCode: '42501',
        );
      }

      final newImg = (updated['shade_image_url'] ?? '').toString().trim();
      if (previousImageUrl != null &&
          previousImageUrl.trim().isNotEmpty &&
          previousImageUrl.trim() != newImg) {
        await _cleanupCatalogObjectIfUnreferenced(client, previousImageUrl);
      }

      final row = Map<String, dynamic>.from(updated);
      await _recordActivity(
        actionType: 'update_shade',
        entityType: 'shade',
        entityId: cleanId,
        entityName: (row['name'] ?? cleanId).toString(),
        details: 'Memperbarui data & personal color matching shade',
      );
      return AdminActionResult(
        success: true,
        message: 'Shade "${row['name']}" berhasil diperbarui.',
        data: row,
      );
    } on PostgrestException catch (e) {
      final friendly = e.code == '23505'
          ? 'Nama shade sudah digunakan pada produk yang sama.'
          : (e.code == '42501'
              ? 'Akses ditolak: hanya akun Admin yang dapat mengubah shade.'
              : 'Gagal memperbarui shade: ${e.message}');
      return AdminActionResult(
        success: false,
        errorCode: e.code,
        message: friendly,
      );
    } catch (e) {
      return AdminActionResult(
        success: false,
        message: 'Gagal memperbarui shade di server: $e',
      );
    }
  }

  @override
  Future<AdminActionResult<void>> deleteShade(String shadeId) async {
    final client = _requireAuthenticatedClient();
    final cleanId = shadeId.trim();
    if (client == null || cleanId.isEmpty) {
      return const AdminActionResult(
        success: false,
        message: 'Sesi Admin atau ID shade tidak valid.',
      );
    }
    if (!(await verifyCurrentUserIsAdmin())) {
      return const AdminActionResult(
        success: false,
        message: 'Akses ditolak: akun ini tidak memiliki hak Admin.',
        errorCode: '42501',
      );
    }

    try {
      final existing = await client
          .from('shades')
          .select('id, name, shade_image_url')
          .eq('id', cleanId)
          .maybeSingle();

      final deleted = await client
          .from('shades')
          .delete()
          .eq('id', cleanId)
          .select('id')
          .maybeSingle();
      if (deleted == null) {
        return const AdminActionResult(
          success: false,
          message: 'Shade gagal dihapus (akses ditolak atau sudah tidak ada).',
          errorCode: '42501',
        );
      }

      final oldImg = (existing?['shade_image_url'] ?? '').toString().trim();
      if (oldImg.isNotEmpty) {
        await _cleanupCatalogObjectIfUnreferenced(client, oldImg);
      }

      await _recordActivity(
        actionType: 'delete_shade',
        entityType: 'shade',
        entityId: cleanId,
        entityName: (existing?['name'] ?? cleanId).toString(),
        details: 'Menghapus shade produk',
      );
      return const AdminActionResult(
        success: true,
        message: 'Shade berhasil dihapus.',
      );
    } on PostgrestException catch (e) {
      return AdminActionResult(
        success: false,
        errorCode: e.code,
        message: e.code == '42501'
            ? 'Akses ditolak: hanya akun Admin yang dapat menghapus shade.'
            : 'Gagal menghapus shade: ${e.message}',
      );
    } catch (e) {
      return AdminActionResult(
        success: false,
        message: 'Gagal menghapus shade di server: $e',
      );
    }
  }

  @override
  Future<AdminActionResult<String>> uploadCatalogPhoto({
    required Uint8List bytes,
    required String folder,
    required String entityKey,
    String? fileName,
    String? previousUrl,
  }) async {
    final validation = AdminCatalogConstants.validateCatalogPhotoBytes(
      bytes,
      fileName: fileName,
    );
    if (!validation.isValid) {
      return AdminActionResult(
        success: false,
        message: validation.errorMessage ?? 'File gambar tidak valid.',
      );
    }

    final client = _requireAuthenticatedClient();
    if (client == null) {
      return const AdminActionResult(
        success: false,
        message: 'Sesi login Supabase tidak aktif. Masuk kembali sebagai Admin.',
      );
    }
    if (!(await verifyCurrentUserIsAdmin())) {
      return const AdminActionResult(
        success: false,
        message: 'Akses ditolak: hanya Admin yang dapat mengunggah foto katalog.',
        errorCode: '42501',
      );
    }

    final safeFolder = folder
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9/_-]'), '')
        .replaceAll(RegExp(r'^/+|/+$'), '');
    final safeKey = entityKey
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_-]'), '_');
    final ts = DateTime.now().millisecondsSinceEpoch;
    final objectPath =
        '${safeFolder.isEmpty ? 'catalog' : safeFolder}/${safeKey.isEmpty ? 'img' : safeKey}_$ts.${validation.extension}';

    try {
      await client.storage
          .from(AdminCatalogConstants.catalogImagesBucket)
          .uploadBinary(
            objectPath,
            bytes,
            fileOptions: FileOptions(
              contentType: validation.contentType,
              upsert: false,
            ),
          );
      _storageBucketMissingDetected = false;
      final publicUrl = client.storage
          .from(AdminCatalogConstants.catalogImagesBucket)
          .getPublicUrl(objectPath);

      await _recordActivity(
        actionType: 'upload_photo',
        entityType: safeFolder.contains('shade') ? 'shade_photo' : 'product_photo',
        entityId: objectPath,
        entityName: fileName ?? objectPath,
        details:
            'Mengunggah foto ke ${AdminCatalogConstants.catalogImagesBucket}/$objectPath',
      );

      return AdminActionResult(
        success: true,
        message: 'Foto berhasil diunggah ke Supabase Storage.',
        data: publicUrl,
      );
    } on StorageException catch (e) {
      final lower = e.message.toLowerCase();
      if (lower.contains('bucket not found') ||
          e.statusCode == '404' ||
          lower.contains('not found')) {
        _storageBucketMissingDetected = true;
        return const AdminActionResult(
          success: false,
          errorCode: 'bucket_not_found',
          message:
              'Bucket Supabase Storage "catalog-images" belum tersedia di project Supabase. '
              'Lihat menu Pengaturan Admin untuk skrip penyiapan bucket & policy upload Admin.',
        );
      }
      if (lower.contains('row-level security') ||
          e.statusCode == '403' ||
          lower.contains('unauthorized')) {
        return const AdminActionResult(
          success: false,
          errorCode: '42501',
          message:
              'Upload ditolak oleh Storage RLS policy. Pastikan akun memiliki role "admin" dan policy bucket "catalog-images" sudah diaktifkan.',
        );
      }
      return AdminActionResult(
        success: false,
        errorCode: e.statusCode,
        message: 'Gagal mengunggah foto ke Supabase Storage: ${e.message}',
      );
    } catch (e) {
      return AdminActionResult(
        success: false,
        message: 'Gagal mengunggah foto katalog: $e',
      );
    }
  }

  /// Menghapus file lama di bucket `catalog-images` hanya jika:
  /// 1. URL berasal dari bucket `catalog-images` milik project Supabase ini (bukan URL eksternal).
  /// 2. Tidak ada lagi baris `products.image_url` maupun `shades.shade_image_url` yang memakai URL tersebut.
  Future<void> _cleanupCatalogObjectIfUnreferenced(
    SupabaseClient client,
    String rawUrl,
  ) async {
    final objectPath = AdminCatalogConstants.extractCatalogStorageObjectPath(
      rawUrl,
      supabaseBaseUrl: SupabaseConfig.url,
    );
    if (objectPath == null || objectPath.isEmpty) return;

    try {
      final cleanUrl = rawUrl.trim();
      final prodRefs = await client
          .from('products')
          .select('id')
          .eq('image_url', cleanUrl)
          .limit(1);
      if ((prodRefs as List).isNotEmpty) return;

      final shadeRefs = await client
          .from('shades')
          .select('id')
          .eq('shade_image_url', cleanUrl)
          .limit(1);
      if ((shadeRefs as List).isNotEmpty) return;

      await client.storage
          .from(AdminCatalogConstants.catalogImagesBucket)
          .remove([objectPath]);
      debugPrint(
        '[AdminDataService] Orphan catalog photo dibersihkan: ${AdminCatalogConstants.catalogImagesBucket}/$objectPath',
      );
    } catch (e) {
      debugPrint(
        '[AdminDataService] Peringatan gagal membersihkan foto lama ($objectPath): $e',
      );
    }
  }

  Future<void> _recordActivity({
    required String actionType,
    required String entityType,
    String? entityId,
    required String entityName,
    String details = '',
  }) async {
    final client = SupabaseConfig.clientOrNull;
    final user = client?.auth.currentUser;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final adminEmail = (user?.email ?? '').trim().toLowerCase();

    final localEntry = <String, dynamic>{
      'id': 'local_${DateTime.now().microsecondsSinceEpoch}',
      'admin_id': user?.id ?? '',
      'admin_email': adminEmail,
      'action_type': actionType,
      'entity_type': entityType,
      'entity_id': entityId ?? '',
      'entity_name': entityName,
      'details': details,
      'created_at': nowIso,
    };
    _sessionActivities.insert(0, localEntry);
    if (_sessionActivities.length > 50) {
      _sessionActivities.removeLast();
    }

    if (client == null || user == null || _activityTableMissingDetected) return;

    try {
      await client.from('admin_activity_logs').insert({
        'admin_id': user.id,
        'admin_email': adminEmail,
        'action_type': actionType,
        'entity_type': entityType,
        if (entityId != null && entityId.isNotEmpty) 'entity_id': entityId,
        'entity_name': entityName,
        'details': details,
      });
    } on PostgrestException catch (e) {
      if (e.code == '42P01' || e.message.contains('admin_activity_logs')) {
        _activityTableMissingDetected = true;
      }
    } catch (_) {}
  }
}
