import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../main.dart';
import '../models/product_model.dart';
import '../services/product_matching_helper.dart';
import 'rekomendasi_page.dart';

class DetailProdukPage extends StatefulWidget {
  final Map<String, dynamic> product;
  final bool isAccessAllowed;
  final bool hasAnalysis;
  final AnalysisResultModel? analysisResult;
  final VoidCallback? onUpgradePremium;
  final VoidCallback? onBackToRekomendasi;
  final ValueChanged<Map<String, dynamic>>? onShadeChanged;

  const DetailProdukPage({
    super.key,
    required this.product,
    this.isAccessAllowed = true,
    this.hasAnalysis = false,
    this.analysisResult,
    this.onUpgradePremium,
    this.onBackToRekomendasi,
    this.onShadeChanged,
  });

  @override
  State<DetailProdukPage> createState() => _DetailProdukPageState();
}

class _DetailProdukPageState extends State<DetailProdukPage> {
  late String _selectedShadeName;

  @override
  void initState() {
    super.initState();
    _selectedShadeName = widget.product['shade'] as String;
  }

  @override
  void didUpdateWidget(covariant DetailProdukPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.product['id'] != widget.product['id'] ||
        oldWidget.product['shade'] != widget.product['shade']) {
      _selectedShadeName = widget.product['shade'] as String;
    }
  }

  static const MethodChannel _externalUrlChannel =
      MethodChannel('cocokin/external_url');

  Future<void> _openExternalMarketplaceUrl(
    BuildContext context,
    String storeName,
    String rawUrl,
  ) async {
    final url = rawUrl.trim();
    final uri = Uri.tryParse(url);
    final isValidHttp = uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;

    if (!isValidHttp) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF9E3A3A),
          content: Text(
            'Tautan $storeName tidak valid.',
            style: const TextStyle(fontSize: 12),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    bool opened = false;
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final res = await _externalUrlChannel.invokeMethod<bool>(
          'openExternalUrl',
          {'url': url},
        );
        opened = res == true;
      } catch (_) {
        opened = false;
      }
    } else if (!kIsWeb && Platform.isWindows) {
      try {
        final proc = await Process.run('cmd', ['/c', 'start', '', url]);
        opened = proc.exitCode == 0;
      } catch (_) {
        opened = false;
      }
    }

    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF9E3A3A),
          content: Text(
            'Tidak dapat membuka tautan $storeName di perangkat ini.',
            style: const TextStyle(fontSize: 12),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isAccessAllowed) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: CocokinColors.borderLight),
        ),
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                color: CocokinColors.bgSoftPink,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.lock_outline_rounded,
                color: CocokinColors.primaryMauve,
                size: 24,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Produk Khusus Akses Premium',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: CocokinColors.textDark,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Akun Free hanya dapat mengakses maksimal 2 rekomendasi produk teratas per kategori. Upgrade ke Premium untuk membuka semua produk.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: CocokinColors.textBody,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: widget.onUpgradePremium,
                style: ElevatedButton.styleFrom(
                  backgroundColor: CocokinColors.primaryMauve,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  'Upgrade ke Premium',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: widget.onBackToRekomendasi,
                child: const Text(
                  'Kembali ke Rekomendasi',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: CocokinColors.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final p = widget.product;
    final shades = (p['allShades'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final Map<String, dynamic>? activeShade = shades.isNotEmpty
        ? shades.firstWhere(
            (sh) => (sh['name'] ?? '').toString() == _selectedShadeName,
            orElse: () => shades.first,
          )
        : null;
    final int activeShadeHex = (activeShade?['hex'] as num?)?.toInt() ??
        (p['shadeHex'] as num?)?.toInt() ??
        0xFFB6634B;
    final String activeHexLabel =
        '#${(activeShadeHex & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
    final String activeUndertone =
        (activeShade?['undertone'] ?? '').toString().trim();
    final String activeSkinTone =
        (activeShade?['skinTone'] ?? activeShade?['skin_tone'] ?? '')
            .toString()
            .trim();
    final String recommendedShadeName =
        (p['recommendedShade'] ?? '').toString().trim();
    final bool isPersonalized =
        widget.hasAnalysis || (p['isPersonalized'] == true);
    final String whyMatchText = (isPersonalized && widget.analysisResult != null)
        ? ProductMatchingHelper.buildWhyMatchForShade(
            shadeName: _selectedShadeName,
            shade: activeShade,
            analysis: widget.analysisResult!,
          )
        : (p['whyMatch'] as String? ?? '').trim();

    final String rawShadeImg = activeShade != null
        ? (activeShade['imageUrl'] ?? activeShade['shade_image_url'] ?? '')
            .toString()
            .trim()
        : (p['shadeImageUrl'] ?? '').toString().trim();
    final String activeShadeImageUrl =
        ProductMatchingHelper.isValidHttpImageUrl(rawShadeImg)
            ? rawShadeImg
            : '';
    final String rawParentImg = (p['imageName'] as String? ?? '').trim();
    final String parentProductImageUrl =
        ProductMatchingHelper.isValidHttpImageUrl(rawParentImg)
            ? rawParentImg
            : '';
    final String resolvedDisplayImageUrl = activeShadeImageUrl.isNotEmpty
        ? activeShadeImageUrl
        : parentProductImageUrl;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: CocokinColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          buildProductPrimaryImage(
            imageUrl: resolvedDisplayImageUrl,
            shadeImageUrl: activeShadeImageUrl,
            fallbackProductImageUrl: parentProductImageUrl,
            productType: (p['type'] as String?) ?? 'lip',
            productName: p['name']?.toString(),
            shadeName: _selectedShadeName,
            shadeKey: '${p['id'] ?? p['name']}::$_selectedShadeName',
            height: 190,
            borderRadius: 14,
          ),
          const SizedBox(height: 14),
          Text(
            '${p['brand']} • ${p['category']}'.toUpperCase(),
            style: const TextStyle(
              fontSize: 10.5,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w700,
              color: CocokinColors.primaryMauve,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            p['name'] as String,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: CocokinColors.textDark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            p['priceLabel'] as String,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: CocokinColors.primaryMauve,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            p['description'] as String,
            style: const TextStyle(fontSize: 12.5, color: CocokinColors.textBody),
          ),
          const SizedBox(height: 16),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Pilihan Shade:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: CocokinColors.textDark,
                ),
              ),
              Text(
                '${shades.length} varian',
                style: const TextStyle(
                  fontSize: 11,
                  color: CocokinColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: CocokinColors.bgMain,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: CocokinColors.borderLight),
            ),
            child: Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Color(activeShadeHex),
                    shape: BoxShape.circle,
                    border: Border.all(color: CocokinColors.borderCard),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _selectedShadeName,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: CocokinColors.textDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (activeUndertone.isNotEmpty)
                            'Undertone: $activeUndertone',
                          if (activeSkinTone.isNotEmpty)
                            'Skin Tone: $activeSkinTone',
                          activeHexLabel,
                        ].join(' • '),
                        style: const TextStyle(
                          fontSize: 11,
                          color: CocokinColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isPersonalized &&
                    recommendedShadeName.isNotEmpty &&
                    _selectedShadeName == recommendedShadeName)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: CocokinColors.bgSoftPink,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: const Text(
                      'Rekomendasi',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: CocokinColors.primaryMauve,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: shades.map((sh) {
              final name = (sh['name'] ?? '').toString();
              final hex = (sh['hex'] as num?)?.toInt() ?? 0xFFB6634B;
              final active = _selectedShadeName == name;
              final isRec = isPersonalized &&
                  recommendedShadeName.isNotEmpty &&
                  name == recommendedShadeName;
              return GestureDetector(
                onTap: () {
                  final tappedImg =
                      (sh['imageUrl'] ?? sh['shade_image_url'] ?? '')
                          .toString()
                          .trim();
                  debugPrint(
                    '[ShadeImage] DetailProdukPage Tap Shade | '
                    'product="${p['name']}" | shade="$name" | '
                    'shade_image_url="${tappedImg.isEmpty ? 'NULL' : tappedImg}"',
                  );
                  setState(() => _selectedShadeName = name);
                  widget.onShadeChanged?.call(sh);
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: active ? CocokinColors.bgSoftPink : Colors.white,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: active
                          ? CocokinColors.primaryMauve
                          : CocokinColors.borderCard,
                      width: active ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: Color(hex),
                          shape: BoxShape.circle,
                        ),
                        child: active
                            ? const Icon(
                                Icons.check_rounded,
                                size: 9,
                                color: Colors.white,
                              )
                            : null,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        name,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight:
                              active ? FontWeight.w700 : FontWeight.w500,
                          color: CocokinColors.textDark,
                        ),
                      ),
                      if (isRec) ...[
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.auto_awesome_rounded,
                          size: 11,
                          color: CocokinColors.primaryMauve,
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),

          if (isPersonalized && whyMatchText.isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: CocokinColors.bgSoftPink,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                whyMatchText,
                style: const TextStyle(
                  fontSize: 12,
                  color: CocokinColors.textDark,
                ),
              ),
            ),
            const SizedBox(height: 14),
          ] else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: CocokinColors.bgMain,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: CocokinColors.borderLight),
              ),
              child: Text(
                'Shade dipilih: $_selectedShadeName. Lakukan analisis wajah untuk melihat kecocokan shade dengan warna kulitmu.',
                style: const TextStyle(
                  fontSize: 12,
                  color: CocokinColors.textBody,
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
          const SizedBox(height: 18),
          const Divider(color: CocokinColors.borderLight, height: 1),
          const SizedBox(height: 14),

          const Text(
            'Tautan Pembelian E-Commerce:',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: CocokinColors.textDark,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => _openExternalMarketplaceUrl(
                context,
                'Shopee',
                p['shopeeUrl'] as String? ?? '',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: CocokinColors.primaryMauve,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Beli di Shopee ↗',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () => _openExternalMarketplaceUrl(
                context,
                'Tokopedia',
                p['tokopediaUrl'] as String? ?? '',
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: CocokinColors.textDark,
                side: const BorderSide(color: CocokinColors.borderCard),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Beli di Tokopedia ↗',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
