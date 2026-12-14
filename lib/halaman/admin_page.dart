import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../main.dart';
import '../services/admin_catalog_constants.dart';
import '../services/admin_data_service.dart';
import '../services/payment_status_helper.dart';
import '../services/product_matching_helper.dart';

enum AdminMenuSection {
  dashboard,
  katalog,
  pengguna,
  premium,
  transaksi,
  aktivitas,
  pengaturan,
}

/// Hasil pemilihan foto dari perangkat untuk keperluan upload katalog Admin.
class PickedCatalogImage {
  final Uint8List bytes;
  final String fileName;

  const PickedCatalogImage({
    required this.bytes,
    required this.fileName,
  });
}

class AdminPage extends StatefulWidget {
  final String? adminName;
  final String? adminEmail;
  final VoidCallback onExitAdmin;
  final VoidCallback? onCatalogChanged;

  /// Hook opsional untuk pengujian widget upload foto tanpa platform channel kamera/galeri.
  final Future<PickedCatalogImage?> Function()? debugPickImage;

  const AdminPage({
    super.key,
    this.adminName,
    this.adminEmail,
    required this.onExitAdmin,
    this.onCatalogChanged,
    this.debugPickImage,
  });

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  bool _isCheckingRole = true;
  bool _isAuthorizedAdmin = false;
  bool _isLoadingData = false;
  String? _loadError;

  AdminMenuSection _activeSection = AdminMenuSection.dashboard;

  // Sub-tab menu Katalog: 0 = Produk, 1 = Shade
  int _catalogSubTab = 0;

  // Produk yang sedang dibuka dalam tampilan Detail Produk & Manajemen Shade
  String? _focusedProductId;

  AdminDashboardSnapshot _snapshot = const AdminDashboardSnapshot(
    products: [],
    users: [],
    transactions: [],
    activities: [],
  );

  // Filter Katalog Produk
  String _productSearchQuery = '';
  String _selectedCategoryFilter = 'Semua';
  String _selectedBrandFilter = 'Semua';
  String _selectedProductStatusFilter = 'Semua'; // Semua | Aktif | Nonaktif

  // Filter Katalog Shade
  String _shadeSearchQuery = '';
  bool _onlyMissingShadePhoto = false;

  // Filter Pengguna
  String _userSearchQuery = '';
  String _userRoleFilter = 'Semua'; // Semua | admin | user
  String _userPremiumFilter = 'Semua'; // Semua | premium | free

  // Filter Transaksi
  String _txSearchQuery = '';
  String _txStatusFilter = 'Semua';

  final TextEditingController _productSearchCtrl = TextEditingController();
  final TextEditingController _shadeSearchCtrl = TextEditingController();
  final TextEditingController _userSearchCtrl = TextEditingController();
  final TextEditingController _txSearchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initializeAdminSession();
  }

  @override
  void dispose() {
    _productSearchCtrl.dispose();
    _shadeSearchCtrl.dispose();
    _userSearchCtrl.dispose();
    _txSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _initializeAdminSession() async {
    setState(() {
      _isCheckingRole = true;
      _loadError = null;
    });
    final allowed = await AdminDataService.gateway.verifyCurrentUserIsAdmin();
    if (!mounted) return;
    if (!allowed) {
      setState(() {
        _isCheckingRole = false;
        _isAuthorizedAdmin = false;
      });
      return;
    }
    setState(() {
      _isCheckingRole = false;
      _isAuthorizedAdmin = true;
    });
    await _refreshSnapshot();
  }

  Future<void> _refreshSnapshot() async {
    if (!mounted) return;
    setState(() {
      _isLoadingData = true;
      _loadError = null;
    });
    try {
      final snap = await AdminDataService.gateway.fetchDashboardSnapshot();
      if (!mounted) return;
      setState(() {
        _snapshot = snap;
        _isLoadingData = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingData = false;
        _loadError = 'Gagal memuat data Admin dari Supabase: $e';
      });
    }
  }

  void _showFeedback(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor:
            isError ? const Color(0xFF9E3A3A) : CocokinColors.textDark,
        content: Text(
          message,
          style: const TextStyle(fontSize: 12, color: Colors.white),
        ),
        duration: Duration(seconds: isError ? 4 : 2),
      ),
    );
  }

  String _formatRupiah(int amount) {
    final str = amount.abs().toString();
    final buf = StringBuffer();
    int c = 0;
    for (int i = str.length - 1; i >= 0; i--) {
      buf.write(str[i]);
      c++;
      if (c % 3 == 0 && i > 0) buf.write('.');
    }
    final formatted = buf.toString().split('').reversed.join();
    return amount < 0 ? '-Rp$formatted' : 'Rp$formatted';
  }

  String _formatShortDate(dynamic rawIso) {
    final s = (rawIso ?? '').toString().trim();
    if (s.isEmpty) return '-';
    final dt = DateTime.tryParse(s)?.toLocal();
    if (dt == null) return s;
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}, $hh:$mm';
  }

  Future<PickedCatalogImage?> _pickPhotoFromDevice() async {
    if (widget.debugPickImage != null) {
      return widget.debugPickImage!();
    }
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: CocokinColors.bgMain,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Unggah Foto dari Perangkat',
              style: TextStyle(
                fontFamily: 'Georgia',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: CocokinColors.textDark,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Format didukung: JPG, PNG, WEBP (maksimal 5 MB).',
              style: TextStyle(fontSize: 11.5, color: CocokinColors.textMuted),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.photo_library_outlined,
                color: CocokinColors.primaryMauve,
              ),
              title: const Text(
                'Pilih dari Galeri / Penyimpanan',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: CocokinColors.textDark,
                ),
              ),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            if (!kIsWeb)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.camera_alt_outlined,
                  color: CocokinColors.primaryMauve,
                ),
                title: const Text(
                  'Ambil dengan Kamera',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: CocokinColors.textDark,
                  ),
                ),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
          ],
        ),
      ),
    );
    if (source == null) return null;

    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: source,
      maxWidth: 1400,
      maxHeight: 1400,
      imageQuality: 90,
    );
    if (picked == null) return null;
    final bytes = await picked.readAsBytes();
    return PickedCatalogImage(bytes: bytes, fileName: picked.name);
  }

  Map<String, dynamic>? get _focusedProduct {
    final id = _focusedProductId;
    if (id == null || id.isEmpty) return null;
    for (final p in _snapshot.products) {
      if ((p['id'] ?? '').toString() == id) return p;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (_isCheckingRole) {
      return _buildCardContainer(
        child: const Padding(
          padding: EdgeInsets.symmetric(vertical: 36),
          child: Column(
            children: [
              CircularProgressIndicator(
                color: CocokinColors.primaryMauve,
                strokeWidth: 2.5,
              ),
              SizedBox(height: 14),
              Text(
                'Memverifikasi otorisasi Admin ke server Supabase...',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: CocokinColors.textBody),
              ),
            ],
          ),
        ),
      );
    }

    if (!_isAuthorizedAdmin) {
      return _buildUnauthorizedView();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildAdminHeaderBanner(),
        const SizedBox(height: 14),
        _buildMenuNavigationPills(),
        const SizedBox(height: 16),
        if (_loadError != null) ...[
          _buildErrorBanner(_loadError!),
          const SizedBox(height: 12),
        ],
        _buildActiveMenuBody(),
      ],
    );
  }

  Widget _buildUnauthorizedView() {
    return _buildCardContainer(
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: CocokinColors.bgSoftPink,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.gpp_bad_outlined,
              color: Color(0xFF9E3A3A),
              size: 26,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Akses Ditolak',
            style: TextStyle(
              fontFamily: 'Georgia',
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: CocokinColors.textDark,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Halaman ini khusus untuk akun dengan role Admin yang telah diverifikasi oleh server BYOU.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: CocokinColors.textBody,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: widget.onExitAdmin,
              style: ElevatedButton.styleFrom(
                backgroundColor: CocokinColors.primaryMauve,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Kembali ke Aplikasi BYOU',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdminHeaderBanner() {
    final displayName = (widget.adminName ?? '').trim().isNotEmpty
        ? widget.adminName!.trim()
        : 'Administrator';
    final displayEmail = (widget.adminEmail ?? '').trim();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: CocokinColors.borderCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: CocokinColors.bgSoftPink,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.admin_panel_settings_outlined,
                  color: CocokinColors.primaryMauve,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Flexible(
                          child: Text(
                            'BYOU Admin Panel',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Georgia',
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: CocokinColors.textDark,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: CocokinColors.primaryMauve,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: const Text(
                            'ADMIN',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      displayEmail.isNotEmpty
                          ? '$displayName • $displayEmail'
                          : displayName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: CocokinColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Muat ulang data Supabase',
                onPressed: _isLoadingData ? null : _refreshSnapshot,
                icon: _isLoadingData
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: CocokinColors.primaryMauve,
                        ),
                      )
                    : const Icon(
                        Icons.refresh_rounded,
                        color: CocokinColors.primaryMauve,
                        size: 20,
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMenuNavigationPills() {
    const items = <(AdminMenuSection, IconData, String)>[
      (AdminMenuSection.dashboard, Icons.dashboard_outlined, 'Dashboard'),
      (AdminMenuSection.katalog, Icons.inventory_2_outlined, 'Katalog'),
      (AdminMenuSection.pengguna, Icons.people_outline_rounded, 'Pengguna'),
      (AdminMenuSection.premium, Icons.workspace_premium_outlined, 'Premium'),
      (AdminMenuSection.transaksi, Icons.receipt_long_outlined, 'Transaksi'),
      (
        AdminMenuSection.aktivitas,
        Icons.history_edu_outlined,
        'Aktivitas Admin'
      ),
      (AdminMenuSection.pengaturan, Icons.settings_outlined, 'Pengaturan'),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: items.map((entry) {
          final active = _activeSection == entry.$1;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(99),
              onTap: () {
                setState(() {
                  _activeSection = entry.$1;
                });
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: active ? CocokinColors.primaryMauve : Colors.white,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: active
                        ? CocokinColors.primaryMauve
                        : CocokinColors.borderCard,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      entry.$2,
                      size: 15,
                      color: active ? Colors.white : CocokinColors.textBody,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      entry.$3,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        color: active ? Colors.white : CocokinColors.textDark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildActiveMenuBody() {
    switch (_activeSection) {
      case AdminMenuSection.dashboard:
        return _buildDashboardSection();
      case AdminMenuSection.katalog:
        return _buildCatalogSection();
      case AdminMenuSection.pengguna:
        return _buildUsersSection();
      case AdminMenuSection.premium:
        return _buildPremiumSection();
      case AdminMenuSection.transaksi:
        return _buildTransactionsSection();
      case AdminMenuSection.aktivitas:
        return _buildActivitiesSection();
      case AdminMenuSection.pengaturan:
        return _buildSettingsSection();
    }
  }

  // ===========================================================================
  // 1. MENU DASHBOARD
  // ===========================================================================
  Widget _buildDashboardSection() {
    final missingProd = _snapshot.productsWithoutImage;
    final missingShades = _snapshot.shadesWithoutImage;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_snapshot.configurationNotes.isNotEmpty) ...[
          _buildInfoNoticeCard(
            title: 'Catatan Konfigurasi Supabase',
            lines: _snapshot.configurationNotes,
          ),
          const SizedBox(height: 14),
        ],
        const Text(
          'Ringkasan Real-Time Supabase',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final cols = constraints.maxWidth >= 600 ? 4 : 2;
            const spacing = 10.0;
            final itemWidth =
                (constraints.maxWidth - (spacing * (cols - 1))) / cols;

            final stats = <(String, String, String, IconData)>[
              (
                'Total Pengguna',
                '${_snapshot.totalUsers}',
                'Terdaftar di profil',
                Icons.people_alt_outlined,
              ),
              (
                'Premium Aktif',
                '${_snapshot.activePremiumUsers}',
                'Terverifikasi backend',
                Icons.verified_outlined,
              ),
              (
                'Premium Lifetime',
                '${_snapshot.lifetimePremiumUsers}',
                'Tanpa batas waktu',
                Icons.all_inclusive_rounded,
              ),
              (
                'Premium Bulanan',
                '${_snapshot.monthlyPremiumUsers}',
                'Masa aktif berjalan',
                Icons.calendar_month_outlined,
              ),
              (
                'Total Produk',
                '${_snapshot.totalProducts}',
                '${_snapshot.activeProductsCount} aktif',
                Icons.inventory_2_outlined,
              ),
              (
                'Total Shade',
                '${_snapshot.totalShades}',
                'Terhubung ke produk',
                Icons.palette_outlined,
              ),
              (
                'Transaksi Sukses',
                '${_snapshot.successfulTransactions}',
                'Pembayaran terverifikasi',
                Icons.check_circle_outline_rounded,
              ),
              (
                'Transaksi Menunggu',
                '${_snapshot.pendingTransactions}',
                'Menunggu pembayaran',
                Icons.schedule_rounded,
              ),
            ];

            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: stats.map((st) {
                return SizedBox(
                  width: itemWidth,
                  child: Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: CocokinColors.borderLight),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                st.$1,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: CocokinColors.textMuted,
                                ),
                              ),
                            ),
                            Icon(
                              st.$4,
                              size: 16,
                              color: CocokinColors.primaryMauve,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          st.$2,
                          style: const TextStyle(
                            fontFamily: 'Georgia',
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: CocokinColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          st.$3,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: CocokinColors.textBody,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),

        const SizedBox(height: 18),

        // Kesehatan Foto Katalog (Produk tanpa gambar & Shade tanpa gambar)
        _buildCardContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Kelengkapan Foto Katalog',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: CocokinColors.textDark,
                ),
              ),
              const SizedBox(height: 10),
              _buildMissingMediaRow(
                icon: Icons.image_not_supported_outlined,
                label: 'Produk tanpa foto utama',
                count: missingProd.length,
                examples: missingProd
                    .take(3)
                    .map((p) => (p['name'] ?? '-').toString())
                    .toList(),
                actionLabel: 'Buka Produk',
                onAction: () {
                  setState(() {
                    _activeSection = AdminMenuSection.katalog;
                    _catalogSubTab = 0;
                    _focusedProductId = null;
                  });
                },
              ),
              const Divider(height: 18, color: CocokinColors.borderLight),
              _buildMissingMediaRow(
                icon: Icons.hide_image_outlined,
                label: 'Shade tanpa foto spesifik',
                count: missingShades.length,
                examples: missingShades
                    .take(3)
                    .map(
                      (s) => '${s['product_name']} (${s['name'] ?? '-'})',
                    )
                    .toList(),
                actionLabel: 'Cek Shade',
                onAction: () {
                  setState(() {
                    _activeSection = AdminMenuSection.katalog;
                    _catalogSubTab = 1;
                    _onlyMissingShadePhoto = true;
                    _focusedProductId = null;
                  });
                },
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Produk Terbaru
        _buildCardContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Produk Terbaru',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: CocokinColors.textDark,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _activeSection = AdminMenuSection.katalog;
                        _catalogSubTab = 0;
                      });
                    },
                    child: const Text(
                      'Kelola Katalog',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: CocokinColors.primaryMauve,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              if (_snapshot.recentProducts.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Belum ada data produk di Supabase.',
                    style: TextStyle(
                      fontSize: 12,
                      color: CocokinColors.textMuted,
                    ),
                  ),
                )
              else
                ..._snapshot.recentProducts.map((p) {
                  final shCount = (p['shades'] as List? ?? const []).length;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        _buildSmallNetworkThumb(
                          url: (p['image_url'] ?? '').toString(),
                          fallbackIcon: Icons.shopping_bag_outlined,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (p['name'] ?? '-').toString(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: CocokinColors.textDark,
                                ),
                              ),
                              Text(
                                '${p['brand'] ?? '-'} • ${p['category'] ?? '-'} • $shCount shade',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: CocokinColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _buildStatusBadge(
                          label: p['is_active'] != false ? 'Aktif' : 'Nonaktif',
                          positive: p['is_active'] != false,
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Transaksi Terbaru
        _buildCardContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Transaksi Terbaru',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: CocokinColors.textDark,
                ),
              ),
              const SizedBox(height: 8),
              if (_snapshot.recentTransactions.isEmpty)
                const Text(
                  'Belum ada transaksi yang terbaca.',
                  style: TextStyle(fontSize: 12, color: CocokinColors.textMuted),
                )
              else
                ..._snapshot.recentTransactions.map((tx) {
                  final txStatus =
                      PaymentStatusHelper.resolveTransactionStatus(tx);
                  final amount = (tx['amount'] as num?)?.toInt() ?? 0;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (tx['external_order_id'] ?? tx['id'] ?? '-')
                                    .toString(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: CocokinColors.textDark,
                                ),
                              ),
                              Text(
                                '${(tx['user_email'] ?? '').toString().isNotEmpty ? tx['user_email'] : tx['user_id']} • ${_formatRupiah(amount)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: CocokinColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _buildStatusBadge(
                          label: txStatus.label,
                          positive: txStatus == PaymentTransactionStatus.sukses,
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Aktivitas Admin Terbaru
        _buildCardContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Aktivitas Admin Terbaru',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: CocokinColors.textDark,
                ),
              ),
              const SizedBox(height: 8),
              if (_snapshot.recentActivities.isEmpty)
                const Text(
                  'Belum ada catatan aktivitas pada sesi ini.',
                  style: TextStyle(fontSize: 12, color: CocokinColors.textMuted),
                )
              else
                ..._snapshot.recentActivities.take(4).map(_buildActivityTile),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMissingMediaRow({
    required IconData icon,
    required String label,
    required int count,
    required List<String> examples,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 18,
          color: count == 0
              ? const Color(0xFF2E6B4E)
              : const Color(0xFF9A6728),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$label: $count',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: CocokinColors.textDark,
                ),
              ),
              if (examples.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  'Contoh: ${examples.join(', ')}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: CocokinColors.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
        TextButton(
          onPressed: onAction,
          child: Text(
            actionLabel,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: CocokinColors.primaryMauve,
            ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // 2. MENU KATALOG (TAB PRODUK & TAB SHADE + DETAIL PRODUK / SHADE MANAGER)
  // ===========================================================================
  Widget _buildCatalogSection() {
    final focused = _focusedProduct;
    if (focused != null) {
      return _buildProductDetailAndShadesView(focused);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sub-tab switcher: Produk vs Shade
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: CocokinColors.bgSoftPink,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: CocokinColors.borderCard),
          ),
          child: Row(
            children: [
              Expanded(
                child: _buildSubTabButton(
                  label: 'Produk (${_snapshot.totalProducts})',
                  active: _catalogSubTab == 0,
                  onTap: () => setState(() => _catalogSubTab = 0),
                ),
              ),
              Expanded(
                child: _buildSubTabButton(
                  label: 'Shade (${_snapshot.totalShades})',
                  active: _catalogSubTab == 1,
                  onTap: () => setState(() => _catalogSubTab = 1),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (_catalogSubTab == 0)
          _buildProductsCatalogTab()
        else
          _buildAllShadesCatalogTab(),
      ],
    );
  }

  Widget _buildSubTabButton({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? CocokinColors.textDark : CocokinColors.textBody,
          ),
        ),
      ),
    );
  }

  Widget _buildProductsCatalogTab() {
    final brands = <String>{'Semua'};
    for (final p in _snapshot.products) {
      final b = (p['brand'] ?? '').toString().trim();
      if (b.isNotEmpty) brands.add(b);
    }
    final sortedBrands = [
      'Semua',
      ...(brands.where((b) => b != 'Semua').toList()..sort()),
    ];
    if (!sortedBrands.contains(_selectedBrandFilter)) {
      _selectedBrandFilter = 'Semua';
    }

    final query = _productSearchQuery.trim().toLowerCase();
    final filtered = _snapshot.products.where((p) {
      final name = (p['name'] ?? '').toString().toLowerCase();
      final brand = (p['brand'] ?? '').toString();
      final cat = (p['category'] ?? '').toString();
      final isActive = p['is_active'] != false;

      if (query.isNotEmpty &&
          !name.contains(query) &&
          !brand.toLowerCase().contains(query)) {
        return false;
      }
      if (_selectedCategoryFilter != 'Semua' &&
          cat != _selectedCategoryFilter) {
        return false;
      }
      if (_selectedBrandFilter != 'Semua' && brand != _selectedBrandFilter) {
        return false;
      }
      if (_selectedProductStatusFilter == 'Aktif' && !isActive) return false;
      if (_selectedProductStatusFilter == 'Nonaktif' && isActive) return false;
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Baris Tombol Tambah Produk
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () => _showProductFormDialog(),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text(
              'Tambah Produk Baru',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: CocokinColors.primaryMauve,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Pencarian & Filter Produk
        _buildCardContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _productSearchCtrl,
                onChanged: (v) => setState(() => _productSearchQuery = v),
                style: const TextStyle(fontSize: 12.5),
                decoration: InputDecoration(
                  hintText: 'Cari nama produk atau brand...',
                  hintStyle: const TextStyle(
                    fontSize: 12,
                    color: CocokinColors.textMuted,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 18,
                    color: CocokinColors.textMuted,
                  ),
                  suffixIcon: _productSearchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 16),
                          onPressed: () {
                            _productSearchCtrl.clear();
                            setState(() => _productSearchQuery = '');
                          },
                        )
                      : null,
                  isDense: true,
                  filled: true,
                  fillColor: CocokinColors.bgMain,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Filter Kategori
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    'Semua',
                    ...AdminCatalogConstants.officialCategories,
                  ].map((cat) {
                    final active = _selectedCategoryFilter == cat;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(
                          cat == 'Semua'
                              ? 'Semua Kategori'
                              : AdminCatalogConstants.categoryDisplayLabel(cat),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight:
                                active ? FontWeight.w700 : FontWeight.w500,
                            color:
                                active ? Colors.white : CocokinColors.textDark,
                          ),
                        ),
                        selected: active,
                        selectedColor: CocokinColors.primaryMauve,
                        backgroundColor: CocokinColors.bgMain,
                        showCheckmark: false,
                        onSelected: (_) =>
                            setState(() => _selectedCategoryFilter = cat),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 8),
              // Filter Brand & Status
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedBrandFilter,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Brand',
                        labelStyle: const TextStyle(fontSize: 11),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      items: sortedBrands
                          .map(
                            (b) => DropdownMenuItem(
                              value: b,
                              child: Text(
                                b == 'Semua' ? 'Semua Brand' : b,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedBrandFilter = val);
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedProductStatusFilter,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Status',
                        labelStyle: const TextStyle(fontSize: 11),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      items: const ['Semua', 'Aktif', 'Nonaktif']
                          .map(
                            (s) => DropdownMenuItem(
                              value: s,
                              child: Text(
                                s == 'Semua' ? 'Semua Status' : s,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedProductStatusFilter = val);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),
        Text(
          'Menampilkan ${filtered.length} dari ${_snapshot.totalProducts} produk',
          style: const TextStyle(fontSize: 11.5, color: CocokinColors.textMuted),
        ),
        const SizedBox(height: 8),

        if (filtered.isEmpty)
          _buildEmptyStateCard(
            icon: Icons.inventory_2_outlined,
            title: 'Tidak ada produk yang cocok',
            subtitle:
                'Ubah kata kunci pencarian, filter kategori/brand, atau tambahkan produk baru.',
          )
        else
          ...filtered.map(_buildAdminProductCard),
      ],
    );
  }

  Widget _buildAdminProductCard(Map<String, dynamic> product) {
    final prodId = (product['id'] ?? '').toString();
    final name = (product['name'] ?? '-').toString();
    final brand = (product['brand'] ?? '-').toString();
    final cat = (product['category'] ?? '-').toString();
    final price = (product['price'] as num?)?.toInt() ?? 0;
    final isActive = product['is_active'] != false;
    final imgUrl = (product['image_url'] ?? '').toString().trim();
    final shades = (product['shades'] as List? ?? const []);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _buildCardContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSmallNetworkThumb(
                  url: imgUrl,
                  size: 56,
                  fallbackIcon: Icons.shopping_bag_outlined,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              brand.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: CocokinColors.primaryMauve,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                          _buildStatusBadge(
                            label: isActive ? 'Aktif' : 'Nonaktif',
                            positive: isActive,
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: CocokinColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${AdminCatalogConstants.categoryDisplayLabel(cat)} • ${_formatRupiah(price)} • ${shades.length} shade',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: CocokinColors.textBody,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1, color: CocokinColors.borderLight),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                OutlinedButton.icon(
                  onPressed: () {
                    setState(() {
                      _focusedProductId = prodId;
                    });
                  },
                  icon: const Icon(Icons.palette_outlined, size: 15),
                  label: Text(
                    'Detail & Shade (${shades.length})',
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: CocokinColors.primaryMauve,
                    side: const BorderSide(color: CocokinColors.borderCard),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => _showProductFormDialog(existing: product),
                  icon: const Icon(Icons.edit_outlined, size: 15),
                  label: const Text('Edit', style: TextStyle(fontSize: 11.5)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: CocokinColors.textDark,
                    side: const BorderSide(color: CocokinColors.borderLight),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => _confirmDeleteProduct(product),
                  icon: const Icon(Icons.delete_outline_rounded, size: 15),
                  label: const Text('Hapus', style: TextStyle(fontSize: 11.5)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF9E3A3A),
                    side: const BorderSide(color: Color(0xFFE6B8B8)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAllShadesCatalogTab() {
    final allShades = <Map<String, dynamic>>[];
    for (final p in _snapshot.products) {
      final shades = (p['shades'] as List? ?? const []).whereType<Map>();
      for (final s in shades) {
        allShades.add({
          ...Map<String, dynamic>.from(s),
          '_product': p,
        });
      }
    }

    final q = _shadeSearchQuery.trim().toLowerCase();
    final filtered = allShades.where((s) {
      final prod = s['_product'] as Map<String, dynamic>;
      final sName = (s['name'] ?? '').toString().toLowerCase();
      final pName = (prod['name'] ?? '').toString().toLowerCase();
      final pBrand = (prod['brand'] ?? '').toString().toLowerCase();
      final hasImg = ProductMatchingHelper.isValidHttpImageUrl(
        s['shade_image_url'],
      );
      if (_onlyMissingShadePhoto && hasImg) return false;
      if (q.isNotEmpty &&
          !sName.contains(q) &&
          !pName.contains(q) &&
          !pBrand.contains(q)) {
        return false;
      }
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildCardContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _shadeSearchCtrl,
                onChanged: (v) => setState(() => _shadeSearchQuery = v),
                style: const TextStyle(fontSize: 12.5),
                decoration: InputDecoration(
                  hintText: 'Cari nama shade atau produk induk...',
                  hintStyle: const TextStyle(
                    fontSize: 12,
                    color: CocokinColors.textMuted,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 18,
                    color: CocokinColors.textMuted,
                  ),
                  isDense: true,
                  filled: true,
                  fillColor: CocokinColors.bgMain,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              FilterChip(
                label: const Text(
                  'Hanya tampilkan shade tanpa foto',
                  style: TextStyle(fontSize: 11.5),
                ),
                selected: _onlyMissingShadePhoto,
                selectedColor: CocokinColors.bgSoftPink,
                checkmarkColor: CocokinColors.primaryMauve,
                onSelected: (v) => setState(() => _onlyMissingShadePhoto = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Menampilkan ${filtered.length} dari ${allShades.length} shade',
          style: const TextStyle(fontSize: 11.5, color: CocokinColors.textMuted),
        ),
        const SizedBox(height: 8),
        if (filtered.isEmpty)
          _buildEmptyStateCard(
            icon: Icons.palette_outlined,
            title: 'Tidak ada shade ditemukan',
            subtitle: 'Pilih produk pada tab Produk untuk menambahkan shade baru.',
          )
        else
          ...filtered.map((s) {
            final prod = s['_product'] as Map<String, dynamic>;
            return _buildShadeListItemCard(
              product: prod,
              shade: s,
              showParentLabel: true,
            );
          }),
      ],
    );
  }

  Widget _buildProductDetailAndShadesView(Map<String, dynamic> product) {
    final prodId = (product['id'] ?? '').toString();
    final name = (product['name'] ?? '-').toString();
    final brand = (product['brand'] ?? '-').toString();
    final cat = (product['category'] ?? '-').toString();
    final desc = (product['description'] ?? '').toString().trim();
    final price = (product['price'] as num?)?.toInt() ?? 0;
    final shopee = (product['shopee_url'] ?? '').toString().trim();
    final imgUrl = (product['image_url'] ?? '').toString().trim();
    final isActive = product['is_active'] != false;
    final shades = (product['shades'] as List? ?? const [])
        .whereType<Map>()
        .map((s) => Map<String, dynamic>.from(s))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton.icon(
          onPressed: () => setState(() => _focusedProductId = null),
          icon: const Icon(Icons.arrow_back_rounded, size: 17),
          label: const Text(
            'Kembali ke Daftar Produk',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          style: TextButton.styleFrom(
            foregroundColor: CocokinColors.primaryMauve,
            padding: EdgeInsets.zero,
          ),
        ),
        const SizedBox(height: 8),

        // Kartu Informasi Detail Produk
        _buildCardContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSmallNetworkThumb(
                    url: imgUrl,
                    size: 74,
                    fallbackIcon: Icons.shopping_bag_outlined,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                brand.toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: CocokinColors.primaryMauve,
                                ),
                              ),
                            ),
                            _buildStatusBadge(
                              label: isActive ? 'Aktif' : 'Nonaktif',
                              positive: isActive,
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          name,
                          style: const TextStyle(
                            fontFamily: 'Georgia',
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: CocokinColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${AdminCatalogConstants.categoryDisplayLabel(cat)} • ${_formatRupiah(price)}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: CocokinColors.textBody,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (desc.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  desc,
                  style: const TextStyle(
                    fontSize: 12,
                    color: CocokinColors.textBody,
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                'ID Produk: $prodId',
                style: const TextStyle(
                  fontSize: 10.5,
                  color: CocokinColors.textMuted,
                ),
              ),
              if (shopee.isNotEmpty)
                Text(
                  'Shopee: $shopee',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: CocokinColors.textMuted,
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          _showProductFormDialog(existing: product),
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text(
                        'Edit Produk',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _confirmDeleteProduct(product),
                      icon: const Icon(Icons.delete_outline_rounded, size: 16),
                      label: const Text(
                        'Hapus Produk',
                        style: TextStyle(fontSize: 12),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF9E3A3A),
                        side: const BorderSide(color: Color(0xFFE6B8B8)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Header Manajemen Shade Dinamis
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Daftar Shade (${shades.length})',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: CocokinColors.textDark,
                ),
              ),
            ),
            ElevatedButton.icon(
              onPressed: () => _showShadeFormDialog(
                product: product,
                nextSortOrder: shades.length + 1,
              ),
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text(
                'Tambah Shade',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: CocokinColors.primaryMauve,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        if (shades.isEmpty)
          _buildEmptyStateCard(
            icon: Icons.palette_outlined,
            title: 'Belum ada shade pada produk ini',
            subtitle:
                'Tambahkan shade beserta kecocokan Skin Tone, Undertone, dan Personal Color.',
          )
        else
          ...shades.map(
            (s) => _buildShadeListItemCard(
              product: product,
              shade: s,
              showParentLabel: false,
            ),
          ),
      ],
    );
  }

  Widget _buildShadeListItemCard({
    required Map<String, dynamic> product,
    required Map<String, dynamic> shade,
    required bool showParentLabel,
  }) {
    final shadeName = (shade['name'] ?? '-').toString();
    final hexStr = (shade['color_hex'] ?? '#B6634B').toString();
    final color = AdminCatalogConstants.colorFromHex(hexStr);
    final sortOrder = (shade['sort_order'] as num?)?.toInt() ?? 0;
    final shadeImg = (shade['shade_image_url'] ?? '').toString().trim();
    final skinTones = AdminCatalogConstants.parseCsvTokens(
      shade['skin_tone']?.toString(),
    );
    final undertones = AdminCatalogConstants.parseCsvTokens(
      shade['undertone']?.toString(),
    );
    final personalColors = AdminCatalogConstants.parseCsvTokens(
      shade['personal_color']?.toString(),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _buildCardContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSmallNetworkThumb(
                  url: shadeImg,
                  size: 52,
                  fallbackColor: color,
                  fallbackIcon: Icons.circle,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (showParentLabel)
                        Text(
                          '${product['brand']} — ${product['name']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: CocokinColors.primaryMauve,
                          ),
                        ),
                      Row(
                        children: [
                          Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: CocokinColors.borderCard,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              shadeName,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: CocokinColors.textDark,
                              ),
                            ),
                          ),
                          Text(
                            '#$sortOrder • $hexStr',
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: CocokinColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      _buildMatchingChipsSummary(
                        skinTones: skinTones,
                        undertones: undertones,
                        personalColors: personalColors,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (showParentLabel)
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _focusedProductId = (product['id'] ?? '').toString();
                      });
                    },
                    child: const Text(
                      'Buka Produk',
                      style: TextStyle(fontSize: 11.5),
                    ),
                  ),
                TextButton.icon(
                  onPressed: () => _showShadeFormDialog(
                    product: product,
                    existing: shade,
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 15),
                  label: const Text(
                    'Edit Shade',
                    style: TextStyle(fontSize: 11.5),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _confirmDeleteShade(shade),
                  icon: const Icon(Icons.delete_outline_rounded, size: 15),
                  label: const Text(
                    'Hapus',
                    style: TextStyle(fontSize: 11.5),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF9E3A3A),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMatchingChipsSummary({
    required List<String> skinTones,
    required List<String> undertones,
    required List<String> personalColors,
  }) {
    final badges = <Widget>[];
    for (final st in skinTones) {
      badges.add(_buildTinyTag('ST: $st', const Color(0xFFF3ECE7)));
    }
    for (final ut in undertones) {
      badges.add(_buildTinyTag('UT: $ut', const Color(0xFFEBEFF5)));
    }
    for (final pc in personalColors) {
      badges.add(_buildTinyTag(pc, CocokinColors.bgSoftPink));
    }
    if (badges.isEmpty) {
      return const Text(
        'Belum ada parameter Personal Color Matching dipilih.',
        style: TextStyle(fontSize: 11, color: CocokinColors.textMuted),
      );
    }
    return Wrap(spacing: 4, runSpacing: 4, children: badges);
  }

  Widget _buildTinyTag(String text, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: CocokinColors.textDark,
        ),
      ),
    );
  }

  // ===========================================================================
  // FORM DIALOG PRODUK (TAMBAH / EDIT + UPLOAD FOTO PERANGKAT)
  // ===========================================================================
  Future<void> _showProductFormDialog({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final nameCtrl = TextEditingController(
      text: (existing?['name'] ?? '').toString(),
    );
    final brandCtrl = TextEditingController(
      text: (existing?['brand'] ?? '').toString(),
    );
    final priceCtrl = TextEditingController(
      text: existing != null ? '${existing['price'] ?? 0}' : '0',
    );
    final descCtrl = TextEditingController(
      text: (existing?['description'] ?? '').toString(),
    );
    final shopeeCtrl = TextEditingController(
      text: (existing?['shopee_url'] ?? '').toString(),
    );

    String selectedCat = (existing?['category'] ?? 'Complexion').toString();
    if (!AdminCatalogConstants.officialCategories.contains(selectedCat)) {
      selectedCat = 'Complexion';
    }
    bool isActive = existing == null ? true : existing['is_active'] != false;
    final String previousImgUrl =
        (existing?['image_url'] ?? '').toString().trim();
    String currentImgUrl = previousImgUrl;
    Uint8List? pendingPhotoBytes;
    String? pendingPhotoName;
    bool isSubmitting = false;
    String statusProgress = '';
    String? dialogError;

    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return _DialogControllersOwner(
          controllers: [
            nameCtrl,
            brandCtrl,
            priceCtrl,
            descCtrl,
            shopeeCtrl,
          ],
          child: StatefulBuilder(
            builder: (ctx, setDialogState) {
            Future<void> handlePickPhoto() async {
              try {
                final picked = await _pickPhotoFromDevice();
                if (picked == null) return;
                final check = AdminCatalogConstants.validateCatalogPhotoBytes(
                  picked.bytes,
                  fileName: picked.fileName,
                );
                if (!check.isValid) {
                  setDialogState(() => dialogError = check.errorMessage);
                  return;
                }
                setDialogState(() {
                  pendingPhotoBytes = picked.bytes;
                  pendingPhotoName = picked.fileName;
                  dialogError = null;
                });
              } catch (e) {
                setDialogState(
                  () => dialogError = 'Gagal membaca foto dari perangkat: $e',
                );
              }
            }

            Future<void> handleSubmit() async {
              final cleanName = nameCtrl.text.trim();
              final cleanBrand = brandCtrl.text.trim();
              final parsedPrice = int.tryParse(
                priceCtrl.text.trim().replaceAll('.', ''),
              );
              if (cleanName.isEmpty || cleanBrand.isEmpty) {
                setDialogState(
                  () => dialogError = 'Nama produk dan brand wajib diisi.',
                );
                return;
              }
              if (parsedPrice == null || parsedPrice < 0) {
                setDialogState(
                  () => dialogError = 'Harga harus berupa angka >= 0.',
                );
                return;
              }

              setDialogState(() {
                isSubmitting = true;
                dialogError = null;
                statusProgress = 'Menyimpan...';
              });

              String finalImageUrl = currentImgUrl;
              if (pendingPhotoBytes != null) {
                setDialogState(
                  () => statusProgress = 'Mengunggah foto ke Supabase Storage...',
                );
                final upRes =
                    await AdminDataService.gateway.uploadCatalogPhoto(
                  bytes: pendingPhotoBytes!,
                  folder: 'products',
                  entityKey:
                      existing?['id']?.toString() ?? '${cleanBrand}_$cleanName',
                  fileName: pendingPhotoName,
                  previousUrl: previousImgUrl,
                );
                if (!upRes.success || upRes.data == null) {
                  if (!ctx.mounted) return;
                  setDialogState(() {
                    isSubmitting = false;
                    statusProgress = '';
                    dialogError = upRes.message;
                  });
                  return;
                }
                finalImageUrl = upRes.data!;
              }

              final payload = <String, dynamic>{
                'name': cleanName,
                'brand': cleanBrand,
                'category': selectedCat,
                'price': parsedPrice,
                'description': descCtrl.text.trim(),
                'shopee_url': shopeeCtrl.text.trim(),
                'image_url': finalImageUrl,
                'is_active': isActive,
              };

              final res = isEdit
                  ? await AdminDataService.gateway.updateProduct(
                      existing['id'].toString(),
                      payload,
                      previousImageUrl: previousImgUrl,
                    )
                  : await AdminDataService.gateway.createProduct(payload);

              if (!ctx.mounted) return;
              if (!res.success) {
                setDialogState(() {
                  isSubmitting = false;
                  statusProgress = '';
                  dialogError = res.message;
                });
                return;
              }

              Navigator.pop(ctx, true);
              _showFeedback(res.message);
            }

            return AlertDialog(
              backgroundColor: CocokinColors.bgMain,
              title: Text(
                isEdit ? 'Edit Produk' : 'Tambah Produk Baru',
                style: const TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: CocokinColors.textDark,
                ),
              ),
              content: SizedBox(
                width: 440,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (dialogError != null) ...[
                        _buildErrorBanner(dialogError!),
                        const SizedBox(height: 10),
                      ],
                      // Preview & Upload Foto Produk
                      _buildPhotoUploadBox(
                        label: 'Foto Produk',
                        pendingBytes: pendingPhotoBytes,
                        pendingFileName: pendingPhotoName,
                        existingUrl: currentImgUrl,
                        isUploading: isSubmitting && pendingPhotoBytes != null,
                        onPick: isSubmitting ? null : handlePickPhoto,
                        onClearPending: isSubmitting
                            ? null
                            : () => setDialogState(() {
                                  pendingPhotoBytes = null;
                                  pendingPhotoName = null;
                                }),
                      ),
                      const SizedBox(height: 12),
                      _buildDialogTextField(
                        controller: nameCtrl,
                        label: 'Nama Produk *',
                        hint: 'Contoh: Wardah Glasting Liquid Lip',
                      ),
                      const SizedBox(height: 10),
                      _buildDialogTextField(
                        controller: brandCtrl,
                        label: 'Brand *',
                        hint: 'Contoh: Wardah',
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: selectedCat,
                        decoration: _dialogInputDecoration('Kategori BYOU *'),
                        items: AdminCatalogConstants.officialCategories
                            .map(
                              (c) => DropdownMenuItem(
                                value: c,
                                child: Text(
                                  AdminCatalogConstants.categoryDisplayLabel(c),
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: isSubmitting
                            ? null
                            : (v) {
                                if (v != null) {
                                  setDialogState(() => selectedCat = v);
                                }
                              },
                      ),
                      const SizedBox(height: 10),
                      _buildDialogTextField(
                        controller: priceCtrl,
                        label: 'Harga (IDR) *',
                        hint: 'Contoh: 89000',
                        keyboardType: TextInputType.number,
                      ),
                      const SizedBox(height: 10),
                      _buildDialogTextField(
                        controller: descCtrl,
                        label: 'Deskripsi Produk',
                        hint: 'Deskripsi singkat formula & hasil akhir...',
                        maxLines: 3,
                      ),
                      const SizedBox(height: 10),
                      _buildDialogTextField(
                        controller: shopeeCtrl,
                        label: 'Link Pembelian Shopee',
                        hint: 'https://shopee.co.id/...',
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Tampilkan di Katalog Aktif',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: CocokinColors.textDark,
                          ),
                        ),
                        subtitle: Text(
                          isActive
                              ? 'Produk tampil pada katalog & rekomendasi pengguna.'
                              : 'Produk disembunyikan dari katalog pengguna.',
                          style: const TextStyle(
                            fontSize: 11,
                            color: CocokinColors.textMuted,
                          ),
                        ),
                        activeThumbColor: CocokinColors.primaryMauve,
                        value: isActive,
                        onChanged: isSubmitting
                            ? null
                            : (v) => setDialogState(() => isActive = v),
                      ),
                      if (statusProgress.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: CocokinColors.primaryMauve,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                statusProgress,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: CocokinColors.textBody,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      isSubmitting ? null : () => Navigator.pop(ctx, false),
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  onPressed: isSubmitting ? null : handleSubmit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: CocokinColors.primaryMauve,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(isEdit ? 'Simpan Perubahan' : 'Simpan Produk'),
                ),
              ],
            );
          },
          ),
        );
      },
    );

    if (saved == true) {
      widget.onCatalogChanged?.call();
      await _refreshSnapshot();
    }
  }

  Future<void> _confirmDeleteProduct(Map<String, dynamic> product) async {
    final prodId = (product['id'] ?? '').toString();
    final name = (product['name'] ?? '-').toString();
    final shadeCount = (product['shades'] as List? ?? const []).length;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: CocokinColors.bgMain,
        title: const Text(
          'Hapus Produk?',
          style: TextStyle(
            fontFamily: 'Georgia',
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        content: Text(
          'Produk "$name" beserta $shadeCount shade yang terhubung akan dihapus secara permanen dari katalog Supabase. Tindakan ini tidak dapat dibatalkan.',
          style: const TextStyle(
            fontSize: 12.5,
            color: CocokinColors.textBody,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF9E3A3A),
              foregroundColor: Colors.white,
            ),
            child: const Text('Ya, Hapus Permanen'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    final res = await AdminDataService.gateway.deleteProduct(prodId);
    if (!res.success) {
      _showFeedback(res.message, isError: true);
      return;
    }
    if (_focusedProductId == prodId) {
      setState(() => _focusedProductId = null);
    }
    _showFeedback(res.message);
    widget.onCatalogChanged?.call();
    await _refreshSnapshot();
  }

  // ===========================================================================
  // FORM DIALOG SHADE & PERSONAL COLOR MATCHING (MULTI-SELECT)
  // ===========================================================================
  Future<void> _showShadeFormDialog({
    required Map<String, dynamic> product,
    Map<String, dynamic>? existing,
    int nextSortOrder = 1,
  }) async {
    final isEdit = existing != null;
    final prodId = (product['id'] ?? '').toString();
    final nameCtrl = TextEditingController(
      text: (existing?['name'] ?? '').toString(),
    );
    final hexCtrl = TextEditingController(
      text: (existing?['color_hex'] ?? '#B6634B').toString(),
    );
    final orderCtrl = TextEditingController(
      text: '${(existing?['sort_order'] as num?)?.toInt() ?? nextSortOrder}',
    );

    final selectedSkinTones = <String>{
      ...AdminCatalogConstants.parseCsvTokens(
        existing?['skin_tone']?.toString(),
      ),
    };
    final selectedUndertones = <String>{
      ...AdminCatalogConstants.parseCsvTokens(
        existing?['undertone']?.toString(),
      ),
    };
    final selectedPersonalColors = <String>{
      ...AdminCatalogConstants.parseCsvTokens(
        existing?['personal_color']?.toString(),
      ),
    };

    final String previousImgUrl =
        (existing?['shade_image_url'] ?? '').toString().trim();
    String currentImgUrl = previousImgUrl;
    Uint8List? pendingPhotoBytes;
    String? pendingPhotoName;
    bool isSubmitting = false;
    String statusProgress = '';
    String? dialogError;

    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return _DialogControllersOwner(
          controllers: [nameCtrl, hexCtrl, orderCtrl],
          child: StatefulBuilder(
            builder: (ctx, setDialogState) {
            Future<void> handlePickShadePhoto() async {
              try {
                final picked = await _pickPhotoFromDevice();
                if (picked == null) return;
                final check = AdminCatalogConstants.validateCatalogPhotoBytes(
                  picked.bytes,
                  fileName: picked.fileName,
                );
                if (!check.isValid) {
                  setDialogState(() => dialogError = check.errorMessage);
                  return;
                }
                setDialogState(() {
                  pendingPhotoBytes = picked.bytes;
                  pendingPhotoName = picked.fileName;
                  dialogError = null;
                });
              } catch (e) {
                setDialogState(
                  () => dialogError = 'Gagal membaca foto shade: $e',
                );
              }
            }

            Future<void> handleSubmit() async {
              final cleanName = nameCtrl.text.trim();
              final rawHex = hexCtrl.text.trim().toUpperCase();
              final normHex = rawHex.startsWith('#') ? rawHex : '#$rawHex';
              final sortOrd = int.tryParse(orderCtrl.text.trim()) ?? 0;

              if (cleanName.isEmpty) {
                setDialogState(
                  () => dialogError = 'Nama / kode shade wajib diisi.',
                );
                return;
              }
              if (!AdminCatalogConstants.isValidHexColor(normHex)) {
                setDialogState(
                  () => dialogError =
                      'Kode warna harus berformat #RRGGBB (contoh: #C77977).',
                );
                return;
              }

              setDialogState(() {
                isSubmitting = true;
                dialogError = null;
                statusProgress = 'Menyimpan shade...';
              });

              String finalShadeUrl = currentImgUrl;
              if (pendingPhotoBytes != null) {
                setDialogState(
                  () => statusProgress =
                      'Mengunggah foto shade ke Supabase Storage...',
                );
                final upRes =
                    await AdminDataService.gateway.uploadCatalogPhoto(
                  bytes: pendingPhotoBytes!,
                  folder: 'shades/$prodId',
                  entityKey: existing?['id']?.toString() ?? cleanName,
                  fileName: pendingPhotoName,
                  previousUrl: previousImgUrl,
                );
                if (!upRes.success || upRes.data == null) {
                  if (!ctx.mounted) return;
                  setDialogState(() {
                    isSubmitting = false;
                    statusProgress = '';
                    dialogError = upRes.message;
                  });
                  return;
                }
                finalShadeUrl = upRes.data!;
              }

              final payload = <String, dynamic>{
                'product_id': prodId,
                'name': cleanName,
                'color_hex': normHex,
                'sort_order': sortOrd,
                'skin_tone': AdminCatalogConstants.joinCsvTokens(
                  selectedSkinTones,
                  AdminCatalogConstants.skinToneOptions,
                ),
                'undertone': AdminCatalogConstants.joinCsvTokens(
                  selectedUndertones,
                  AdminCatalogConstants.undertoneOptions,
                ),
                'personal_color': AdminCatalogConstants.joinCsvTokens(
                  selectedPersonalColors,
                  AdminCatalogConstants.personalColorOptions,
                ),
                'shade_image_url': finalShadeUrl,
              };

              final res = isEdit
                  ? await AdminDataService.gateway.updateShade(
                      existing['id'].toString(),
                      payload,
                      previousImageUrl: previousImgUrl,
                    )
                  : await AdminDataService.gateway.createShade(payload);

              if (!ctx.mounted) return;
              if (!res.success) {
                setDialogState(() {
                  isSubmitting = false;
                  statusProgress = '';
                  dialogError = res.message;
                });
                return;
              }

              Navigator.pop(ctx, true);
              _showFeedback(res.message);
            }

            final previewColor =
                AdminCatalogConstants.colorFromHex(hexCtrl.text);

            return AlertDialog(
              backgroundColor: CocokinColors.bgMain,
              title: Text(
                isEdit ? 'Edit Shade & Matching' : 'Tambah Shade Baru',
                style: const TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: CocokinColors.textDark,
                ),
              ),
              content: SizedBox(
                width: 440,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Produk: ${product['brand']} — ${product['name']}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: CocokinColors.primaryMauve,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (dialogError != null) ...[
                        _buildErrorBanner(dialogError!),
                        const SizedBox(height: 10),
                      ],
                      _buildPhotoUploadBox(
                        label: 'Foto Shade',
                        pendingBytes: pendingPhotoBytes,
                        pendingFileName: pendingPhotoName,
                        existingUrl: currentImgUrl,
                        isUploading: isSubmitting && pendingPhotoBytes != null,
                        onPick: isSubmitting ? null : handlePickShadePhoto,
                        onClearPending: isSubmitting
                            ? null
                            : () => setDialogState(() {
                                  pendingPhotoBytes = null;
                                  pendingPhotoName = null;
                                }),
                      ),
                      const SizedBox(height: 12),
                      _buildDialogTextField(
                        controller: nameCtrl,
                        label: 'Nama & Nomor/Kode Shade *',
                        hint: 'Contoh: 01 Neutral Fair',
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: previewColor,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: CocokinColors.borderCard,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: hexCtrl,
                              onChanged: (_) => setDialogState(() {}),
                              style: const TextStyle(fontSize: 12.5),
                              decoration: _dialogInputDecoration(
                                'Warna Hex (#RRGGBB) *',
                                hint: '#C77977',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 84,
                            child: _buildDialogTextField(
                              controller: orderCtrl,
                              label: 'Urutan',
                              hint: '1',
                              keyboardType: TextInputType.number,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Preset swatch cepat
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children:
                            AdminCatalogConstants.presetShadeColors.map((p) {
                          final h = p['hex']!;
                          return GestureDetector(
                            onTap: () => setDialogState(() => hexCtrl.text = h),
                            child: Tooltip(
                              message: '${p['label']} ($h)',
                              child: Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: AdminCatalogConstants.colorFromHex(h),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: CocokinColors.borderCard,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 14),
                      const Divider(color: CocokinColors.borderLight),
                      const SizedBox(height: 6),
                      const Text(
                        'Personal Color Matching (Multi-Select)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: CocokinColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'Pilih satu atau lebih karakteristik warna yang cocok untuk shade ini (+3 Personal Color, +2 Undertone, +2 Skin Tone).',
                        style: TextStyle(
                          fontSize: 11,
                          color: CocokinColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 10),

                      _buildMultiSelectGroup(
                        title: 'A. Skin Tone yang Cocok',
                        options: AdminCatalogConstants.skinToneOptions,
                        selectedSet: selectedSkinTones,
                        onToggle: (opt, checked) {
                          setDialogState(() {
                            if (checked) {
                              selectedSkinTones.add(opt);
                            } else {
                              selectedSkinTones.removeWhere(
                                (e) => e.toLowerCase() == opt.toLowerCase(),
                              );
                            }
                          });
                        },
                      ),
                      const SizedBox(height: 10),

                      _buildMultiSelectGroup(
                        title: 'B. Undertone yang Cocok',
                        options: AdminCatalogConstants.undertoneOptions,
                        selectedSet: selectedUndertones,
                        onToggle: (opt, checked) {
                          setDialogState(() {
                            if (checked) {
                              selectedUndertones.add(opt);
                            } else {
                              selectedUndertones.removeWhere(
                                (e) => e.toLowerCase() == opt.toLowerCase(),
                              );
                            }
                          });
                        },
                      ),
                      const SizedBox(height: 10),

                      _buildMultiSelectGroup(
                        title: 'C. Personal Color yang Cocok',
                        options: AdminCatalogConstants.personalColorOptions,
                        selectedSet: selectedPersonalColors,
                        onToggle: (opt, checked) {
                          setDialogState(() {
                            if (checked) {
                              selectedPersonalColors.add(opt);
                            } else {
                              selectedPersonalColors.removeWhere(
                                (e) => e.toLowerCase() == opt.toLowerCase(),
                              );
                            }
                          });
                        },
                      ),

                      if (statusProgress.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: CocokinColors.primaryMauve,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                statusProgress,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: CocokinColors.textBody,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      isSubmitting ? null : () => Navigator.pop(ctx, false),
                  child: const Text('Batal'),
                ),
                ElevatedButton(
                  onPressed: isSubmitting ? null : handleSubmit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: CocokinColors.primaryMauve,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(isEdit ? 'Simpan Shade' : 'Tambah Shade'),
                ),
              ],
            );
          },
          ),
        );
      },
    );

    if (saved == true) {
      widget.onCatalogChanged?.call();
      await _refreshSnapshot();
    }
  }

  Widget _buildMultiSelectGroup({
    required String title,
    required List<String> options,
    required Set<String> selectedSet,
    required void Function(String option, bool selected) onToggle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        const SizedBox(height: 5),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: options.map((opt) {
            final isChecked = selectedSet.any(
              (s) => s.toLowerCase() == opt.toLowerCase(),
            );
            return FilterChip(
              label: Text(
                opt,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isChecked ? FontWeight.w700 : FontWeight.w500,
                  color: isChecked ? Colors.white : CocokinColors.textDark,
                ),
              ),
              selected: isChecked,
              selectedColor: CocokinColors.primaryMauve,
              checkmarkColor: Colors.white,
              backgroundColor: Colors.white,
              side: BorderSide(
                color: isChecked
                    ? CocokinColors.primaryMauve
                    : CocokinColors.borderCard,
              ),
              onSelected: (val) => onToggle(opt, val),
            );
          }).toList(),
        ),
      ],
    );
  }

  Future<void> _confirmDeleteShade(Map<String, dynamic> shade) async {
    final shadeId = (shade['id'] ?? '').toString();
    final shadeName = (shade['name'] ?? '-').toString();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: CocokinColors.bgMain,
        title: const Text(
          'Hapus Shade?',
          style: TextStyle(
            fontFamily: 'Georgia',
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        content: Text(
          'Shade "$shadeName" akan dihapus dari produk ini. Riwayat analisis pengguna lama tetap aman.',
          style: const TextStyle(
            fontSize: 12.5,
            color: CocokinColors.textBody,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF9E3A3A),
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus Shade'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    final res = await AdminDataService.gateway.deleteShade(shadeId);
    if (!res.success) {
      _showFeedback(res.message, isError: true);
      return;
    }
    _showFeedback(res.message);
    widget.onCatalogChanged?.call();
    await _refreshSnapshot();
  }

  // ===========================================================================
  // 3. MENU PENGGUNA (READ-ONLY MONITORING — TANPA PASSWORD/TOKEN)
  // ===========================================================================
  Widget _buildUsersSection() {
    final q = _userSearchQuery.trim().toLowerCase();
    final filtered = _snapshot.users.where((u) {
      final email = (u['email'] ?? '').toString().toLowerCase();
      final name = (u['full_name'] ?? '').toString().toLowerCase();
      final role = (u['role'] ?? 'user').toString().toLowerCase();
      final isActivePrem = u['isActivePremium'] == true;

      if (q.isNotEmpty && !email.contains(q) && !name.contains(q)) {
        return false;
      }
      if (_userRoleFilter != 'Semua' && role != _userRoleFilter) return false;
      if (_userPremiumFilter == 'premium' && !isActivePrem) return false;
      if (_userPremiumFilter == 'free' && isActivePrem) return false;
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!_snapshot.usersAdminRlsReady) ...[
          _buildInfoNoticeCard(
            title: ' Kebijakan RLS Baca Pengguna Belum Aktif',
            lines: const [
              'Tabel public.profiles saat ini hanya mengizinkan pengguna membaca profil miliknya sendiri ("profiles_select_own"). Aktifkan policy "profiles_select_admin" (lihat menu Pengaturan) agar seluruh akun tampil.',
            ],
          ),
          const SizedBox(height: 12),
        ],
        _buildCardContainer(
          child: Column(
            children: [
              TextField(
                controller: _userSearchCtrl,
                onChanged: (v) => setState(() => _userSearchQuery = v),
                style: const TextStyle(fontSize: 12.5),
                decoration: InputDecoration(
                  hintText: 'Cari nama atau email pengguna...',
                  hintStyle: const TextStyle(
                    fontSize: 12,
                    color: CocokinColors.textMuted,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 18,
                    color: CocokinColors.textMuted,
                  ),
                  isDense: true,
                  filled: true,
                  fillColor: CocokinColors.bgMain,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _userRoleFilter,
                      decoration: _dialogInputDecoration('Filter Role'),
                      items: const [
                        DropdownMenuItem(
                          value: 'Semua',
                          child: Text('Semua Role', style: TextStyle(fontSize: 12)),
                        ),
                        DropdownMenuItem(
                          value: 'admin',
                          child: Text('Admin', style: TextStyle(fontSize: 12)),
                        ),
                        DropdownMenuItem(
                          value: 'user',
                          child: Text('User', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _userRoleFilter = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _userPremiumFilter,
                      decoration: _dialogInputDecoration('Status Premium'),
                      items: const [
                        DropdownMenuItem(
                          value: 'Semua',
                          child: Text('Semua Status', style: TextStyle(fontSize: 12)),
                        ),
                        DropdownMenuItem(
                          value: 'premium',
                          child: Text('Premium Aktif', style: TextStyle(fontSize: 12)),
                        ),
                        DropdownMenuItem(
                          value: 'free',
                          child: Text('Free / Nonaktif', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _userPremiumFilter = v);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Menampilkan ${filtered.length} pengguna',
          style: const TextStyle(fontSize: 11.5, color: CocokinColors.textMuted),
        ),
        const SizedBox(height: 8),
        if (filtered.isEmpty)
          _buildEmptyStateCard(
            icon: Icons.people_outline_rounded,
            title: 'Tidak ada data pengguna',
            subtitle: 'Coba sesuaikan kata kunci pencarian atau filter.',
          )
        else
          ...filtered.map((u) {
            final name = (u['full_name'] ?? '-').toString();
            final email = (u['email'] ?? '-').toString();
            final role = (u['role'] ?? 'user').toString();
            final isPrem = u['isActivePremium'] == true;
            final planKind = (u['premiumPlanKind'] ?? 'free').toString();
            final exp = (u['premium_expires_at'] ?? '').toString().trim();

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _showUserDetailDialog(u),
                child: _buildCardContainer(
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: CocokinColors.bgSoftPink,
                        child: Text(
                          name.isNotEmpty ? name[0].toUpperCase() : 'U',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: CocokinColors.primaryMauve,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: CocokinColors.textDark,
                              ),
                            ),
                            Text(
                              email,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: CocokinColors.textBody,
                              ),
                            ),
                            Text(
                              'Terdaftar: ${_formatShortDate(u['created_at'])}${isPrem ? (exp.isEmpty ? ' • Lifetime' : ' • s/d ${_formatShortDate(exp)}') : ''}',
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: CocokinColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          _buildStatusBadge(
                            label: role.toUpperCase(),
                            positive: role == 'admin',
                          ),
                          const SizedBox(height: 4),
                          _buildStatusBadge(
                            label: isPrem
                                ? (planKind == 'lifetime'
                                    ? 'Lifetime'
                                    : 'Premium')
                                : 'Free',
                            positive: isPrem,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  void _showUserDetailDialog(Map<String, dynamic> user) {
    final isPrem = user['isActivePremium'] == true;
    final exp = (user['premium_expires_at'] ?? '').toString().trim();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: CocokinColors.bgMain,
        title: const Text(
          'Detail Pengguna',
          style: TextStyle(
            fontFamily: 'Georgia',
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDetailKv('Nama Lengkap', (user['full_name'] ?? '-').toString()),
            _buildDetailKv('Email', (user['email'] ?? '-').toString()),
            _buildDetailKv('User ID', (user['id'] ?? '-').toString()),
            _buildDetailKv('Role', (user['role'] ?? 'user').toString()),
            _buildDetailKv(
              'Status Premium',
              isPrem
                  ? (exp.isEmpty ? 'Premium Aktif (Lifetime)' : 'Premium Aktif (Bulanan)')
                  : 'Free / Tidak Aktif',
            ),
            _buildDetailKv(
              'Masa Berlaku Premium',
              isPrem
                  ? (exp.isEmpty ? 'Seumur Hidup (Lifetime)' : _formatShortDate(exp))
                  : (exp.isEmpty ? '-' : 'Kedaluwarsa (${_formatShortDate(exp)})'),
            ),
            _buildDetailKv(
              'Tanggal Registrasi',
              _formatShortDate(user['created_at']),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailKv(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: CocokinColors.textMuted,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: CocokinColors.textDark,
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 4. MENU PREMIUM (READ-ONLY MONITORING — TANPA BYPASS PEMBAYARAN)
  // ===========================================================================
  Widget _buildPremiumSection() {
    final activePremUsers =
        _snapshot.users.where((u) => u['isActivePremium'] == true).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildInfoNoticeCard(
          title: 'Mode Monitoring Entitlement Terverifikasi',
          lines: const [
            'Status BYOU Premium dikelola secara otomatis oleh backend melalui verifikasi pembayaran Midtrans. Admin tidak dapat mengaktifkan atau menonaktifkan Premium secara manual dari client.',
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildMiniStatBox(
                'Premium Aktif',
                '${_snapshot.activePremiumUsers}',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildMiniStatBox(
                'Bulanan',
                '${_snapshot.monthlyPremiumUsers}',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildMiniStatBox(
                'Lifetime',
                '${_snapshot.lifetimePremiumUsers}',
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Text(
          'Pengguna Premium Aktif',
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        const SizedBox(height: 8),
        if (activePremUsers.isEmpty)
          _buildEmptyStateCard(
            icon: Icons.workspace_premium_outlined,
            title: 'Belum ada pengguna Premium aktif yang terbaca',
            subtitle:
                'Langganan yang telah diverifikasi Midtrans akan muncul otomatis di sini.',
          )
        else
          ...activePremUsers.map((u) {
            final exp = (u['premium_expires_at'] ?? '').toString().trim();
            final isLifetime = exp.isEmpty;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _buildCardContainer(
                child: Row(
                  children: [
                    const Icon(
                      Icons.verified_rounded,
                      color: CocokinColors.primaryMauve,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (u['full_name'] ?? '-').toString(),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: CocokinColors.textDark,
                            ),
                          ),
                          Text(
                            '${u['email'] ?? '-'} • ${isLifetime ? 'Berlaku Seumur Hidup' : 'Berlaku s/d ${_formatShortDate(exp)}'}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: CocokinColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _buildStatusBadge(
                      label: isLifetime ? 'LIFETIME' : 'BULANAN',
                      positive: true,
                    ),
                  ],
                ),
              ),
            );
          }),

        const SizedBox(height: 16),
        const Text(
          'Riwayat Status Langganan',
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        const SizedBox(height: 8),
        if (_snapshot.transactions.isEmpty)
          const Text(
            'Belum ada riwayat langganan.',
            style: TextStyle(fontSize: 12, color: CocokinColors.textMuted),
          )
        else
          ..._snapshot.transactions.take(15).map(_buildSubscriptionHistoryCard),
      ],
    );
  }

  Widget _buildMiniStatBox(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: CocokinColors.borderLight),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'Georgia',
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: CocokinColors.textDark,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11,
              color: CocokinColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 5. MENU TRANSAKSI (READ-ONLY MONITORING)
  // ===========================================================================
  Widget _buildTransactionsSection() {
    final q = _txSearchQuery.trim().toLowerCase();
    final filtered = _snapshot.transactions.where((tx) {
      final orderId = (tx['external_order_id'] ?? '').toString().toLowerCase();
      final email = (tx['user_email'] ?? '').toString().toLowerCase();
      final uid = (tx['user_id'] ?? '').toString().toLowerCase();
      final txStatus = PaymentStatusHelper.resolveTransactionStatus(tx);

      if (q.isNotEmpty &&
          !orderId.contains(q) &&
          !email.contains(q) &&
          !uid.contains(q)) {
        return false;
      }
      if (_txStatusFilter != 'Semua' && txStatus.label != _txStatusFilter) {
        return false;
      }
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildCardContainer(
          child: Column(
            children: [
              TextField(
                controller: _txSearchCtrl,
                onChanged: (v) => setState(() => _txSearchQuery = v),
                style: const TextStyle(fontSize: 12.5),
                decoration: InputDecoration(
                  hintText: 'Cari Order ID, email, atau User ID...',
                  hintStyle: const TextStyle(
                    fontSize: 12,
                    color: CocokinColors.textMuted,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 18,
                    color: CocokinColors.textMuted,
                  ),
                  isDense: true,
                  filled: true,
                  fillColor: CocokinColors.bgMain,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: PaymentStatusHelper.transactionFilterOptions
                        .contains(_txStatusFilter)
                    ? _txStatusFilter
                    : 'Semua',
                decoration: _dialogInputDecoration('Filter Status Pembayaran'),
                items: PaymentStatusHelper.transactionFilterOptions
                    .map(
                      (s) => DropdownMenuItem(
                        value: s,
                        child: Text(
                          s == 'Semua' ? 'Semua Status' : s,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _txStatusFilter = v);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Menampilkan ${filtered.length} transaksi',
          style: const TextStyle(fontSize: 11.5, color: CocokinColors.textMuted),
        ),
        const SizedBox(height: 8),
        if (filtered.isEmpty)
          _buildEmptyStateCard(
            icon: Icons.receipt_long_outlined,
            title: 'Tidak ada transaksi ditemukan',
            subtitle:
                'Transaksi pembayaran Midtrans akan tercatat di tabel premium_subscriptions.',
          )
        else
          ...filtered.map(_buildTransactionCard),
      ],
    );
  }

  Widget _buildSubscriptionHistoryCard(Map<String, dynamic> tx) {
    final orderId = (tx['external_order_id'] ?? '-').toString();
    final email = (tx['user_email'] ?? '').toString().trim();
    final uid = (tx['user_id'] ?? '-').toString();
    final plan = (tx['plan_name'] ?? tx['plan_code'] ?? '-').toString();
    final amount = (tx['amount'] as num?)?.toInt() ?? 0;
    final txStatus = PaymentStatusHelper.resolveTransactionStatus(tx);
    final subStatus = PaymentStatusHelper.resolveSubscriptionStatus(tx);
    final exp = (tx['expires_at'] ?? '').toString().trim();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _buildCardContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    orderId,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: CocokinColors.textDark,
                    ),
                  ),
                ),
                _buildStatusBadge(
                  label: subStatus != null ? subStatus.label : txStatus.label,
                  positive: subStatus == PremiumSubscriptionStatus.aktif,
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              'Pengguna: ${email.isNotEmpty ? email : uid}',
              style: const TextStyle(fontSize: 11.5, color: CocokinColors.textBody),
            ),
            Text(
              'Paket: $plan • Status Transaksi: ${txStatus.label} • Nominal: ${_formatRupiah(amount)}',
              style: const TextStyle(fontSize: 11.5, color: CocokinColors.textBody),
            ),
            const SizedBox(height: 3),
            Text(
              'Dibuat: ${_formatShortDate(tx['created_at'])}'
              '${subStatus != null && txStatus == PaymentTransactionStatus.sukses ? (exp.isEmpty ? ' • Berlaku: Seumur Hidup' : ' • Berakhir: ${_formatShortDate(exp)}') : ''}',
              style: const TextStyle(fontSize: 10.5, color: CocokinColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionCard(Map<String, dynamic> tx) {
    final orderId = (tx['external_order_id'] ?? '-').toString();
    final email = (tx['user_email'] ?? '').toString().trim();
    final uid = (tx['user_id'] ?? '-').toString();
    final method = (tx['payment_method'] ?? tx['provider'] ?? '-').toString();
    final plan = (tx['plan_name'] ?? tx['plan_code'] ?? '-').toString();
    final amount = (tx['amount'] as num?)?.toInt() ?? 0;
    final txStatus = PaymentStatusHelper.resolveTransactionStatus(tx);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _buildCardContainer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    orderId,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: CocokinColors.textDark,
                    ),
                  ),
                ),
                _buildStatusBadge(
                  label: txStatus.label,
                  positive: txStatus == PaymentTransactionStatus.sukses,
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              'Pengguna: ${email.isNotEmpty ? email : uid}',
              style: const TextStyle(fontSize: 11.5, color: CocokinColors.textBody),
            ),
            Text(
              'Paket: $plan • Metode: ${method.toUpperCase()} • Nominal: ${_formatRupiah(amount)}',
              style: const TextStyle(fontSize: 11.5, color: CocokinColors.textBody),
            ),
            const SizedBox(height: 3),
            Text(
              'Dibuat: ${_formatShortDate(tx['created_at'])}${(tx['paid_at'] ?? '').toString().isNotEmpty ? ' • Dibayar: ${_formatShortDate(tx['paid_at'])}' : ''}',
              style: const TextStyle(fontSize: 10.5, color: CocokinColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 6. MENU AKTIVITAS ADMIN
  // ===========================================================================
  Widget _buildActivitiesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!_snapshot.activityTableReady) ...[
          _buildInfoNoticeCard(
            title: 'Penyimpanan Tabel Audit Server Belum Diaktifkan',
            lines: const [
              'Tabel "public.admin_activity_logs" belum diterapkan di Supabase produksi (menunggu persetujuan migrasi). Aktivitas saat ini tetap tercatat pada sesi aktif dan akan otomatis tersimpan ke server begitu migrasi dijalankan.',
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (_snapshot.activities.isEmpty)
          _buildEmptyStateCard(
            icon: Icons.history_edu_outlined,
            title: 'Belum ada aktivitas tercatat',
            subtitle:
                'Setiap penambahan, perubahan, penghapusan produk/shade, dan upload foto akan tercatat di sini.',
          )
        else
          _buildCardContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: _snapshot.activities.map(_buildActivityTile).toList(),
            ),
          ),
      ],
    );
  }

  Widget _buildActivityTile(Map<String, dynamic> act) {
    final action = (act['action_type'] ?? '-').toString();
    final entity = (act['entity_name'] ?? '-').toString();
    final adminEmail = (act['admin_email'] ?? '').toString().trim();
    final details = (act['details'] ?? '').toString().trim();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: CocokinColors.bgSoftPink,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.edit_note_rounded,
              size: 17,
              color: CocokinColors.primaryMauve,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_humanizeAction(action)} — $entity',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: CocokinColors.textDark,
                  ),
                ),
                if (details.isNotEmpty)
                  Text(
                    details,
                    style: const TextStyle(
                      fontSize: 11,
                      color: CocokinColors.textBody,
                    ),
                  ),
                Text(
                  '${adminEmail.isNotEmpty ? '$adminEmail • ' : ''}${_formatShortDate(act['created_at'])}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: CocokinColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _humanizeAction(String raw) {
    switch (raw) {
      case 'create_product':
        return 'Tambah Produk';
      case 'update_product':
        return 'Edit Produk';
      case 'delete_product':
        return 'Hapus Produk';
      case 'create_shade':
        return 'Tambah Shade';
      case 'update_shade':
        return 'Edit Shade';
      case 'delete_shade':
        return 'Hapus Shade';
      case 'upload_photo':
        return 'Unggah Foto';
      default:
        return raw;
    }
  }

  // ===========================================================================
  // 7. MENU PENGATURAN
  // ===========================================================================
  Widget _buildSettingsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildCardContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Status Kesiapan Infrastruktur Admin',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: CocokinColors.textDark,
                ),
              ),
              const SizedBox(height: 10),
              _buildReadinessRow(
                'RLS CRUD Katalog (products & shades via public.is_admin())',
                true,
              ),
              _buildReadinessRow(
                'Bucket Storage "${AdminCatalogConstants.catalogImagesBucket}"',
                _snapshot.storageBucketReady,
              ),
              _buildReadinessRow(
                'RLS Monitoring Seluruh Pengguna (profiles_select_admin)',
                _snapshot.usersAdminRlsReady,
              ),
              _buildReadinessRow(
                'RLS Monitoring Transaksi (subs_select_admin)',
                _snapshot.transactionsAdminRlsReady,
              ),
              _buildReadinessRow(
                'Tabel Audit Server (public.admin_activity_logs)',
                _snapshot.activityTableReady,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _buildCardContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Standar Label Personal Color Matching BYOU',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: CocokinColors.textDark,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '• Kategori Produk: ${AdminCatalogConstants.officialCategories.join(', ')}\n'
                '• Skin Tone: ${AdminCatalogConstants.skinToneOptions.join(', ')}\n'
                '• Undertone: ${AdminCatalogConstants.undertoneOptions.join(', ')}\n'
                '• Personal Color: ${AdminCatalogConstants.personalColorOptions.join(', ')}',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: CocokinColors.textBody,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: widget.onExitAdmin,
            icon: const Icon(Icons.exit_to_app_rounded, size: 17),
            label: const Text(
              'Kembali ke Halaman Akun Pengguna BYOU',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: CocokinColors.textDark,
              side: const BorderSide(color: CocokinColors.borderCard),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReadinessRow(String label, bool ready) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(
            ready ? Icons.check_circle_rounded : Icons.info_outline_rounded,
            size: 17,
            color: ready ? const Color(0xFF2E6B4E) : const Color(0xFF9A6728),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: CocokinColors.textBody),
            ),
          ),
          _buildStatusBadge(
            label: ready ? 'Siap' : 'Perlu Migrasi',
            positive: ready,
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // SHARED UI HELPERS
  // ===========================================================================
  Widget _buildCardContainer({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: CocokinColors.borderLight),
      ),
      child: child,
    );
  }

  Widget _buildInfoNoticeCard({
    required String title,
    required List<String> lines,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: CocokinColors.bgSoftPink,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: CocokinColors.borderCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 16,
                color: CocokinColors.primaryMauve,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: CocokinColors.textDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ...lines.map(
            (l) => Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                l,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: CocokinColors.textBody,
                  height: 1.4,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xFFFDECEC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE6B8B8)),
      ),
      child: Text(
        message,
        style: const TextStyle(
          fontSize: 11.5,
          color: Color(0xFF9E3A3A),
          height: 1.35,
        ),
      ),
    );
  }

  Widget _buildEmptyStateCard({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return _buildCardContainer(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            Icon(icon, size: 30, color: CocokinColors.textMuted),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: CocokinColors.textDark,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11.5,
                color: CocokinColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge({required String label, required bool positive}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: positive ? const Color(0xFFE7F3EC) : CocokinColors.bgSoftPink,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: positive ? const Color(0xFF2E6B4E) : CocokinColors.textBody,
        ),
      ),
    );
  }

  Widget _buildSmallNetworkThumb({
    required String url,
    double size = 44,
    Color? fallbackColor,
    required IconData fallbackIcon,
  }) {
    final clean = url.trim();
    final hasValid = ProductMatchingHelper.isValidHttpImageUrl(clean);
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: CocokinColors.bgMain,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: CocokinColors.borderLight),
      ),
      child: hasValid
          ? Image.network(
              clean,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Center(
                child: Icon(
                  fallbackIcon,
                  size: size * 0.42,
                  color: fallbackColor ?? CocokinColors.textMuted,
                ),
              ),
            )
          : Center(
              child: Icon(
                fallbackIcon,
                size: size * 0.42,
                color: fallbackColor ?? CocokinColors.textMuted,
              ),
            ),
    );
  }

  Widget _buildPhotoUploadBox({
    required String label,
    required Uint8List? pendingBytes,
    required String? pendingFileName,
    required String existingUrl,
    required bool isUploading,
    required VoidCallback? onPick,
    required VoidCallback? onClearPending,
  }) {
    final hasExisting = ProductMatchingHelper.isValidHttpImageUrl(existingUrl);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: CocokinColors.borderCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: CocokinColors.textDark,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                width: 68,
                height: 68,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: CocokinColors.bgMain,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: CocokinColors.borderLight),
                ),
                child: pendingBytes != null
                    ? Image.memory(pendingBytes, fit: BoxFit.cover)
                    : (hasExisting
                        ? Image.network(
                            existingUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.broken_image_outlined,
                              color: CocokinColors.textMuted,
                            ),
                          )
                        : const Icon(
                            Icons.add_photo_alternate_outlined,
                            color: CocokinColors.textMuted,
                          )),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pendingBytes != null
                          ? 'Preview foto baru: ${pendingFileName ?? 'foto_dipilih'} (${(pendingBytes.length / 1024).toStringAsFixed(0)} KB)'
                          : (hasExisting
                              ? 'Foto tersimpan di katalog aktif.'
                              : 'Belum ada foto dipilih.'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: CocokinColors.textBody,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        OutlinedButton.icon(
                          onPressed: onPick,
                          icon: const Icon(Icons.upload_file_rounded, size: 15),
                          label: Text(
                            pendingBytes != null || hasExisting
                                ? 'Ganti Foto'
                                : 'Unggah Foto',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: CocokinColors.primaryMauve,
                            side: const BorderSide(
                              color: CocokinColors.borderCard,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                          ),
                        ),
                        if (pendingBytes != null && onClearPending != null)
                          TextButton(
                            onPressed: onClearPending,
                            child: const Text(
                              'Batalkan Pilihan',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (isUploading) ...[
            const SizedBox(height: 8),
            const LinearProgressIndicator(
              color: CocokinColors.primaryMauve,
              minHeight: 3,
            ),
          ],
        ],
      ),
    );
  }

  InputDecoration _dialogInputDecoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(fontSize: 12),
      hintStyle: const TextStyle(fontSize: 11.5, color: CocokinColors.textMuted),
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: CocokinColors.borderLight),
      ),
    );
  }

  Widget _buildDialogTextField({
    required TextEditingController controller,
    required String label,
    String? hint,
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      style: const TextStyle(fontSize: 12.5),
      decoration: _dialogInputDecoration(label, hint: hint),
    );
  }
}

class _DialogControllersOwner extends StatefulWidget {
  final List<TextEditingController> controllers;
  final Widget child;

  const _DialogControllersOwner({
    required this.controllers,
    required this.child,
  });

  @override
  State<_DialogControllersOwner> createState() =>
      _DialogControllersOwnerState();
}

class _DialogControllersOwnerState extends State<_DialogControllersOwner> {
  @override
  void dispose() {
    for (final c in widget.controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
