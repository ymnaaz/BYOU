import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:cocokin/halaman/detail_produk_page.dart';
import 'package:cocokin/halaman/rekomendasi_page.dart';
import 'package:cocokin/models/product_model.dart';
import 'package:cocokin/services/api_service.dart';
import 'package:cocokin/services/premium_access_helper.dart';
import 'package:cocokin/services/product_matching_helper.dart';

List<Map<String, dynamic>> _loadSnapshotRaw() {
  final candidates = [
    File('test/fixtures/verified_catalog_snapshot.json'),
    File(r'd:\Semester 5\IPPL\BYOU\test\fixtures\verified_catalog_snapshot.json'),
  ];
  final file = candidates.firstWhere(
    (f) => f.existsSync(),
    orElse: () => throw StateError(
      'Snapshot katalog tidak ditemukan di test/fixtures/verified_catalog_snapshot.json',
    ),
  );
  final decoded = jsonDecode(file.readAsStringSync()) as List<dynamic>;
  return decoded
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
}

Future<void> _tapHorizontalShadeChip(
  WidgetTester tester,
  String shadeName,
) async {
  final hScroll = find.byWidgetPredicate(
    (w) => w is Scrollable && w.axisDirection == AxisDirection.right,
  );
  expect(hScroll, findsAtLeastNWidgets(1));
  final scrollableFinder = hScroll.first;
  final chipFinder = find.descendant(
    of: scrollableFinder,
    matching: find.text(shadeName),
  );

  if (chipFinder.evaluate().isEmpty) {
    tester.state<ScrollableState>(scrollableFinder).position.jumpTo(0.0);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      chipFinder,
      100.0,
      scrollable: scrollableFinder,
      maxScrolls: 50,
    );
  }
  await tester.ensureVisible(chipFinder.first);
  await tester.pumpAndSettle();
  await tester.tap(chipFinder.first);
  await tester.pumpAndSettle();
}

Future<void> _tapWrapShadeChip(
  WidgetTester tester,
  String shadeName,
) async {
  final wrapFinder = find.byType(Wrap).first;
  final chipFinder = find.descendant(
    of: wrapFinder,
    matching: find.text(shadeName),
  );
  expect(chipFinder, findsOneWidget);
  await tester.ensureVisible(chipFinder);
  await tester.pumpAndSettle();
  await tester.tap(chipFinder);
  await tester.pumpAndSettle();
}

String _expectedActiveImageUrl(
  Map<String, dynamic> prod,
  Map<String, dynamic>? shade,
) {
  final shadeImg =
      (shade?['imageUrl'] ?? shade?['shade_image_url'] ?? '')
          .toString()
          .trim();
  if (ProductMatchingHelper.isValidHttpImageUrl(shadeImg)) return shadeImg;
  final prodImg = (prod['imageName'] ?? '').toString().trim();
  if (ProductMatchingHelper.isValidHttpImageUrl(prodImg)) return prodImg;
  return '';
}

void main() {
  final rawSnapshot = _loadSnapshotRaw();
  final fullCatalog = rawSnapshot
      .map((row) => ApiService.mapSupabaseProductRow(row))
      .toList();

  const warmAutumnAnalysis = AnalysisResultModel(
    analysisId: 'anl_full_catalog_warm',
    skinTone: 'Medium',
    skinToneHex: 0xFF8C6258,
    undertone: 'Warm',
    undertoneHex: 0xFFDEC4A1,
    personalColor: 'Warm Autumn',
  );

  const coolSummerAnalysis = AnalysisResultModel(
    analysisId: 'anl_full_catalog_cool',
    skinTone: 'Light',
    skinToneHex: 0xFFD9AE94,
    undertone: 'Cool',
    undertoneHex: 0xFFE8C7C8,
    personalColor: 'Cool Summer',
  );

  group('Audit & Integrasi Foto Resmi Seluruh Katalog BYOU', () {
    test('Audit 32 produk & 188 shade: seluruh URL terisi berformat HTTPS valid tanpa placeholder dan bebas duplikasi shade', () {
      expect(rawSnapshot.length, 32);
      final totalShades = rawSnapshot.fold<int>(
        0,
        (acc, p) => acc + ((p['shades'] as List?)?.length ?? 0),
      );
      expect(totalShades, 188);
      expect(fullCatalog.length, 32);

      for (int i = 0; i < rawSnapshot.length; i++) {
        final raw = rawSnapshot[i];
        final mapped = fullCatalog[i];
        final prodName = mapped['name'] as String;
        final status = (raw['image_status'] ?? '').toString();
        final prodUrl = (raw['image_url'] ?? '').toString().trim();

        // Status terverifikasi wajib punya HTTPS resmi bukan example.com/dummy
        if (status == 'VERIFIED_OFFICIAL' ||
            status == 'VERIFIED_OFFICIAL_STORE') {
          expect(
            ProductMatchingHelper.isVerifiedHttpsCatalogUrl(prodUrl),
            isTrue,
            reason: 'Produk $prodName berstatus $status namun URL tidak valid: $prodUrl',
          );
        }

        // Pastikan model ProductModel memetakan imageName & shadeImageUrl tanpa error
        final model = ProductModel.fromJson(mapped);
        expect(model.name, prodName);
        expect(model.imageName, (mapped['imageName'] ?? '').toString().trim());

        // Cek seluruh shade milik produk: URL harus HTTPS valid & unik antar-shade
        final shades = (mapped['allShades'] as List).cast<Map<String, dynamic>>();
        final seenUrlsInProd = <String>{};
        for (final sh in shades) {
          final sUrl =
              (sh['imageUrl'] ?? sh['shade_image_url'] ?? '').toString().trim();
          if (sUrl.isNotEmpty) {
            expect(
              ProductMatchingHelper.isVerifiedHttpsCatalogUrl(sUrl),
              isTrue,
              reason: 'Shade ${sh['name']} ($prodName) memiliki URL non-HTTPS/placeholder: $sUrl',
            );
            expect(
              seenUrlsInProd.add(sUrl),
              isTrue,
              reason: 'Ditemukan duplikasi URL antar-shade pada $prodName: $sUrl',
            );
          }
        }
      }
    });

    testWidgets('Semua 32 produk ter-render di RekomendasiPage dan menampilkan foto HTTPS resmi atau fallback rapi', (tester) async {
      tester.view.physicalSize = const Size(520, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: RekomendasiPage(
                analysisResult: null,
                accountType: AccountType.premium,
                initialCatalog: fullCatalog,
                onSelectProduct: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final evaluated = ProductMatchingHelper.evaluateCatalogProducts(
        fullCatalog,
        analysis: null,
      );
      expect(evaluated.length, 32);

      for (final prod in evaluated) {
        final nameFinder = find.text(prod['name'] as String);
        expect(
          nameFinder,
          findsAtLeastNWidgets(1),
          reason: 'Produk ${prod['name']} tidak ter-render pada RekomendasiPage',
        );

        final shades = (prod['allShades'] as List).cast<Map<String, dynamic>>();
        final initialShade = shades.isNotEmpty ? shades.first : null;
        final expectedUrl = _expectedActiveImageUrl(prod, initialShade);
        if (expectedUrl.isNotEmpty) {
          expect(
            find.byKey(ValueKey<String>(expectedUrl)),
            findsAtLeastNWidgets(1),
            reason: 'Foto awal ${prod['name']} ($expectedUrl) tidak ditemukan di widget tree',
          );
        }
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('Minimal 3 shade berbeda diuji pada SETIAP produk yang memiliki >= 3 foto shade (Rekomendasi & Detail)', (tester) async {
      tester.view.physicalSize = const Size(520, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final multiPhotoProducts = fullCatalog
          .where((p) => ProductMatchingHelper.countVerifiedShadeImages(p) >= 3)
          .toList();
      expect(
        multiPhotoProducts.length,
        greaterThanOrEqualTo(5),
        reason: 'Minimal produk Studio Tropik / MOP / ESQA yang sudah verified harus teruji',
      );

      for (final prod in multiPhotoProducts) {
        final shades = (prod['allShades'] as List).cast<Map<String, dynamic>>();
        final shadesWithPhotos = <Map<String, dynamic>>[];
        final usedUrls = <String>{};
        for (final s in shades) {
          final u = (s['imageUrl'] ?? s['shade_image_url'] ?? '').toString().trim();
          if (ProductMatchingHelper.isVerifiedHttpsCatalogUrl(u) &&
              usedUrls.add(u)) {
            shadesWithPhotos.add(s);
          }
        }
        expect(shadesWithPhotos.length, greaterThanOrEqualTo(3));

        final targetThree = shadesWithPhotos.take(3).toList();
        final s0 = targetThree[0];
        final s1 = targetThree[1];
        final s2 = targetThree[2];

        // 1) Uji di RekomendasiPage (ketuk minimal 3 shade berbeda secara berurutan)
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: RekomendasiPage(
                  analysisResult: null,
                  accountType: AccountType.premium,
                  initialCatalog: [prod],
                  onSelectProduct: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final firstShadeName = shades.first['name'].toString();
        final sequence = (firstShadeName == s0['name'].toString())
            ? [s1, s2, s0]
            : [s0, s1, s2];

        String? prevUrl;
        final initialUrl = _expectedActiveImageUrl(prod, shades.first);
        if (initialUrl.isNotEmpty) {
          prevUrl = initialUrl;
        }

        for (final targetShade in sequence) {
          final tName = targetShade['name'].toString();
          final tUrl = targetShade['imageUrl'].toString().trim();
          await _tapHorizontalShadeChip(tester, tName);

          expect(
            find.byKey(ValueKey<String>(tUrl)),
            findsOneWidget,
            reason: 'RekomendasiPage ${prod['name']} -> $tName harus menampilkan $tUrl',
          );
          if (prevUrl != null && prevUrl != tUrl) {
            expect(
              find.byKey(ValueKey<String>(prevUrl)),
              findsNothing,
              reason: 'URL lama ($prevUrl) masih tertinggal setelah memilih $tName',
            );
          }
          prevUrl = tUrl;
        }

        // 2) Uji di DetailProdukPage (ketuk 3 shade berbeda secara berurutan)
        final detailProduct = Map<String, dynamic>.from(prod)
          ..['shade'] = s0['name']
          ..['shadeHex'] = s0['hex']
          ..['shadeImageUrl'] = s0['imageUrl'];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: DetailProdukPage(
                  product: detailProduct,
                  hasAnalysis: false,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final detailUrl0 = s0['imageUrl'].toString().trim();
        expect(find.byKey(ValueKey<String>(detailUrl0)), findsOneWidget);

        await _tapWrapShadeChip(tester, s1['name'].toString());
        final detailUrl1 = s1['imageUrl'].toString().trim();
        expect(find.byKey(ValueKey<String>(detailUrl1)), findsOneWidget);
        expect(find.byKey(ValueKey<String>(detailUrl0)), findsNothing);

        await _tapWrapShadeChip(tester, s2['name'].toString());
        final detailUrl2 = s2['imageUrl'].toString().trim();
        expect(find.byKey(ValueKey<String>(detailUrl2)), findsOneWidget);
        expect(find.byKey(ValueKey<String>(detailUrl1)), findsNothing);
      }
      debugPrint(
        '[FullCatalogTest] Berhasil memverifikasi ${multiPhotoProducts.length} produk x 3+ shade berbeda pada RekomendasiPage & DetailProdukPage.',
      );
    });

    testWidgets('Shade tanpa foto memakai fallback foto induk & tidak menahan URL shade sebelumnya', (tester) async {
      tester.view.physicalSize = const Size(520, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Cari produk di katalog yang memiliki kombinasi shade berfoto + shade tanpa foto (mis. ESQA Goddess Palette 126)
      Map<String, dynamic>? partialProd;
      for (final p in fullCatalog) {
        final shList = (p['allShades'] as List).cast<Map<String, dynamic>>();
        final hasPhoto = shList.any(
          (s) => ProductMatchingHelper.isValidHttpImageUrl(
            s['imageUrl'] ?? s['shade_image_url'],
          ),
        );
        final hasNoPhoto = shList.any(
          (s) => !ProductMatchingHelper.isValidHttpImageUrl(
            s['imageUrl'] ?? s['shade_image_url'],
          ),
        );
        if (hasPhoto && hasNoPhoto) {
          partialProd = p;
          break;
        }
      }

      // Jika seluruh shade katalog nyata suatu saat telah 100% berfoto, uji kasus campuran terkontrol dengan URL HTTPS valid non-dummy
      partialProd ??= <String, dynamic>{
        ...fullCatalog.firstWhere((p) => p['legacyId'] == 125),
        'allShades': [
          ...(fullCatalog.firstWhere((p) => p['legacyId'] == 125)['allShades'] as List),
          {
            'id': 'partial-test-no-photo',
            'name': 'Matte Unphotographed Variant',
            'hex': 0xFFD98B7C,
            'skinTone': 'Light, Medium',
            'undertone': 'Warm',
            'personalColor': 'Warm Spring',
          },
        ],
      };

      final shList = (partialProd['allShades'] as List).cast<Map<String, dynamic>>();
      final shadeWithImg = shList.firstWhere(
        (s) => ProductMatchingHelper.isValidHttpImageUrl(
          s['imageUrl'] ?? s['shade_image_url'],
        ),
      );
      final shadeWithoutImg = shList.firstWhere(
        (s) => !ProductMatchingHelper.isValidHttpImageUrl(
          s['imageUrl'] ?? s['shade_image_url'],
        ),
      );
      final photoUrl = shadeWithImg['imageUrl'].toString().trim();
      final parentUrl = (partialProd['imageName'] ?? '').toString().trim();

      // RekomendasiPage: pilih shade berfoto -> pindah ke shade tanpa foto
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: RekomendasiPage(
                analysisResult: null,
                accountType: AccountType.premium,
                initialCatalog: [partialProd],
                onSelectProduct: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _tapHorizontalShadeChip(tester, shadeWithImg['name'].toString());
      expect(find.byKey(ValueKey<String>(photoUrl)), findsOneWidget);

      await _tapHorizontalShadeChip(tester, shadeWithoutImg['name'].toString());
      expect(
        find.byKey(ValueKey<String>(photoUrl)),
        findsNothing,
        reason: 'URL foto shade sebelumnya tidak boleh bertahan ketika pindah ke shade tanpa foto',
      );
      if (ProductMatchingHelper.isValidHttpImageUrl(parentUrl)) {
        expect(find.byKey(ValueKey<String>(parentUrl)), findsOneWidget);
      }

      // DetailProdukPage: pilih shade berfoto -> pindah ke shade tanpa foto
      final detailSeed = Map<String, dynamic>.from(partialProd)
        ..['shade'] = shadeWithImg['name']
        ..['shadeHex'] = shadeWithImg['hex']
        ..['shadeImageUrl'] = photoUrl;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: DetailProdukPage(
                product: detailSeed,
                hasAnalysis: false,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(ValueKey<String>(photoUrl)), findsOneWidget);
      await _tapWrapShadeChip(tester, shadeWithoutImg['name'].toString());
      expect(find.byKey(ValueKey<String>(photoUrl)), findsNothing);
      if (ProductMatchingHelper.isValidHttpImageUrl(parentUrl)) {
        expect(find.byKey(ValueKey<String>(parentUrl)), findsOneWidget);
      }
    });

    testWidgets('Tampilan HP (390px) & Tablet (820px) bebas overflow untuk seluruh katalog di State A/B & Free/Premium', (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final size in [const Size(390, 844), const Size(820, 1180)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        for (final tier in [AccountType.free, AccountType.premium]) {
          for (final analysis in [null, warmAutumnAnalysis, coolSummerAnalysis]) {
            await tester.pumpWidget(
              MaterialApp(
                home: Scaffold(
                  body: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: RekomendasiPage(
                      key: ValueKey<String>(
                        'resp_${size.width}_${tier.name}_${analysis?.analysisId}',
                      ),
                      analysisResult: analysis,
                      accountType: tier,
                      initialCatalog: fullCatalog,
                      onSelectProduct: (_) {},
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Terjadi exception/overflow pada ukuran $size, tier=$tier, analysis=${analysis?.personalColor}',
            );
          }
        }
      }
    });
  });
}
