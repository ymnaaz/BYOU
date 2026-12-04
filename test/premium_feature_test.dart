import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cocokin/halaman/detail_produk_page.dart';
import 'package:cocokin/halaman/hasil_page.dart';
import 'package:cocokin/halaman/premium_page.dart';
import 'package:cocokin/models/product_model.dart';
import 'package:cocokin/services/premium_access_helper.dart';

void main() {
  const sampleResult = AnalysisResultModel(
    skinTone: 'Medium',
    skinToneHex: 0xFF8C6258,
    undertone: 'Warm',
    undertoneHex: 0xFFDEC4A1,
    personalColor: 'Warm Autumn',
    summary: 'Palet warna hangat dengan nuansa earthy.',
  );

  List<Map<String, dynamic>> buildRankedCatalog() {
    Map<String, dynamic> makeProd(String id, String name, String category) => {
          'id': id,
          'name': name,
          'brand': 'Brand $id',
          'shade': '01 Shade',
          'shadeHex': 0xFFB6634B,
          'price': 75000,
          'priceLabel': 'Rp75.000',
          'category': category,
          'type': category == 'Blush'
              ? 'blush'
              : category == 'Lip Product'
                  ? 'lip'
                  : 'cushion',
          'description': 'Deskripsi $name',
          'whyMatch': 'Cocok untuk kulitmu.',
          'allShades': [
            {'name': '01 Shade', 'hex': 0xFFB6634B},
          ],
          'shopeeUrl': 'https://shopee.co.id',
          'tokopediaUrl': 'https://tokopedia.com',
        };

    return [
      // Foundation / Complexion: 5 produk berurut ranking
      makeProd('f1', 'Foundation A', 'Complexion'),
      makeProd('f2', 'Foundation B', 'Complexion'),
      makeProd('f3', 'Foundation C', 'Complexion'),
      makeProd('f4', 'Foundation D', 'Complexion'),
      makeProd('f5', 'Foundation E', 'Complexion'),
      // Lip Product: 4 produk berurut ranking
      makeProd('l1', 'Lip F', 'Lip Product'),
      makeProd('l2', 'Lip G', 'Lip Product'),
      makeProd('l3', 'Lip H', 'Lip Product'),
      makeProd('l4', 'Lip I', 'Lip Product'),
      // Blush: 3 produk berurut ranking
      makeProd('b1', 'Blush J', 'Blush'),
      makeProd('b2', 'Blush K', 'Blush'),
      makeProd('b3', 'Blush L', 'Blush'),
    ];
  }

  group('Fitur Premium COCOKIN - Logic & Persistence', () {
    test('Case 3: User Free dibatasi maksimal 2 produk per kategori sesuai ranking', () {
      final ranked = buildRankedCatalog();
      final freeList = filterProductsByAccountType(
        ranked,
        accountType: AccountType.free,
        maxPerCategory: 2,
      );

      expect(freeList.length, 6);
      expect(
        freeList.map((e) => e['name']).toList(),
        [
          'Foundation A',
          'Foundation B',
          'Lip F',
          'Lip G',
          'Blush J',
          'Blush K',
        ],
      );
    });

    test('Case 4: User Premium mendapatkan seluruh produk tanpa mengubah ranking', () {
      final ranked = buildRankedCatalog();
      final premiumList = filterProductsByAccountType(
        ranked,
        accountType: AccountType.premium,
        maxPerCategory: 2,
      );

      expect(premiumList.length, 12);
      expect(
        premiumList.map((e) => e['id']).toList(),
        ranked.map((e) => e['id']).toList(),
      );
    });

    test('Case 6: Persistence status Premium per email bertahan setelah logout/login ulang', () {
      const testEmail = 'premium_test_user@cocokin.id';
      AccountTierStorage.saveAccountType(testEmail, AccountType.free);
      expect(AccountTierStorage.getAccountType(testEmail), AccountType.free);

      AccountTierStorage.saveAccountType(testEmail, AccountType.premium);
      expect(AccountTierStorage.getAccountType(testEmail), AccountType.premium);
    });

    test('Case 7: User Free tidak bisa mengakses produk ke-3 dst secara langsung', () {
      final ranked = buildRankedCatalog();
      final foundation1 = ranked[0];
      final foundation2 = ranked[1];
      final foundation3 = ranked[2];

      expect(
        canAccessProduct(foundation1, ranked, accountType: AccountType.free),
        isTrue,
      );
      expect(
        canAccessProduct(foundation2, ranked, accountType: AccountType.free),
        isTrue,
      );
      expect(
        canAccessProduct(foundation3, ranked, accountType: AccountType.free),
        isFalse,
      );
      expect(
        canAccessProduct(foundation3, ranked, accountType: AccountType.premium),
        isTrue,
      );
    });
  });

  group('Fitur Premium COCOKIN - Widget UI Flow', () {
    testWidgets('Case 1: User Free di Hasil Analisis melihat Skin Tone & Undertone, tapi Personal Color terkunci', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: HasilPage(
                analysisResult: sampleResult,
                accountType: AccountType.free,
                onGoToRekomendasi: () {},
                onUpgradePremium: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('Medium'), findsOneWidget);
      expect(find.text('Warm'), findsOneWidget);
      // Teks hasil Personal Color tidak boleh tampil terbaca untuk Free
      expect(find.text('Warm Autumn'), findsNothing);
      expect(
        find.text('Upgrade ke Premium untuk melihat Personal Color'),
        findsOneWidget,
      );
      expect(find.text('Upgrade ke Premium'), findsOneWidget);
    });

    testWidgets('Case 2: User Premium di Hasil Analisis melihat Personal Color tanpa analisis ulang', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: HasilPage(
                analysisResult: sampleResult,
                accountType: AccountType.premium,
                onGoToRekomendasi: () {},
                onUpgradePremium: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('Medium'), findsOneWidget);
      expect(find.text('Warm'), findsOneWidget);
      expect(find.text('Warm Autumn'), findsOneWidget);
      expect(find.text('Upgrade ke Premium'), findsNothing);
    });

    testWidgets('Case 5: Simulasi Upgrade di PremiumPage mengubah accountType free -> premium', (tester) async {
      AccountType currentType = AccountType.free;

      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              return Scaffold(
                body: SingleChildScrollView(
                  child: PremiumPage(
                    accountType: currentType,
                    onUpgradePremium: () async {
                      setState(() => currentType = AccountType.premium);
                    },
                    onBack: () {},
                  ),
                ),
              );
            },
          ),
        ),
      );

      expect(find.text('BYOU Premium'), findsOneWidget);
      expect(find.text('Lihat Personal Color'), findsOneWidget);
      expect(find.text('Lihat semua rekomendasi produk'), findsOneWidget);
      expect(find.text('Upgrade Premium'), findsOneWidget);

      await tester.ensureVisible(find.text('Upgrade Premium'));
      await tester.tap(find.text('Upgrade Premium'));
      await tester.pumpAndSettle();

      expect(currentType, AccountType.premium);
      expect(find.text('Akun kamu sudah berstatus Premium'), findsOneWidget);
    });

    testWidgets('Case 7 UI: DetailProdukPage memblokir akses jika isAccessAllowed = false', (tester) async {
      final ranked = buildRankedCatalog();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DetailProdukPage(
                product: ranked[2], // Foundation C (produk ke-3)
                isAccessAllowed: false,
                onUpgradePremium: () {},
                onBackToRekomendasi: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('Produk Khusus Akses Premium'), findsOneWidget);
      expect(find.text('Foundation C'), findsNothing);
      expect(find.text('Upgrade ke Premium'), findsOneWidget);
    });
  });
}
