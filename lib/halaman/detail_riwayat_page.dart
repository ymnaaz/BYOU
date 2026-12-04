import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import '../main.dart';
import '../models/product_model.dart';
import '../services/api_service.dart';
import '../services/premium_access_helper.dart';
import '../services/product_matching_helper.dart';
import '../services/supabase_config.dart';
import 'rekomendasi_page.dart';

/// Halaman Detail Sesi Riwayat Analisis.
/// Menampilkan snapshot lengkap dari satu sesi analisis lampau:
/// foto saat analisis, Skin Tone, Undertone, Personal Color,
/// serta rekomendasi produk & shade milik sesi tersebut.
class DetailRiwayatPage extends StatefulWidget {
  final AnalysisHistorySession session;
  final AccountType accountType;
  final bool isActiveSession;
  final ValueChanged<Map<String, dynamic>>? onSelectProduct;
  final VoidCallback? onUpgradePremium;
  final VoidCallback? onBackToRiwayat;
  final VoidCallback? onUseSessionResult;
  final Future<void> Function()? onDeleteSession;
  final List<Map<String, dynamic>>? initialCatalog;

  const DetailRiwayatPage({
    super.key,
    required this.session,
    this.accountType = AccountType.free,
    this.isActiveSession = false,
    this.onSelectProduct,
    this.onUpgradePremium,
    this.onBackToRiwayat,
    this.onUseSessionResult,
    this.onDeleteSession,
    this.initialCatalog,
  });

  @override
  State<DetailRiwayatPage> createState() => _DetailRiwayatPageState();
}

class _DetailRiwayatPageState extends State<DetailRiwayatPage> {
  late List<Map<String, dynamic>> _catalog;
  late AnalysisHistorySession _session;

  @override
  void initState() {
    super.initState();
    _session = widget.session;
    _catalog = widget.initialCatalog ?? kCatalogProducts;
    if (widget.initialCatalog == null) {
      _loadCatalogAndFreshDetail();
    }
  }

  @override
  void didUpdateWidget(covariant DetailRiwayatPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session.analysisId != widget.session.analysisId) {
      _session = widget.session;
      if (widget.initialCatalog == null) {
        _loadCatalogAndFreshDetail();
      }
    }
  }

  Future<void> _loadCatalogAndFreshDetail() async {
    try {
      final fetched = await ApiService.fetchProducts();
      if (mounted && fetched.isNotEmpty) {
        setState(() => _catalog = fetched);
      }
    } catch (_) {}

    if (SupabaseConfig.clientOrNull != null) {
      final fresh = await ApiService.fetchHistoryDetail(
        analysisId: _session.analysisId,
        email: _session.userEmail,
        localPhotoPath: _session.localPhotoPath,
      );
      if (mounted && fresh != null) {
        setState(() => _session = fresh);
      }
    }
  }

  /// Resolusi referensi produk & shade milik sesi historis terhadap katalog produk.
  /// Mendukung baik UUID produk (`public.products.id`) maupun format lama (`prod-101`).
  List<Map<String, dynamic>> _resolveHistoricalProducts() {
    final byId = <String, Map<String, dynamic>>{};
    for (final p in _catalog) {
      final id = p['id']?.toString() ?? '';
      if (id.isNotEmpty) {
        byId[id] = p;
      }
      final legacyId = p['legacyId'];
      if (legacyId != null) {
        byId['prod-$legacyId'] = p;
      }
    }

    final resolved = <Map<String, dynamic>>[];
    for (final ref in _session.recommendations) {
      final base = byId[ref.productId];
      if (base != null) {
        final copy = Map<String, dynamic>.from(base);
        final resolvedShadeName =
            ref.shadeName.isNotEmpty ? ref.shadeName : (copy['shade'] ?? '');
        copy['shade'] = resolvedShadeName;
        copy['shadeHex'] = ref.shadeHex;
        copy['historicalScore'] = ref.score;
        copy['historicalRanking'] = ref.ranking;

        final shades = (copy['allShades'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        final matchedShade = shades.firstWhere(
          (s) =>
              (s['name'] ?? '').toString().trim().toLowerCase() ==
              resolvedShadeName.toString().trim().toLowerCase(),
          orElse: () => <String, dynamic>{},
        );
        final matchedImg =
            (matchedShade['imageUrl'] ?? matchedShade['shade_image_url'] ?? '')
                .toString()
                .trim();
        if (ProductMatchingHelper.isValidHttpImageUrl(matchedImg)) {
          copy['shadeImageUrl'] = matchedImg;
        } else {
          copy.remove('shadeImageUrl');
        }
        resolved.add(copy);
      }
    }
    return resolved;
  }

  Widget _buildSessionPhoto() {
    final url = _session.photoUrl;
    final localPath = _session.localPhotoPath;

    Widget buildLocalOrPlaceholder() {
      if (!kIsWeb && localPath != null && localPath.isNotEmpty) {
        final file = File(localPath);
        if (file.existsSync()) {
          return Image.file(
            file,
            fit: BoxFit.cover,
            width: double.infinity,
            height: 220,
          );
        }
      }
      return Container(
        width: double.infinity,
        height: 150,
        color: CocokinColors.bgSoftPink,
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.photo_camera_front_outlined,
              size: 38,
              color: CocokinColors.primaryMauve,
            ),
            SizedBox(height: 8),
            Text(
              'Foto analisis tidak tersedia pada sesi ini',
              style: TextStyle(
                fontSize: 12,
                color: CocokinColors.textBody,
              ),
            ),
          ],
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          border: Border.all(color: CocokinColors.borderCard),
          borderRadius: BorderRadius.circular(16),
        ),
        child: (url != null &&
                (url.startsWith('http://') || url.startsWith('https://')))
            ? Image.network(
                url,
                fit: BoxFit.cover,
                width: double.infinity,
                height: 220,
                errorBuilder: (_, __, ___) => buildLocalOrPlaceholder(),
              )
            : buildLocalOrPlaceholder(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = _session;
    final historicalProducts = _resolveHistoricalProducts();
    final visibleProducts = filterProductsByAccountType(
      historicalProducts,
      accountType: widget.accountType,
      maxPerCategory: 2,
    );
    final hiddenCount = historicalProducts.length - visibleProducts.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'DETAIL RIWAYAT ANALISIS',
          style: TextStyle(
            fontSize: 10.5,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w700,
            color: CocokinColors.primaryMauve,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Snapshot Sesi Analisis',
          style: TextStyle(
            fontSize: 21,
            height: 1.25,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: CocokinColors.bgSoftPink,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                s.createdAt,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: CocokinColors.textDark,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'ID: ${s.analysisId}',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: CocokinColors.textMuted,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // 1. Foto saat analisis
        _buildSessionPhoto(),
        const SizedBox(height: 16),

        // 2. Skin Tone & Undertone saat sesi ini
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                label: 'Skin Tone',
                value: s.skinTone,
                hex: s.skinToneHex,
                highlight: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildStatCard(
                label: 'Undertone',
                value: s.undertone,
                hex: s.undertoneHex,
                highlight: false,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 3. Personal Color (menghormati batasan Free vs Premium)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: CocokinColors.borderCard),
          ),
          child: widget.accountType == AccountType.premium
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Personal Color',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: CocokinColors.textMuted,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3E5D8),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: const Text(
                            'Premium',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: CocokinColors.primaryMauve,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s.personalColor,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: CocokinColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s.summary,
                      style: const TextStyle(
                        fontSize: 12,
                        color: CocokinColors.textBody,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        for (final item in s.palette)
                          Expanded(
                            child: Container(
                              height: 36,
                              margin: const EdgeInsets.only(right: 8),
                              decoration: BoxDecoration(
                                color: Color((item['hex'] as num).toInt()),
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Personal Color',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: CocokinColors.textMuted,
                          ),
                        ),
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 16,
                          color: CocokinColors.primaryMauve,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Upgrade ke Premium untuk melihat Personal Color sesi ini',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: CocokinColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: widget.onUpgradePremium,
                        icon: const Icon(Icons.lock_open_rounded, size: 15),
                        label: const Text(
                          'Upgrade ke Premium',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: CocokinColors.primaryMauve,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 18),

        // 4. Rekomendasi produk & shade milik sesi analisis ini
        const Text(
          'Rekomendasi Saat Analisis Ini',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Daftar produk & shade yang disimpan khusus untuk sesi analisis ini.',
          style: TextStyle(fontSize: 12, color: CocokinColors.textBody),
        ),
        const SizedBox(height: 12),

        if (visibleProducts.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: CocokinColors.borderLight),
            ),
            child: const Text(
              'Belum ada referensi rekomendasi tersimpan untuk sesi analisis ini.',
              style: TextStyle(fontSize: 12, color: CocokinColors.textBody),
            ),
          )
        else
          for (final prod in visibleProducts) ...[
            GestureDetector(
              onTap: widget.onSelectProduct != null
                  ? () => widget.onSelectProduct!(prod)
                  : null,
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: CocokinColors.borderCard),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Color(
                          (prod['shadeHex'] as num?)?.toInt() ?? 0xFFB6634B,
                        ),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: CocokinColors.borderLight,
                          width: 1.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${prod['brand']} • ${prod['name']}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: CocokinColors.textDark,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Shade: ${prod['shade']} • ${prod['category']}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: CocokinColors.textBody,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: CocokinColors.primaryMauve,
                    ),
                  ],
                ),
              ),
            ),
          ],

        if (hiddenCount > 0 && widget.accountType == AccountType.free)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 4, bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: CocokinColors.bgSoftPink,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: CocokinColors.borderCard),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '+$hiddenCount rekomendasi lainnya terkunci di akun Free',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: CocokinColors.textDark,
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: widget.onUpgradePremium,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: CocokinColors.primaryMauve,
                      side: const BorderSide(color: CocokinColors.primaryMauve),
                    ),
                    child: const Text(
                      'Buka Semua Rekomendasi Sesi Ini',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          ),

        const SizedBox(height: 14),

        if (widget.onUseSessionResult != null) ...[
          SizedBox(
            width: double.infinity,
            child: widget.isActiveSession
                ? Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF3EC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFB7D6BF)),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.check_circle_outline_rounded,
                          size: 16,
                          color: Color(0xFF2E6B3E),
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Sedang Digunakan sebagai Hasil Analisis Aktif',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF2E6B3E),
                          ),
                        ),
                      ],
                    ),
                  )
                : ElevatedButton.icon(
                    onPressed: widget.onUseSessionResult,
                    icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                    label: const Text(
                      'Gunakan Hasil Analisis Ini untuk Rekomendasi',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: CocokinColors.primaryMauve,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 12),
        ],

        const SizedBox(height: 4),
        if (widget.onBackToRiwayat != null)
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: widget.onBackToRiwayat,
              style: OutlinedButton.styleFrom(
                foregroundColor: CocokinColors.textDark,
                side: const BorderSide(color: CocokinColors.borderCard),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Kembali ke Daftar Riwayat',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        if (widget.onDeleteSession != null) ...[
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    backgroundColor: CocokinColors.bgMain,
                    title: const Text(
                      'Hapus Riwayat Analisis?',
                      style: TextStyle(
                        fontFamily: 'Georgia',
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF9E3A3A),
                      ),
                    ),
                    content: Text(
                      'Sesi analisis pada ${s.createdAt} akan dihapus secara permanen.',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: CocokinColors.textBody,
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text(
                          'Batal',
                          style: TextStyle(color: CocokinColors.textDark),
                        ),
                      ),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF9E3A3A),
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Hapus'),
                      ),
                    ],
                  ),
                );
                if (confirmed == true) {
                  await widget.onDeleteSession!();
                }
              },
              icon: const Icon(Icons.delete_outline_rounded, size: 17),
              label: const Text(
                'Hapus Sesi Riwayat Ini',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF9E3A3A),
                side: const BorderSide(color: Color(0xFFE2B3B3)),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildStatCard({
    required String label,
    required String value,
    required int hex,
    required bool highlight,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      decoration: BoxDecoration(
        color: highlight ? CocokinColors.bgSoftPink : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: CocokinColors.borderCard),
      ),
      child: Column(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: Color(hex),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: CocokinColors.textDark,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: CocokinColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
