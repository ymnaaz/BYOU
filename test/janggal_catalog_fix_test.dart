import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cocokin/halaman/detail_produk_page.dart';
import 'package:cocokin/halaman/rekomendasi_page.dart';
import 'package:cocokin/models/product_model.dart';
import 'package:cocokin/services/api_service.dart';
import 'package:cocokin/services/premium_access_helper.dart';
import 'package:cocokin/services/product_matching_helper.dart';

File _resolveRepoFile(String relativePath) {
  final candidates = [
    File(relativePath),
    File('d:/Semester 5/IPPL/BYOU/$relativePath'),
  ];
  return candidates.firstWhere(
    (f) => f.existsSync(),
    orElse: () => throw StateError('File tidak ditemukan: $relativePath'),
  );
}

String _activeRenderedImageUrl(WidgetTester tester) {
  final imgs = tester.widgetList<Image>(find.byType(Image)).toList();
  for (final img in imgs) {
    final provider = img.image;
    if (provider is NetworkImage) {
      return provider.url;
    }
  }
  return '';
}

Future<void> _tapShadeChipInHorizontalList(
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
      maxScrolls: 40,
    );
  }
  await tester.ensureVisible(chipFinder.first);
  await tester.pumpAndSettle();
  await tester.tap(chipFinder.first);
  await tester.pumpAndSettle();
}

void main() {
  const accProductIds = <String, String>{
    'Studio Tropik Foundcealer 2 in 1 Foundation & Concealer':
        '9840080a-f0c5-45fa-80c9-070355e4fba5',
    'Wardah Colorfit Perfect Glow Cushion':
        'b27da4d6-e753-49d6-8d70-2997dca95c24',
    'Wardah Colorfit 5D Blur Cloud Cushion':
        'fb4ae3e7-333a-4ebc-8fdc-0a9eb24bfcd9',
    'MOP Unbothered Demi-Matte Cushion':
        'd7c87a62-e124-4d8a-b20d-d0cfa355d1dc',
    'Wardah Colorfit Velvet Powder Foundation':
        '0a145fcb-06a8-4d28-9d65-1a12ca8349bc',
    'MOP Cover Age High Coverage Creamy Concealer':
        '4ebd807a-1952-47b4-9567-438d595dac71',
    'Studio Tropik DreamSetter Airbrush Setting Powder':
        '9846c8c3-8792-4ca5-9ae2-3396c0876bc9',
    'Studio Tropik Hybrid Concealer':
        'ed129e85-99f8-4639-9a1f-c75a62901036',
    'ESQA Wonder Crush Serum Liquid Blush':
        '39df4a73-4e0e-4890-9dac-bbb286b96208',
    'Emina Fresh Drop Tint':
        '7a1aa330-cd0d-4632-8b95-843caaf647a1',
    'Wardah Staylock Lip Matte':
        '9aae545b-b8e8-402b-8cd3-be48a09418ca',
    'Wardah Glasting Liquid Lip':
        '24ce9ec9-3a2d-428a-833c-b7df4d8ca11c',
  };

  const untouchedOtherIds = <String, String>{
    'Emina Glow All Day Liquid Blush': '1637939e-ac5f-4c51-b9a2-83a85ea4883c',
    'Emina Cheek Lit Pressed Blush': 'cc915f8f-735b-4cdf-bd5d-0f1e2d7c1a12',
    'Wardah Colorfit HD Blurify Loose Powder':
        'd440630a-b099-4370-ba48-40d954f27e16',
    'Wardah Moist Dew Tint': 'cd1b8846-d3f7-4a19-8bcc-4c7c58deb457',
  };

  const janggalProductIds = <String, String>{
    '103 Emina Glosszilla': '04c97c7f-5dad-458a-98a5-500f97aaa0d9',
    '106 Wardah Lightening Fresh BB Tint': '9397eed0-93a9-4dcd-9b6e-e1b9855ad5b7',
    '110 Wardah Exclusive Eyeshadow Palette': '88abfb07-bab8-4b75-8922-d807d1ed57c1',
    '115 Studio Tropik Cushion': '7970ed36-28c1-42b0-8625-2959d63b4e1b',
    '120 SECONDATE Saturn Return': '6227cd09-0046-42f4-9b20-9cb4b3ea696e',
    '121 SOMETHINC THE NOBLES': 'c12f43a9-073f-4601-8081-f7a72a5f180a',
    '122 ESQA Skin Tint': '8d96d9a4-7ade-4405-a5d4-67a8ffe3a7af',
    '123 ESQA Flawless Liquid Concealer': '71808004-a9b7-4ea4-aaf9-418b03436c19',
    '124 ESQA Flawless Cushion Serum': '948510e7-db10-4d9e-9fbd-85cc870ae065',
    '126 ESQA Goddess Eyeshadow Palette': 'fe606df6-d86b-422d-89ff-c1b1321876af',
    '127 Rose All Day Skin Tint': '1f9a7b84-3eb3-4d50-a16f-3078aeb2c7f5',
    '128 Rose All Day Airyfit Glow Cushion': '7767af43-605d-4573-b71d-a0d696c0bb82',
    '129 Rose All Day Cheeky Flush': '9fece590-76fd-4157-beb7-5ac8cc26b89b',
    '130 Rose All Day Cheeky Veil': '52e9be8b-8e3c-4f92-a6e9-3f7fcd1d4169',
    '131 Rose All Day Lip Gloss Pill': 'd1d3349a-dbf0-4c8c-ba24-c3e0a54b851c',
    '132 Rose All Day Frosty Coat Lip Oil': '24b11994-ea56-4365-b60e-6f8922880c36',
  };

  group('Guard & Audit Migrasi SQL 007 (16 Produk JANGGAL)', () {
    final sqlFile = _resolveRepoFile(
      'supabase/migrations/007_fix_janggal_products_shades_images.sql',
    );
    final sql = sqlFile.readAsStringSync();

    test('TIDAK menyentuh satupun dari 12 produk ACC maupun 4 produk lain di luar daftar JANGGAL', () {
      for (final entry in accProductIds.entries) {
        expect(
          sql.contains(entry.value),
          isFalse,
          reason: 'Produk ACC "${entry.key}" (${entry.value}) tidak boleh disentuh di 007!',
        );
      }
      for (final entry in untouchedOtherIds.entries) {
        expect(
          sql.contains(entry.value),
          isFalse,
          reason: 'Produk non-JANGGAL "${entry.key}" (${entry.value}) tidak boleh disentuh di 007!',
        );
      }
    });

    test('Mencakup seluruh 16 produk JANGGAL, non-destruktif, dan bebas mojibake Rose All Day', () {
      for (final entry in janggalProductIds.entries) {
        expect(
          sql.contains(entry.value),
          isTrue,
          reason: 'Produk JANGGAL "${entry.key}" harus ada di 007.',
        );
      }
      expect(RegExp(r'\bDELETE\s+FROM\b', caseSensitive: false).hasMatch(sql), isFalse);
      expect(RegExp(r'\bDROP\s+TABLE\b', caseSensitive: false).hasMatch(sql), isFalse);
      expect(RegExp(r'\bTRUNCATE\b', caseSensitive: false).hasMatch(sql), isFalse);
      expect(RegExp(r'\bALTER\s+TABLE\b', caseSensitive: false).hasMatch(sql), isFalse);
      expect(sql.contains('RosÃ'), isFalse);

      // Pastikan link Shopee 131 dan 132 TIDAK diubah di 007
      final d2Section = sql.substring(sql.indexOf('D2. [131]'));
      expect(d2Section.contains('shopee_url'), isFalse);
    });

    test('Seluruh URL gambar di SQL 007 valid HTTPS tanpa placeholder', () {
      final urlMatches = RegExp(r"'(https://[^']+)'").allMatches(sql);
      expect(urlMatches.length, greaterThanOrEqualTo(50));
      for (final m in urlMatches) {
        final u = m.group(1)!;
        expect(ProductMatchingHelper.isValidHttpImageUrl(u), isTrue, reason: 'URL invalid: $u');
        expect(u.toLowerCase().contains('placeholder'), isFalse);
      }
    });
  });

  group('Pengujian Widget Pergantian Shade untuk Produk JANGGAL Pasca-007', () {
    final post007JanggalRows = <Map<String, dynamic>>[
      {
        'id': '9397eed0-93a9-4dcd-9b6e-e1b9855ad5b7',
        'name': 'Wardah Lightening Fresh BB Tint',
        'brand': 'Wardah',
        'category': 'Complexion',
        'product_type': 'cushion',
        'description': 'BB Tint ringan',
        'price': 39000,
        'image_url': 'https://guardianindonesia.co.id/media/catalog/product/28/3125729~1_20260702152256_3336.png?format=jpeg',
        'shopee_url': 'https://id.shp.ee/PyqUuG33',
        'tokopedia_url': '',
        'shades': [
          {'id': 's1', 'name': '01 Neutral Fair', 'color_hex': '#F3D5C3', 'skin_tone': 'Light', 'undertone': 'Neutral', 'personal_color': 'Warm Spring', 'shade_image_url': 'https://guardianindonesia.co.id/media/catalog/product/52/3125729~2_20260702152259_4735.png?format=jpeg'},
          {'id': 's2', 'name': '03 Warm Ivory', 'color_hex': '#DCB695', 'skin_tone': 'Medium', 'undertone': 'Warm', 'personal_color': 'Warm Autumn', 'shade_image_url': 'https://guardianindonesia.co.id/media/catalog/product/7/3125791~2_20260702152310_9904.png?format=jpeg'},
          {'id': 's3', 'name': '04 Natural Beige', 'color_hex': '#CCA380', 'skin_tone': 'Medium, Deep', 'undertone': 'Neutral', 'personal_color': 'Warm Autumn', 'shade_image_url': 'https://guardianindonesia.co.id/media/catalog/product/89/3125792~2_20260702152322_6539.png?format=jpeg'},
        ],
      },
      {
        'id': 'fe606df6-d86b-422d-89ff-c1b1321876af',
        'name': 'ESQA Goddess Eyeshadow Palette',
        'brand': 'ESQA',
        'category': 'Eye Makeup',
        'product_type': 'eyeshadow',
        'description': 'Eyeshadow 9 warna',
        'price': 159000,
        'image_url': 'https://cdn.shopify.com/s/files/1/0588/6014/2757/files/IC_STEEL_1200x1600_d9ba239b-a304-4b78-bf43-7163cfe39a0a.jpg?v=1682583453',
        'shopee_url': 'https://id.shp.ee/osKiVZh4',
        'tokopedia_url': '',
        'shades': [
          {'id': 'g1', 'name': 'Bronze Goddess', 'color_hex': '#9E5B37', 'skin_tone': 'Light, Medium, Deep', 'undertone': 'Warm', 'personal_color': 'Warm Autumn', 'shade_image_url': 'https://cdn.shopify.com/s/files/1/0588/6014/2757/products/bronze_swatch.jpg?v=1682583453'},
          {'id': 'g2', 'name': 'Pink Goddess', 'color_hex': '#CC7788', 'skin_tone': 'Light, Medium, Deep', 'undertone': 'Cool', 'personal_color': 'Cool Summer', 'shade_image_url': 'https://cdn.shopify.com/s/files/1/0588/6014/2757/products/pink_swatch.jpg?v=1682583453'},
          {'id': 'g3', 'name': 'Peach Goddess', 'color_hex': '#D9755F', 'skin_tone': 'Light, Medium, Deep', 'undertone': 'Warm', 'personal_color': 'Warm Spring', 'shade_image_url': 'https://cdn.shopify.com/s/files/1/0588/6014/2757/products/peach_swatch.jpg?v=1682583453'},
        ],
      },
      {
        'id': 'c12f43a9-073f-4601-8081-f7a72a5f180a',
        'name': 'SOMETHINC THE NOBLES Eyeshadow Palette',
        'brand': 'SOMETHINC',
        'category': 'Eye Makeup',
        'product_type': 'eyeshadow',
        'description': 'Eyeshadow 12 warna',
        'price': 139000,
        'image_url': 'https://images.somethinc.com/uploads/products/thumbs/500x500/EYESHADOW-PALETTE_THE-NOBLES-Eyeshadow-Palette-01.jpg',
        'shopee_url': 'https://shopee.co.id/SOMETHINC-The-Nobles-Pro-Pocket-Eyeshadow-Palette-SisterBeauty-Somethinc-The-Nobles-Eyeshadow-Palette-Volume-1-Eyeshadow-Daily-Look-Volume-2-Eyeshadow-Glam-Look-i.851665924.23981106473',
        'tokopedia_url': '',
        'shades': [
          {'id': 'n1', 'name': 'Vol. 1 Warm Earthy', 'color_hex': '#B06138', 'skin_tone': 'Light, Medium, Deep', 'undertone': 'Warm', 'personal_color': 'Warm Autumn', 'shade_image_url': 'https://guardianindonesia.co.id/media/catalog/product/3/1/3113611.jpg?optimize=high&bg-color=255,255,255&fit=bounds&height=&width='},
          {'id': 'n2', 'name': 'Vol. 2 Cool Mauve & Berry', 'color_hex': '#8A4F65', 'skin_tone': 'Light, Medium, Deep', 'undertone': 'Cool', 'personal_color': 'Cool Winter', 'shade_image_url': 'https://img.lazcdn.com/g/p/ad0410462c47cd861febc6c4da6b2af0.jpg_720x720q80.jpg'},
        ],
      },
      {
        'id': '88abfb07-bab8-4b75-8922-d807d1ed57c1',
        'name': 'Wardah Exclusive Eyeshadow Palette',
        'brand': 'Wardah',
        'category': 'Eye Makeup',
        'product_type': 'eyeshadow',
        'description': 'Eyeshadow 8 warna',
        'price': 99000,
        'image_url': 'https://d2jlkn4m127vak.cloudfront.net/medias/products/thumbnail-1648545788.png',
        'shopee_url': 'https://id.shp.ee/z4fiBdt4',
        'tokopedia_url': '',
        'shades': [
          {'id': 'w1', 'name': '01 Sunset Brown', 'color_hex': '#A05C38', 'skin_tone': 'Light, Medium, Deep', 'undertone': 'Warm', 'personal_color': 'Warm Autumn', 'shade_image_url': 'https://s3-ap-southeast-1.amazonaws.com/img-sociolla/img/p/3/0/0/2/9/30029-large_default.jpg'},
          {'id': 'w2', 'name': '02 Rose Glow', 'color_hex': '#BF6778', 'skin_tone': 'Light, Medium, Deep', 'undertone': 'Cool', 'personal_color': 'Cool Summer', 'shade_image_url': 'https://img.lazcdn.com/g/p/60f0fdb937ed756297f3026f88a2b33a.jpg_720x720q80.jpg'},
        ],
      },
      {
        'id': '9fece590-76fd-4157-beb7-5ac8cc26b89b',
        'name': 'Rose All Day Cheeky Flush Liquid Blush',
        'brand': 'Rose All Day',
        'category': 'Blush',
        'product_type': 'blush',
        'description': 'Liquid blush',
        'price': 99000,
        'image_url': 'https://guardianindonesia.co.id/media/catalog/product/17/3125149~1_20250717144317_4713.png?format=jpeg',
        'shopee_url': 'https://id.shp.ee/3QZz6joL',
        'tokopedia_url': '',
        'shades': [
          {'id': 'cf1', 'name': 'Summer Crush', 'color_hex': '#E87D65', 'skin_tone': 'Light, Medium', 'undertone': 'Warm', 'personal_color': 'Warm Spring', 'shade_image_url': 'https://guardianindonesia.co.id/media/catalog/product/24/3125206~3_20250717143125_7896.png?format=jpeg'},
          {'id': 'cf2', 'name': 'Ma Cherie', 'color_hex': '#9B2A44', 'skin_tone': 'Medium, Deep', 'undertone': 'Cool', 'personal_color': 'Cool Winter', 'shade_image_url': 'https://guardianindonesia.co.id/media/catalog/product/16/3125148~3_20250717144259_7125.png?format=jpeg'},
          {'id': 'cf3', 'name': 'Love Letter', 'color_hex': '#D37372', 'skin_tone': 'Light, Medium', 'undertone': 'Neutral', 'personal_color': 'Warm Spring', 'shade_image_url': 'https://guardianindonesia.co.id/media/catalog/product/25/3128957~2_20260618144702_4703.png?format=jpeg'},
        ],
      },
    ];

    testWidgets('Pergantian shade pada produk JANGGAL memperbarui gambar utama dan kembali sesuai saat shade awal dipilih ulang', (tester) async {
      for (final raw in post007JanggalRows) {
        final mapped = ApiService.mapSupabaseProductRow(raw);
        final shades = (raw['shades'] as List).cast<Map<String, dynamic>>();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: RekomendasiPage(
                  key: ValueKey<String>(raw['id'] as String),
                  accountType: AccountType.premium,
                  initialCatalog: [mapped],
                  onSelectProduct: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final firstShade = shades.first;
        final secondShade = shades[1];

        await _tapShadeChipInHorizontalList(tester, secondShade['name'] as String);
        expect(_activeRenderedImageUrl(tester), equals(secondShade['shade_image_url']));

        // Kembali ke shade pertama -> gambar harus kembali ke shade pertama
        await _tapShadeChipInHorizontalList(tester, firstShade['name'] as String);
        expect(_activeRenderedImageUrl(tester), equals(firstShade['shade_image_url']));
      }
    });

    testWidgets('DetailProdukPage memperbarui gambar saat varian ESQA Goddess Bronze -> Pink -> Peach dipilih', (tester) async {
      final raw = post007JanggalRows[1];
      final mapped = ApiService.mapSupabaseProductRow(raw);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DetailProdukPage(
                product: mapped,
                onBackToRekomendasi: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Pink Goddess'));
      await tester.tap(find.text('Pink Goddess'));
      await tester.pumpAndSettle();
      expect(
        _activeRenderedImageUrl(tester),
        equals('https://cdn.shopify.com/s/files/1/0588/6014/2757/products/pink_swatch.jpg?v=1682583453'),
      );

      await tester.ensureVisible(find.text('Peach Goddess'));
      await tester.tap(find.text('Peach Goddess'));
      await tester.pumpAndSettle();
      expect(
        _activeRenderedImageUrl(tester),
        equals('https://cdn.shopify.com/s/files/1/0588/6014/2757/products/peach_swatch.jpg?v=1682583453'),
      );

      await tester.ensureVisible(find.text('Bronze Goddess'));
      await tester.tap(find.text('Bronze Goddess'));
      await tester.pumpAndSettle();
      expect(
        _activeRenderedImageUrl(tester),
        equals('https://cdn.shopify.com/s/files/1/0588/6014/2757/products/bronze_swatch.jpg?v=1682583453'),
      );
    });
  });
}
