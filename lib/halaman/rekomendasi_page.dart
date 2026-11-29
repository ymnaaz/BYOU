import 'package:flutter/material.dart';
import '../main.dart';
import '../models/product_model.dart';
import '../services/api_service.dart';
import '../services/premium_access_helper.dart';
import '../services/product_matching_helper.dart';

const List<Map<String, dynamic>> kCatalogProducts = [
  {
    'id': 'prod-1',
    'name': 'Lip Cream',
    'brand': 'Make Over',
    'shade': 'Warm Teracotta',
    'shadeHex': 0xFFB6634B,
    'price': 45000,
    'priceLabel': 'Rp45.000',
    'category': 'Lip Product',
    'type': 'lip',
    'description':
        'Lip cream bertekstur velvet lembut dengan warna kaya pigmen yang menyatu alami di bibir tanpa membuat kering.',
    'whyMatch': '',
    'allShades': [
      {
        'name': 'Warm Teracotta',
        'hex': 0xFFB6634B,
        'skinTone': 'Medium, Deep',
        'undertone': 'Warm',
        'personalColor': 'Warm Autumn',
      },
      {
        'name': 'Caramel Nude',
        'hex': 0xFFC6846D,
        'skinTone': 'Light, Medium',
        'undertone': 'Warm',
        'personalColor': 'Warm Spring',
      },
      {
        'name': 'Dusty Rose',
        'hex': 0xFFB86B79,
        'skinTone': 'Light, Medium',
        'undertone': 'Cool',
        'personalColor': 'Cool Summer, Cool Winter',
      },
    ],
    'shopeeUrl': 'https://shopee.co.id/search?keyword=lip%20cream%20warm%20terracotta',
    'tokopediaUrl': 'https://www.tokopedia.com/search?st=product&q=lip%20cream%20terracotta',
  },
  {
    'id': 'prod-2',
    'name': 'Blush',
    'brand': 'Emina',
    'shade': 'Peach Sun',
    'shadeHex': 0xFFDE876B,
    'price': 55000,
    'priceLabel': 'Rp55.000',
    'category': 'Blush',
    'type': 'blush',
    'description':
        'Pressed powder blush dengan pigmen halus yang memberikan rona pipi alami sepanjang hari.',
    'whyMatch': '',
    'allShades': [
      {
        'name': 'Peach Sun',
        'hex': 0xFFDE876B,
        'skinTone': 'Light, Medium',
        'undertone': 'Warm',
        'personalColor': 'Warm Autumn, Warm Spring',
      },
      {
        'name': 'Soft Mauve',
        'hex': 0xFFCFA0A8,
        'skinTone': 'Light, Medium',
        'undertone': 'Cool',
        'personalColor': 'Cool Summer',
      },
      {
        'name': 'Plum Berry',
        'hex': 0xFF9C3D61,
        'skinTone': 'Medium, Deep',
        'undertone': 'Cool',
        'personalColor': 'Cool Winter',
      },
    ],
    'shopeeUrl': 'https://shopee.co.id/search?keyword=blush%20peach%20sun',
    'tokopediaUrl': 'https://www.tokopedia.com/search?st=product&q=blush%20peach',
  },
  {
    'id': 'prod-3',
    'name': 'Eye Shadow',
    'brand': 'Luxcrime',
    'shade': 'Brown Earth',
    'shadeHex': 0xFF8C624C,
    'price': 125000,
    'priceLabel': 'Rp125.000',
    'category': 'Eye Makeup',
    'type': 'eyeshadow',
    'description':
        'Palet eyeshadow 9 warna dengan kombinasi matte dan shimmer berpigmen lembut untuk tampilan harian maupun acara.',
    'whyMatch': '',
    'allShades': [
      {
        'name': 'Brown Earth',
        'hex': 0xFF8C624C,
        'skinTone': 'Medium, Deep',
        'undertone': 'Warm',
        'personalColor': 'Warm Autumn',
      },
      {
        'name': 'Cool Taupe',
        'hex': 0xFF8E7B82,
        'skinTone': 'Light, Medium',
        'undertone': 'Cool',
        'personalColor': 'Cool Summer, Cool Winter',
      },
      {
        'name': 'Honey Champagne',
        'hex': 0xFFD9B282,
        'skinTone': 'Light, Medium',
        'undertone': 'Warm',
        'personalColor': 'Warm Spring',
      },
    ],
    'shopeeUrl': 'https://shopee.co.id/search?keyword=eyeshadow%20palette%20brown',
    'tokopediaUrl': 'https://www.tokopedia.com/search?st=product&q=eyeshadow%20palette%20brown',
  },
  {
    'id': 'prod-4',
    'name': 'Mesh Cushion',
    'brand': 'Somethinc',
    'shade': 'W02 Warm Sand',
    'shadeHex': 0xFFD9AF8B,
    'price': 145000,
    'priceLabel': 'Rp145.000',
    'category': 'Complexion',
    'type': 'cushion',
    'description':
        'Cushion ringan dengan coverage medium-to-full yang meratakan warna kulit secara natural.',
    'whyMatch': '',
    'allShades': [
      {
        'name': 'W02 Warm Sand',
        'hex': 0xFFD9AF8B,
        'skinTone': 'Medium',
        'undertone': 'Warm',
        'personalColor': 'Warm Autumn, Warm Spring',
      },
      {
        'name': 'C01 Cool Ivory',
        'hex': 0xFFECD1C2,
        'skinTone': 'Light',
        'undertone': 'Cool',
        'personalColor': 'Cool Summer',
      },
      {
        'name': 'D03 Deep Cocoa',
        'hex': 0xFF6B483B,
        'skinTone': 'Deep',
        'undertone': 'Cool',
        'personalColor': 'Cool Winter',
      },
    ],
    'shopeeUrl': 'https://shopee.co.id/search?keyword=cushion%20warm%20sand',
    'tokopediaUrl': 'https://www.tokopedia.com/search?st=product&q=cushion%20warm%20sand',
  },
];

class RekomendasiPage extends StatefulWidget {
  final AnalysisResultModel? analysisResult;
  final AccountType accountType;
  final ValueChanged<Map<String, dynamic>> onSelectProduct;
  final VoidCallback? onUpgradePremium;
  final VoidCallback? onStartAnalysis;
  final ValueChanged<List<Map<String, dynamic>>>? onRankedProductsLoaded;
  final List<Map<String, dynamic>>? initialCatalog;

  const RekomendasiPage({
    super.key,
    this.analysisResult,
    this.accountType = AccountType.free,
    required this.onSelectProduct,
    this.onUpgradePremium,
    this.onStartAnalysis,
    this.onRankedProductsLoaded,
    this.initialCatalog,
  });

  @override
  State<RekomendasiPage> createState() => _RekomendasiPageState();
}

class _RekomendasiPageState extends State<RekomendasiPage> {
  String _selectedCat = 'Semua';
  String _selectedPriceRange = 'all';
  late List<Map<String, dynamic>> _rawProducts;
  late List<Map<String, dynamic>> _products;

  final List<String> _categories = [
    'Semua',
    'Complexion',
    'Eye Makeup',
    'Blush',
    'Lip Product',
  ];

  final List<Map<String, dynamic>> _priceRanges = [
    {'id': 'all', 'label': 'Semua Harga', 'min': 0, 'max': 999999},
    {'id': 'under50', 'label': '< Rp50rb', 'min': 0, 'max': 50000},
    {'id': '50to100', 'label': 'Rp50rb - 100rb', 'min': 50000, 'max': 100000},
    {'id': 'above100', 'label': '> Rp100rb', 'min': 100001, 'max': 999999},
  ];

  @override
  void initState() {
    super.initState();
    _rawProducts = widget.initialCatalog ?? kCatalogProducts;
    _products = ProductMatchingHelper.evaluateCatalogProducts(
      _rawProducts,
      analysis: widget.analysisResult,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.onRankedProductsLoaded?.call(_products);
      }
    });
    if (widget.initialCatalog == null) {
      _loadProductsFromBackend();
    }
  }

  @override
  void didUpdateWidget(covariant RekomendasiPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldA = oldWidget.analysisResult;
    final newA = widget.analysisResult;
    final analysisChanged = (oldA == null) != (newA == null) ||
        (oldA != null &&
            newA != null &&
            (oldA.analysisId != newA.analysisId ||
                oldA.skinTone != newA.skinTone ||
                oldA.undertone != newA.undertone ||
                oldA.personalColor != newA.personalColor));

    if (analysisChanged) {
      _reEvaluateCatalog();
    }
  }

  void _reEvaluateCatalog() {
    final evaluated = ProductMatchingHelper.evaluateCatalogProducts(
      _rawProducts,
      analysis: widget.analysisResult,
    );
    setState(() => _products = evaluated);
    widget.onRankedProductsLoaded?.call(evaluated);
  }

  Future<void> _loadProductsFromBackend() async {
    // Ambil katalog penuh pada kategori terpilih agar scoring +3/+2/+2 dapat mengevaluasi
    // semua produk & memilih shade terbaik untuk setiap produk induk.
    final fetched = await ApiService.fetchProducts(
      category: _selectedCat,
    );
    if (mounted && fetched.isNotEmpty) {
      _rawProducts = fetched;
      final evaluated = ProductMatchingHelper.evaluateCatalogProducts(
        _rawProducts,
        analysis: widget.analysisResult,
      );
      setState(() => _products = evaluated);
      widget.onRankedProductsLoaded?.call(evaluated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasAnalysis = widget.analysisResult != null;
    final activeRange = _priceRanges.firstWhere(
      (r) => r['id'] == _selectedPriceRange,
      orElse: () => _priceRanges.first,
    );

    final filteredAll = _products.where((p) {
      final matchCat =
          _selectedCat == 'Semua' || p['category'] == _selectedCat;
      final price = p['price'] as int;
      final matchPrice =
          price >= (activeRange['min'] as int) &&
          price <= (activeRange['max'] as int);
      return matchCat && matchPrice;
    }).toList();

    // Pembatasan akses berdasarkan tipe akun (Free: maks 2 produk/kategori, Premium: semua)
    final visibleProducts = filterProductsByAccountType(
      filteredAll,
      accountType: widget.accountType,
      maxPerCategory: 2,
    );
    final hiddenCount = filteredAll.length - visibleProducts.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // State A (belum ada analisis) vs State B (sudah ada analisis)
        if (hasAnalysis)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: CocokinColors.bgSoftPink,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: CocokinColors.borderCard),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: Color(widget.analysisResult!.skinToneHex),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: Color(widget.analysisResult!.undertoneHex),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    widget.accountType == AccountType.premium
                        ? 'Cocok untuk: Kulit ${widget.analysisResult!.skinTone} • ${widget.analysisResult!.undertone} • ${widget.analysisResult!.personalColor}'
                        : 'Cocok untuk: Kulit ${widget.analysisResult!.skinTone} • ${widget.analysisResult!.undertone} Undertone',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: CocokinColors.textDark,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: CocokinColors.borderCard),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.palette_outlined,
                  size: 18,
                  color: CocokinColors.primaryMauve,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Menampilkan katalog umum. Lakukan analisis wajah untuk rekomendasi shade yang sesuai warna kulitmu.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: CocokinColors.textBody,
                      height: 1.35,
                    ),
                  ),
                ),
                if (widget.onStartAnalysis != null) ...[
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: widget.onStartAnalysis,
                    style: TextButton.styleFrom(
                      foregroundColor: CocokinColors.primaryMauve,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      minimumSize: Size.zero,
                    ),
                    child: const Text(
                      'Analisis',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

        Text(
          hasAnalysis
              ? 'Temukan makeup produk\nyang cocok untukmu!'
              : 'Katalog Produk\nMakeup COCOKIN',
          style: const TextStyle(
            fontSize: 21,
            height: 1.25,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          hasAnalysis
              ? 'Rekomendasi produk & shade berdasarkan hasil analisismu dan rentang harga.'
              : 'Jelajahi koleksi produk makeup dan beragam pilihan shade yang tersedia.',
          style: const TextStyle(fontSize: 12.5, color: CocokinColors.textBody),
        ),
        const SizedBox(height: 14),

        // Pill Kategori
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _categories.map((cat) {
            final active = _selectedCat == cat;
            return GestureDetector(
              onTap: () {
                setState(() => _selectedCat = cat);
                if (widget.initialCatalog == null) {
                  _loadProductsFromBackend();
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: active ? CocokinColors.primaryMauve : Colors.white,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: active
                        ? CocokinColors.primaryMauve
                        : CocokinColors.borderCard,
                  ),
                ),
                child: Text(
                  cat,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: active ? Colors.white : CocokinColors.textBody,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),

        // Filter Range Harga (Budget)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: CocokinColors.borderLight),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Rentang Harga (Budget):',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: CocokinColors.textDark,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _priceRanges.map((r) {
                  final active = _selectedPriceRange == r['id'];
                  return GestureDetector(
                    onTap: () =>
                        setState(() => _selectedPriceRange = r['id'] as String),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? CocokinColors.bgSoftPink
                            : CocokinColors.bgMain,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: active
                              ? CocokinColors.primaryMauve
                              : CocokinColors.borderCard,
                        ),
                      ),
                      child: Text(
                        r['label'] as String,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: active
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: CocokinColors.textDark,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),
        const Divider(color: CocokinColors.borderLight, height: 1),
        const SizedBox(height: 14),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              hasAnalysis ? 'Rekomendasi untukmu' : 'Daftar Produk',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: CocokinColors.textDark,
              ),
            ),
            const Text(
              'Ketuk produk untuk detail',
              style: TextStyle(
                fontSize: 11,
                color: CocokinColors.textMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        if (visibleProducts.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: CocokinColors.borderLight),
            ),
            child: Column(
              children: [
                const Text(
                  'Belum ada produk pada filter harga ini.',
                  style: TextStyle(fontSize: 12.5, color: CocokinColors.textBody),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _selectedCat = 'Semua';
                      _selectedPriceRange = 'all';
                    });
                    if (widget.initialCatalog == null) {
                      _loadProductsFromBackend();
                    }
                  },
                  child: const Text('Reset Filter'),
                ),
              ],
            ),
          )
        else ...[
          for (final item in visibleProducts) ...[
            _buildProductCard(item, hasAnalysis: hasAnalysis),
            const SizedBox(height: 14),
          ],
          if (widget.accountType == AccountType.free && hiddenCount > 0)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: CocokinColors.bgSoftPink,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: CocokinColors.borderCard),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.lock_outline_rounded,
                        size: 16,
                        color: CocokinColors.primaryMauve,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          hasAnalysis
                              ? 'Tersedia $hiddenCount rekomendasi produk lainnya'
                              : 'Tersedia $hiddenCount produk lainnya di katalog',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: CocokinColors.textDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Akun Free menampilkan maksimal 2 produk per kategori. Upgrade ke Premium untuk melihat seluruh daftar produk.',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: CocokinColors.textBody,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: widget.onUpgradePremium,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: CocokinColors.primaryMauve,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'Upgrade ke Premium',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildProductCard(
    Map<String, dynamic> item, {
    required bool hasAnalysis,
  }) {
    final shadeCount = (item['allShades'] as List? ?? const []).length;
    final matchScore = (item['matchScore'] as num?)?.toInt();

    return GestureDetector(
      onTap: () => widget.onSelectProduct(item),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: CocokinColors.borderLight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              height: 165,
              decoration: BoxDecoration(
                color: const Color(0xFFFAF7F5),
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: buildProductIllustrationWidget(item['type'] as String),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    item['name'] as String,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1F1614),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  item['brand'] as String,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: CocokinColors.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: Color(
                      (item['shadeHex'] as num?)?.toInt() ?? 0xFFB6634B,
                    ),
                    shape: BoxShape.circle,
                    border: Border.all(color: CocokinColors.borderCard),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    hasAnalysis
                        ? 'Shade Terbaik: ${item['shade']}'
                        : '${item['shade']} ($shadeCount pilihan shade)',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: CocokinColors.textMuted,
                    ),
                  ),
                ),
                if (hasAnalysis && matchScore != null && matchScore > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: CocokinColors.bgSoftPink,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      'Cocok • $matchScore/7',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: CocokinColors.primaryMauve,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  item['priceLabel'] as String,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: CocokinColors.primaryMauve,
                  ),
                ),
                const Text(
                  'Lihat Detail →',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: CocokinColors.textBody,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Widget buildProductIllustrationWidget(String type) {
  if (type == 'lip') {
    return SizedBox(
      width: 110,
      height: 120,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.rotate(
            angle: -0.4,
            child: Container(
              width: 65,
              height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFFBA6650),
                borderRadius: BorderRadius.circular(24),
              ),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 16,
                    height: 26,
                    decoration: const BoxDecoration(
                      color: Color(0xFFB25944),
                      borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
                    ),
                  ),
                  Container(
                    width: 22,
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF2DDD0),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 4),
              Container(
                width: 22,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFEBD2C3),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  if (type == 'blush') {
    return Container(
      width: 106,
      height: 106,
      decoration: const BoxDecoration(
        color: Color(0xFFD5B8A3),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Container(
        width: 78,
        height: 78,
        decoration: const BoxDecoration(
          color: Color(0xFFE08B70),
          shape: BoxShape.circle,
        ),
      ),
    );
  }

  if (type == 'cushion') {
    return Container(
      width: 108,
      height: 108,
      decoration: BoxDecoration(
        color: const Color(0xFFEBD6C8),
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFCBB09E), width: 3),
      ),
      alignment: Alignment.center,
      child: Container(
        width: 76,
        height: 76,
        decoration: const BoxDecoration(
          color: Color(0xFFD9AF8B),
          shape: BoxShape.circle,
        ),
      ),
    );
  }

  final pans = [
    const Color(0xFFD9B89C),
    const Color(0xFFC49A7B),
    const Color(0xFFE5CBB5),
    const Color(0xFFCE9F7C),
    const Color(0xFFB88766),
    const Color(0xFF9B6B4F),
    const Color(0xFFB3856A),
    const Color(0xFF9A694F),
    const Color(0xFF7E523C),
  ];

  return Container(
    width: 112,
    height: 112,
    padding: const EdgeInsets.all(8),
    decoration: BoxDecoration(
      color: const Color(0xFF6F4937),
      borderRadius: BorderRadius.circular(8),
    ),
    child: GridView.count(
      crossAxisCount: 3,
      mainAxisSpacing: 5,
      crossAxisSpacing: 5,
      physics: const NeverScrollableScrollPhysics(),
      children: pans
          .map(
            (c) => Container(
              decoration: BoxDecoration(
                color: c,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          )
          .toList(),
    ),
  );
}
