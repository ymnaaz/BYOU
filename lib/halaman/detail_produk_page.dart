import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../main.dart';
import 'rekomendasi_page.dart';

class DetailProdukPage extends StatefulWidget {
  final Map<String, dynamic> product;
  final bool isAccessAllowed;
  final bool hasAnalysis;
  final VoidCallback? onUpgradePremium;
  final VoidCallback? onBackToRekomendasi;

  const DetailProdukPage({
    super.key,
    required this.product,
    this.isAccessAllowed = true,
    this.hasAnalysis = false,
    this.onUpgradePremium,
    this.onBackToRekomendasi,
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
    final shades = (p['allShades'] as List).cast<Map<String, dynamic>>();
    final bool isPersonalized =
        widget.hasAnalysis || (p['isPersonalized'] == true);
    final String whyMatchText = (p['whyMatch'] as String? ?? '').trim();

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
          Container(
            width: double.infinity,
            height: 190,
            decoration: BoxDecoration(
              color: const Color(0xFFFAF7F5),
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: buildProductIllustrationWidget(p['type'] as String),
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

          const Text(
            'Pilihan Shade:',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: CocokinColors.textDark,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: shades.map((sh) {
              final name = sh['name'] as String;
              final hex = sh['hex'] as int;
              final active = _selectedShadeName == name;
              return GestureDetector(
                onTap: () => setState(() => _selectedShadeName = name),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: active ? CocokinColors.bgSoftPink : Colors.white,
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
                      Container(
                        width: 13,
                        height: 13,
                        decoration: BoxDecoration(
                          color: Color(hex),
                          shape: BoxShape.circle,
                        ),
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
