import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cocokin/halaman/detail_produk_page.dart';
import 'package:cocokin/halaman/rekomendasi_page.dart';
import 'package:cocokin/models/product_model.dart';
import 'package:cocokin/services/api_service.dart';
import 'package:cocokin/services/premium_access_helper.dart';
import 'package:cocokin/services/product_matching_helper.dart';

void main() {
  final sampleMultiShadeCatalog = <Map<String, dynamic>>[
    {
      'id': 'prod-lip-1',
      'name': 'Velvet Lip Cream',
      'brand': 'Brand X',
      'shade': '01 Dusty Rose',
      'shadeHex': 0xFFB86B79,
      'price': 85000,
      'priceLabel': 'Rp85.000',
      'category': 'Lip Product',
      'type': 'lip',
      'description': 'Lip cream ringan bertekstur velvet dengan 4 pilihan shade.',
      'whyMatch': '',
      'imageName': 'https://example.com/brandx_lip_default.jpg',
      'allShades': [
        {
          'id': 'sh-1',
          'name': '01 Dusty Rose',
          'hex': 0xFFB86B79,
          'skinTone': 'Light, Medium',
          'undertone': 'Cool',
          'personalColor': 'Cool Summer',
          'imageUrl': 'https://example.com/brandx_01_dusty_rose.jpg',
        },
        {
          'id': 'sh-2',
          'name': '02 Terracotta',
          'hex': 0xFFB6634B,
          'skinTone': 'Medium, Deep',
          'undertone': 'Warm',
          'personalColor': 'Warm Autumn',
          'imageUrl': 'https://example.com/brandx_02_terracotta.jpg',
        },
        {
          'id': 'sh-3',
          'name': '03 Nude Brown',
          'hex': 0xFFA47551,
          'skinTone': 'Medium',
          'undertone': 'Neutral',
          'personalColor': 'Warm Autumn, Cool Summer',
          'imageUrl': 'https://example.com/brandx_03_nude_brown.jpg',
        },
        {
          'id': 'sh-4',
          'name': '04 Deep Red',
          'hex': 0xFF8C1D2C,
          'skinTone': 'Medium, Deep',
          'undertone': 'Cool',
          'personalColor': 'Cool Winter',
          'imageUrl': 'https://example.com/brandx_04_deep_red.jpg',
        },
      ],
      'shopeeUrl': 'https://shopee.co.id/search?keyword=Brand%20X%20Velvet%20Lip%20Cream',
      'tokopediaUrl': 'https://www.tokopedia.com/search?st=product&q=Brand%20X%20Velvet%20Lip%20Cream',
    },
    {
      'id': 'prod-blush-2',
      'name': 'Silky Blush',
      'brand': 'Brand Y',
      'shade': '01 Rosy Pink',
      'shadeHex': 0xFFE5989B,
      'price': 65000,
      'priceLabel': 'Rp65.000',
      'category': 'Blush',
      'type': 'blush',
      'description': 'Blush lembut dengan 2 pilihan shade.',
      'whyMatch': '',
      'imageName': 'https://example.com/brandy_blush_default.jpg',
      'allShades': [
        {
          'id': 'sh-b1',
          'name': '01 Rosy Pink',
          'hex': 0xFFE5989B,
          'skinTone': 'Light, Medium',
          'undertone': 'Cool',
          'personalColor': 'Cool Summer',
          'imageUrl': 'https://example.com/brandy_01_rosy_pink.jpg',
        },
        {
          'id': 'sh-b2',
          'name': '02 Warm Peach',
          'hex': 0xFFE2725B,
          'skinTone': 'Medium',
          'undertone': 'Warm',
          'personalColor': 'Warm Spring',
          'imageUrl': 'https://example.com/brandy_02_warm_peach.jpg',
        },
      ],
      'shopeeUrl': 'https://shopee.co.id/search?keyword=Brand%20Y%20Silky%20Blush',
      'tokopediaUrl': 'https://www.tokopedia.com/search?st=product&q=Brand%20Y%20Silky%20Blush',
    },
  ];

  const coolSummerAnalysis = AnalysisResultModel(
    analysisId: 'anl_cool_summer',
    skinTone: 'Light',
    skinToneHex: 0xFFD9AE94,
    undertone: 'Cool',
    undertoneHex: 0xFFE8C7C8,
    personalColor: 'Cool Summer',
  );

  group('ONE PRODUCT, MULTIPLE SHADES — Foto Per Shade & Interaksi Kartu', () {
    test('ApiService.mapSupabaseProductRow memetakan shade_image_url untuk setiap shade', () {
      final mapped = ApiService.mapSupabaseProductRow({
        'id': '11111111-1111-4111-8111-111111111111',
        'legacy_id': 125,
        'name': 'ESQA Wonder Crush Serum Liquid Blush',
        'brand': 'ESQA',
        'category': 'Blush',
        'product_type': 'blush',
        'description': 'Liquid blush.',
        'price': 125000,
        'image_url': 'https://example.com/esqa_main.jpg',
        'shades': [
          {
            'id': '22222222-2222-4222-8222-222222222221',
            'name': 'Cheeky Wink',
            'color_hex': '#E38271',
            'skin_tone': 'Light, Medium',
            'undertone': 'Warm',
            'personal_color': 'Warm Spring',
            'shade_image_url': 'https://example.com/esqa_cheeky_wink.jpg',
            'sort_order': 1,
          },
          {
            'id': '22222222-2222-4222-8222-222222222222',
            'name': 'Icons Only',
            'color_hex': '#E57B94',
            'skin_tone': 'Light, Medium',
            'undertone': 'Cool',
            'personal_color': 'Cool Summer',
            'shade_image_url': 'https://example.com/esqa_icons_only.jpg',
            'sort_order': 2,
          },
        ],
      });

      final shades = (mapped['allShades'] as List).cast<Map<String, dynamic>>();
      expect(shades[0]['imageUrl'], 'https://example.com/esqa_cheeky_wink.jpg');
      expect(shades[1]['imageUrl'], 'https://example.com/esqa_icons_only.jpg');
      expect(mapped['shadeImageUrl'], 'https://example.com/esqa_cheeky_wink.jpg');
    });

    testWidgets('Menggeser/memilih shade mengubah foto utama kartu produk tanpa memengaruhi produk lain', (tester) async {
      Map<String, dynamic>? selectedForDetail;
      final persistedShades = <String, Map<String, dynamic>>{};

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: RekomendasiPage(
                analysisResult: coolSummerAnalysis,
                accountType: AccountType.premium,
                initialCatalog: sampleMultiShadeCatalog,
                selectedShadesByProductId: persistedShades,
                onShadeSelected: (k, s) => persistedShades[k] = s,
                onSelectProduct: (prod) => selectedForDetail = prod,
              ),
            ),
          ),
        ),
      );

      // 1. Satu kartu per produk (tidak diduplikasi per shade)
      expect(find.text('Velvet Lip Cream'), findsOneWidget);
      expect(find.text('Silky Blush'), findsOneWidget);

      // 2. Foto awal mengikuti shade rekomendasi (01 Dusty Rose & 01 Rosy Pink)
      expect(
        find.byKey(const ValueKey<String>('https://example.com/brandx_01_dusty_rose.jpg')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('https://example.com/brandy_01_rosy_pink.jpg')),
        findsOneWidget,
      );
      expect(find.text('Shade Terbaik: 01 Dusty Rose'), findsOneWidget);

      // 3. Pilih shade 02 Terracotta pada produk pertama
      await tester.ensureVisible(find.text('02 Terracotta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('02 Terracotta'));
      await tester.pumpAndSettle();

      // Foto produk pertama HARUS berubah ke URL 02 Terracotta
      expect(
        find.byKey(const ValueKey<String>('https://example.com/brandx_02_terracotta.jpg')),
        findsOneWidget,
      );
      expect(find.text('Shade Dipilih: 02 Terracotta'), findsOneWidget);
      expect(find.textContaining('#B6634B'), findsOneWidget);

      // Produk kedua TIDAK ikut berubah!
      expect(
        find.byKey(const ValueKey<String>('https://example.com/brandy_01_rosy_pink.jpg')),
        findsOneWidget,
      );
      expect(find.text('Shade Terbaik: 01 Rosy Pink'), findsOneWidget);

      // 4. Ketuk Lihat Detail -> shade & URL foto shade diteruskan ke DetailProdukPage
      await tester.ensureVisible(find.text('Lihat Detail →').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lihat Detail →').first);
      await tester.pump();
      expect(selectedForDetail, isNotNull);
      expect(selectedForDetail!['id'], 'prod-lip-1');
      expect(selectedForDetail!['shade'], '02 Terracotta');
      expect(
        selectedForDetail!['shadeImageUrl'],
        'https://example.com/brandx_02_terracotta.jpg',
      );
    });

    testWidgets('DetailProdukPage menampilkan foto shade terpilih dan mengganti foto saat shade diganti', (tester) async {
      final passedProduct = Map<String, dynamic>.from(sampleMultiShadeCatalog.first)
        ..['shade'] = '02 Terracotta'
        ..['shadeHex'] = 0xFFB6634B
        ..['shadeImageUrl'] = 'https://example.com/brandx_02_terracotta.jpg'
        ..['recommendedShade'] = '01 Dusty Rose'
        ..['isPersonalized'] = true;

      Map<String, dynamic>? updatedShadeFromDetail;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: DetailProdukPage(
                product: passedProduct,
                hasAnalysis: true,
                analysisResult: coolSummerAnalysis,
                onShadeChanged: (s) => updatedShadeFromDetail = s,
              ),
            ),
          ),
        ),
      );

      // Foto awal sesuai shade terpilih dari kartu (02 Terracotta)
      expect(
        find.byKey(const ValueKey<String>('https://example.com/brandx_02_terracotta.jpg')),
        findsOneWidget,
      );
      expect(find.textContaining('Undertone: Warm'), findsOneWidget);
      expect(find.text('Beli di Shopee ↗'), findsOneWidget);
      expect(find.text('Beli di Tokopedia ↗'), findsOneWidget);

      // Ganti ke shade 01 Dusty Rose -> foto ikut berubah ke URL Dusty Rose
      await tester.ensureVisible(find.text('01 Dusty Rose'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('01 Dusty Rose'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('https://example.com/brandx_01_dusty_rose.jpg')),
        findsOneWidget,
      );
      expect(find.text('Rekomendasi'), findsOneWidget);
      expect(updatedShadeFromDetail?['name'], '01 Dusty Rose');
    });

    testWidgets('Tampilan responsif pada layar HP (390px) dan Tablet (820px) tanpa overflow', (tester) async {
      for (final width in [390.0, 820.0]) {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: RekomendasiPage(
                  analysisResult: coolSummerAnalysis,
                  accountType: AccountType.premium,
                  initialCatalog: sampleMultiShadeCatalog,
                  onSelectProduct: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Velvet Lip Cream'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    });

    testWidgets('Minimal 3 shade bergantian mengganti URL foto utama kartu dan fallback saat shade tanpa foto dipilih', (tester) async {
      final prodWithPartialShadeImgs = <String, dynamic>{
        ...sampleMultiShadeCatalog.first,
        'allShades': [
          ...(sampleMultiShadeCatalog.first['allShades'] as List),
          {
            'id': 'sh-5',
            'name': '05 Bare Lip',
            'hex': 0xFFD29E8B,
            'skinTone': 'Light',
            'undertone': 'Neutral',
            'personalColor': 'Cool Summer',
          },
        ],
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: RekomendasiPage(
                analysisResult: coolSummerAnalysis,
                accountType: AccountType.premium,
                initialCatalog: [prodWithPartialShadeImgs],
                onSelectProduct: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Shade 1 (rekomendasi awal): 01 Dusty Rose
      expect(
        find.byKey(const ValueKey<String>('https://example.com/brandx_01_dusty_rose.jpg')),
        findsOneWidget,
      );

      // Shade 2: 02 Terracotta
      await tester.ensureVisible(find.text('02 Terracotta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('02 Terracotta'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('https://example.com/brandx_02_terracotta.jpg')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('https://example.com/brandx_01_dusty_rose.jpg')),
        findsNothing,
      );

      // Shade 3: 03 Nude Brown
      await tester.ensureVisible(find.text('03 Nude Brown'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('03 Nude Brown'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('https://example.com/brandx_03_nude_brown.jpg')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('https://example.com/brandx_02_terracotta.jpg')),
        findsNothing,
      );

      // Shade tanpa shade_image_url: 05 Bare Lip -> scroll horizontal dulu jika berada di luar viewport, lalu harus fallback ke foto induk
      await tester.ensureVisible(find.text('04 Deep Red'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('05 Bare Lip'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('05 Bare Lip'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('https://example.com/brandx_lip_default.jpg')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('https://example.com/brandx_03_nude_brown.jpg')),
        findsNothing,
      );
    });

    testWidgets('DetailProdukPage mengganti foto besar pada >= 3 shade dan tidak menahan shadeImageUrl lama saat shade tanpa foto dipilih', (tester) async {
      final prodForDetail = <String, dynamic>{
        ...sampleMultiShadeCatalog.first,
        'shade': '01 Dusty Rose',
        'shadeHex': 0xFFB86B79,
        'shadeImageUrl': 'https://example.com/brandx_01_dusty_rose.jpg',
        'recommendedShade': '01 Dusty Rose',
        'isPersonalized': true,
        'allShades': [
          ...(sampleMultiShadeCatalog.first['allShades'] as List),
          {
            'id': 'sh-5',
            'name': '05 Bare Lip',
            'hex': 0xFFD29E8B,
            'skinTone': 'Light',
            'undertone': 'Neutral',
            'personalColor': 'Cool Summer',
          },
        ],
      };

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: DetailProdukPage(
                product: prodForDetail,
                hasAnalysis: true,
                analysisResult: coolSummerAnalysis,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('https://example.com/brandx_01_dusty_rose.jpg')),
        findsOneWidget,
      );

      await tester.ensureVisible(find.text('02 Terracotta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('02 Terracotta'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('https://example.com/brandx_02_terracotta.jpg')),
        findsOneWidget,
      );

      await tester.ensureVisible(find.text('03 Nude Brown'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('03 Nude Brown'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('https://example.com/brandx_03_nude_brown.jpg')),
        findsOneWidget,
      );

      await tester.ensureVisible(find.text('05 Bare Lip'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('05 Bare Lip'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('https://example.com/brandx_lip_default.jpg')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('https://example.com/brandx_03_nude_brown.jpg')),
        findsNothing,
      );
    });

    test('ProductMatchingHelper memprioritaskan produk dengan shade_image_url saat skor seri tanpa mengorbankan skor Personal Color', () {
      final prodDummy = <String, dynamic>{
        'id': 'prod-dummy',
        'name': 'Dummy Blush',
        'brand': 'Brand A',
        'shade': 'Pink Dummy',
        'shadeHex': 0xFFE57B94,
        'price': 50000,
        'priceLabel': 'Rp50.000',
        'category': 'Blush',
        'type': 'blush',
        'description': 'Dummy',
        'imageName': 'blush.png',
        'allShades': [
          {
            'name': 'Pink Dummy',
            'hex': 0xFFE57B94,
            'skinTone': 'Light',
            'undertone': 'Cool',
            'personalColor': 'Cool Summer',
          },
        ],
      };

      final prodEsqa = <String, dynamic>{
        'id': 'prod-esqa',
        'name': 'ESQA Blush',
        'brand': 'ESQA',
        'shade': 'Cheeky Wink',
        'shadeHex': 0xFFE38271,
        'price': 125000,
        'priceLabel': 'Rp125.000',
        'category': 'Blush',
        'type': 'blush',
        'description': 'ESQA',
        'imageName': 'https://example.com/esqa_main.jpg',
        'shadeImageUrl': 'https://example.com/esqa_cheeky_wink.jpg',
        'allShades': [
          {
            'name': 'Cheeky Wink',
            'hex': 0xFFE38271,
            'skinTone': 'Medium',
            'undertone': 'Warm',
            'personalColor': 'Warm Spring',
            'imageUrl': 'https://example.com/esqa_cheeky_wink.jpg',
          },
          {
            'name': 'Icons Only',
            'hex': 0xFFE57B94,
            'skinTone': 'Light',
            'undertone': 'Cool',
            'personalColor': 'Cool Summer',
            'imageUrl': 'https://example.com/esqa_icons_only.jpg',
          },
          {
            'name': 'Matte Plain',
            'hex': 0xFFCC7788,
            'skinTone': 'Light',
            'undertone': 'Cool',
            'personalColor': 'Cool Summer',
          },
        ],
      };

      final prodLowScoreWithPhoto = <String, dynamic>{
        'id': 'prod-low-score',
        'name': 'Warm Only Blush',
        'brand': 'Brand B',
        'shade': 'Warm Coral',
        'shadeHex': 0xFFE2725B,
        'price': 80000,
        'priceLabel': 'Rp80.000',
        'category': 'Blush',
        'type': 'blush',
        'description': 'Lower personal match score',
        'imageName': 'https://example.com/low_main.jpg',
        'allShades': [
          {
            'name': 'Warm Coral',
            'hex': 0xFFE2725B,
            'skinTone': 'Light',
            'undertone': 'Warm',
            'personalColor': 'Warm Spring',
            'imageUrl': 'https://example.com/low_coral.jpg',
          },
        ],
      };

      // State B: Skor seri (7/7 vs 7/7) -> prodEsqa tampil lebih dulu; skor 7/7 tetap mengalahkan skor 2/7
      final rankedB = ProductMatchingHelper.evaluateCatalogProducts(
        [prodDummy, prodLowScoreWithPhoto, prodEsqa],
        analysis: coolSummerAnalysis,
      );
      expect(rankedB.map((p) => p['id']).toList(), [
        'prod-esqa',
        'prod-dummy',
        'prod-low-score',
      ]);
      expect(rankedB.first['shade'], 'Icons Only');
      expect(rankedB.first['shadeImageUrl'], 'https://example.com/esqa_icons_only.jpg');

      // Ketika best shade tidak punya shade_image_url, shadeImageUrl lama dari firstShade harus dihapus
      final prodBestNoPhoto = <String, dynamic>{
        ...prodEsqa,
        'id': 'prod-best-no-photo',
        'allShades': [
          {
            'name': 'Cheeky Wink',
            'hex': 0xFFE38271,
            'skinTone': 'Deep',
            'undertone': 'Warm',
            'personalColor': 'Warm Autumn',
            'imageUrl': 'https://example.com/esqa_cheeky_wink.jpg',
          },
          {
            'name': 'Best Cool Matte',
            'hex': 0xFFE57B94,
            'skinTone': 'Light',
            'undertone': 'Cool',
            'personalColor': 'Cool Summer',
          },
        ],
      };
      final evaluatedNoPhoto = ProductMatchingHelper.evaluateCatalogProducts(
        [prodBestNoPhoto],
        analysis: coolSummerAnalysis,
      );
      expect(evaluatedNoPhoto.first['shade'], 'Best Cool Matte');
      expect(evaluatedNoPhoto.first.containsKey('shadeImageUrl'), isFalse);

      // State A: tanpa analisis, produk dengan shade_image_url tampil sebelum produk dummy non-HTTP
      final rankedA = ProductMatchingHelper.evaluateCatalogProducts(
        [prodDummy, prodEsqa],
        analysis: null,
      );
      expect(rankedA.map((p) => p['id']).toList(), ['prod-esqa', 'prod-dummy']);
    });
  });
}
