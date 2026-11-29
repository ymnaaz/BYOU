import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cocokin/backend/analysis_controller.dart';
import 'package:cocokin/backend/database_helper.dart';
import 'package:cocokin/halaman/detail_produk_page.dart';
import 'package:cocokin/halaman/rekomendasi_page.dart';
import 'package:cocokin/halaman/riwayat_page.dart';
import 'package:cocokin/models/product_model.dart';
import 'package:cocokin/services/analysis_history_store.dart';
import 'package:cocokin/services/premium_access_helper.dart';
import 'package:cocokin/services/product_matching_helper.dart';

void main() {
  group('Bagian 3 (Step 5) — State A/B Katalog Produk & Scoring Deterministik +3/+2/+2', () {
    test('scoreShadeForAnalysis menghitung skor +3 Personal Color, +2 Undertone, +2 Skin Tone', () {
      const analysis = AnalysisResultModel(
        skinTone: 'Medium',
        skinToneHex: 0xFF8C6258,
        undertone: 'Warm',
        undertoneHex: 0xFFDEC4A1,
        personalColor: 'Warm Autumn',
      );

      // Cocok semua (3 + 2 + 2 = 7)
      expect(
        ProductMatchingHelper.scoreShadeForAnalysis(
          {
            'name': 'Warm Teracotta',
            'skinTone': 'Medium, Deep',
            'undertone': 'Warm',
            'personalColor': 'Warm Autumn',
          },
          analysis,
        ),
        7,
      );

      // Cocok Undertone + Skin Tone saja (2 + 2 = 4)
      expect(
        ProductMatchingHelper.scoreShadeForAnalysis(
          {
            'name': 'Caramel Nude',
            'skinTone': 'Light, Medium',
            'undertone': 'Warm',
            'personalColor': 'Warm Spring',
          },
          analysis,
        ),
        4,
      );

      // Cocok Skin Tone saja (+2)
      expect(
        ProductMatchingHelper.scoreShadeForAnalysis(
          {
            'name': 'Dusty Rose',
            'skinTone': 'Light, Medium',
            'undertone': 'Cool',
            'personalColor': 'Cool Summer',
          },
          analysis,
        ),
        2,
      );

      // Tidak cocok sama sekali (0)
      expect(
        ProductMatchingHelper.scoreShadeForAnalysis(
          {
            'name': 'Deep Cocoa',
            'skinTone': 'Deep',
            'undertone': 'Cool',
            'personalColor': 'Cool Winter',
          },
          analysis,
        ),
        0,
      );
    });

    test('State A (analysis == null) mengembalikan katalog umum terdeduplikasi tanpa klaim personal', () {
      final duplicatedInput = [
        ...kCatalogProducts,
        kCatalogProducts.first, // duplikat prod-1
      ];
      final stateA = ProductMatchingHelper.evaluateCatalogProducts(
        duplicatedInput,
        analysis: null,
      );

      expect(stateA.length, kCatalogProducts.length);
      for (final p in stateA) {
        expect(p['isPersonalized'], isFalse);
        expect(p['matchScore'], isNull);
        expect(p['whyMatch'], '');
      }
    });

    test('State B memilih shade terbaik per produk induk sesuai hasil analisis yang berbeda', () {
      const coolLight = AnalysisResultModel(
        analysisId: 'anl_cool_1',
        skinTone: 'Light',
        skinToneHex: 0xFFD9AE94,
        undertone: 'Cool',
        undertoneHex: 0xFFE8C7C8,
        personalColor: 'Cool Summer',
      );

      final rankedCool = ProductMatchingHelper.evaluateCatalogProducts(
        kCatalogProducts,
        analysis: coolLight,
      );

      expect(rankedCool.length, kCatalogProducts.length);
      final lip = rankedCool.firstWhere((p) => p['id'] == 'prod-1');
      final cushion = rankedCool.firstWhere((p) => p['id'] == 'prod-4');
      expect(lip['shade'], 'Dusty Rose');
      expect(cushion['shade'], 'C01 Cool Ivory');
      expect(lip['matchScore'], 7);
      expect(lip['isPersonalized'], isTrue);
      expect((lip['whyMatch'] as String), contains('Dusty Rose'));
    });

    testWidgets('RekomendasiPage & DetailProdukPage menyembunyikan klaim personal di State A dan memperbarui shade saat State B berubah', (tester) async {
      // State A: tanpa analisis
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: RekomendasiPage(
                analysisResult: null,
                accountType: AccountType.premium,
                initialCatalog: kCatalogProducts,
                onSelectProduct: (_) {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('Daftar Produk'), findsOneWidget);
      expect(find.textContaining('Cocok untuk: Kulit'), findsNothing);
      expect(find.text('Rekomendasi untukmu'), findsNothing);

      // State A DetailProdukPage tidak menampilkan klaim personal
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DetailProdukPage(
                product: kCatalogProducts.first,
                hasAnalysis: false,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Warm Autumn'), findsNothing);
      expect(find.textContaining('Lakukan analisis wajah untuk melihat kecocokan shade'), findsOneWidget);

      // State B: hasil AI berubah dari Warm Medium -> Cool Light -> shade di RekomendasiPage otomatis diperbarui
      const coolLight = AnalysisResultModel(
        analysisId: 'anl_cool_ui',
        skinTone: 'Light',
        skinToneHex: 0xFFD9AE94,
        undertone: 'Cool',
        undertoneHex: 0xFFE8C7C8,
        personalColor: 'Cool Summer',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: RekomendasiPage(
                analysisResult: coolLight,
                accountType: AccountType.premium,
                initialCatalog: kCatalogProducts,
                onSelectProduct: (_) {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('Rekomendasi untukmu'), findsOneWidget);
      expect(find.textContaining('Cocok untuk: Kulit Light • Cool • Cool Summer'), findsOneWidget);
      expect(find.text('Shade Terbaik: Dusty Rose'), findsOneWidget);
      expect(find.text('Shade Terbaik: C01 Cool Ivory'), findsOneWidget);

      // Uji perubahan hasil analisis AI pada widget tree yang sama (Warm Autumn -> Cool Summer)
      const warmMedium = AnalysisResultModel(
        analysisId: 'anl_warm_ui',
        skinTone: 'Medium',
        skinToneHex: 0xFF8C6258,
        undertone: 'Warm',
        undertoneHex: 0xFFDEC4A1,
        personalColor: 'Warm Autumn',
      );
      AnalysisResultModel? activeModel = warmMedium;
      late void Function(AnalysisResultModel?) triggerChange;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (ctx, setState) {
                triggerChange = (next) => setState(() => activeModel = next);
                return SingleChildScrollView(
                  child: RekomendasiPage(
                    analysisResult: activeModel,
                    accountType: AccountType.premium,
                    initialCatalog: kCatalogProducts,
                    onSelectProduct: (_) {},
                  ),
                );
              },
            ),
          ),
        ),
      );
      expect(find.text('Shade Terbaik: Warm Teracotta'), findsOneWidget);

      triggerChange(coolLight);
      await tester.pump();
      expect(find.text('Shade Terbaik: Dusty Rose'), findsOneWidget);
      expect(find.text('Shade Terbaik: Warm Teracotta'), findsNothing);
    });
  });

  group('Bagian 3 — Hapus Riwayat & Alur Menggunakan Hasil Analisis Terbaru', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('cocokin_del_hist_');
      AnalysisHistoryStore.storageDirOverrideForTest = tempDir.path;
    });

    tearDown(() {
      AnalysisHistoryStore.storageDirOverrideForTest = null;
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('AnalysisHistoryStore.deleteSession menghapus sesi target dan getLatestSessionForUser mengembalikan sesi terbaru yang tersisa', () {
      const email = 'user@cocokin.id';
      const oldSession = AnalysisHistorySession(
        analysisId: 'anl_old',
        userEmail: email,
        skinTone: 'Medium',
        skinToneHex: 0xFF8C6258,
        undertone: 'Warm',
        undertoneHex: 0xFFDEC4A1,
        personalColor: 'Warm Autumn',
        summary: 'Lama',
        palette: [
          {'name': 'Caramel', 'hex': 0xFFC6946E},
        ],
        createdAt: '2026-11-29 10:00',
      );
      const newSession = AnalysisHistorySession(
        analysisId: 'anl_new',
        userEmail: email,
        skinTone: 'Light',
        skinToneHex: 0xFFD9AE94,
        undertone: 'Cool',
        undertoneHex: 0xFFE8C7C8,
        personalColor: 'Cool Summer',
        summary: 'Baru',
        palette: [
          {'name': 'Rosewood', 'hex': 0xFF7D3C52},
        ],
        createdAt: '2026-11-30 10:00',
      );

      AnalysisHistoryStore.upsertSession(oldSession);
      AnalysisHistoryStore.upsertSession(newSession);

      expect(
        AnalysisHistoryStore.getLatestSessionForUser(email)?.analysisId,
        'anl_new',
      );

      // Hapus sesi terbaru -> fallback ke sesi lama sebagai terbaru yang tersisa
      expect(AnalysisHistoryStore.deleteSession(email, 'anl_new'), isTrue);
      expect(AnalysisHistoryStore.getSessionsForUser(email).length, 1);
      expect(
        AnalysisHistoryStore.getLatestSessionForUser(email)?.analysisId,
        'anl_old',
      );
      expect(AnalysisHistoryStore.deleteSession(email, 'tidak_ada'), isFalse);
    });

    test('AnalysisController.handleDeleteHistory menghapus berdasarkan analysisId dan mengembalikan 404 jika tidak ada', () {
      final dbFile = File('${tempDir.path}/del_db.json');
      dbFile.writeAsStringSync('{"users":[],"analysis_history":[],"products":[]}');
      final dbHelper = DatabaseHelper(dbPath: dbFile.path);
      final controller = AnalysisController(dbHelper);

      controller.handleSaveHistory({
        'analysisId': 'anl_backend_del',
        'email': 'yumna@gmail.com',
        'skinTone': 'Medium',
        'undertone': 'Warm',
        'personalColor': 'Warm Autumn',
      });
      expect(dbHelper.getHistory().length, 1);

      final delOk = controller.handleDeleteHistory('anl_backend_del');
      expect(delOk['statusCode'], HttpStatus.ok);
      expect(dbHelper.getHistory(), isEmpty);

      final delMissing = controller.handleDeleteHistory('anl_backend_del');
      expect(delMissing['statusCode'], HttpStatus.notFound);
    });

    testWidgets('RiwayatPage menampilkan banner Gunakan Hasil Analisis Terbaru dan konfirmasi hapus riwayat', (tester) async {
      const latestSession = AnalysisHistorySession(
        analysisId: 'anl_latest',
        userEmail: 'yumna@cocokin.id',
        skinTone: 'Light',
        skinToneHex: 0xFFD9AE94,
        undertone: 'Cool',
        undertoneHex: 0xFFE8C7C8,
        personalColor: 'Cool Summer',
        summary: 'Terbaru',
        palette: [
          {'name': 'Rosewood', 'hex': 0xFF7D3C52},
        ],
        createdAt: '2026-11-30 12:00',
      );
      const olderSession = AnalysisHistorySession(
        analysisId: 'anl_older',
        userEmail: 'yumna@cocokin.id',
        skinTone: 'Medium',
        skinToneHex: 0xFF8C6258,
        undertone: 'Warm',
        undertoneHex: 0xFFDEC4A1,
        personalColor: 'Warm Autumn',
        summary: 'Lama',
        palette: [
          {'name': 'Caramel', 'hex': 0xFFC6946E},
        ],
        createdAt: '2026-11-29 12:00',
      );

      AnalysisHistoryStore.upsertSession(olderSession);
      AnalysisHistoryStore.upsertSession(latestSession);

      AnalysisHistorySession? selectedAsActive;
      String? deletedSessionId;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: RiwayatPage(
                userEmail: 'yumna@cocokin.id',
                accountType: AccountType.premium,
                activeAnalysisId: 'anl_older',
                initialSessions: const [latestSession, olderSession],
                onGoToRekomendasi: () {},
                onNewAnalysis: () {},
                onUseSessionResult: (s) => selectedAsActive = s,
                onSessionDeleted: (id) => deletedSessionId = id,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Tersedia Hasil Analisis Terbaru'), findsOneWidget);
      expect(find.text('Gunakan Hasil Analisis Terbaru'), findsOneWidget);
      await tester.tap(find.text('Gunakan Hasil Analisis Terbaru'));
      await tester.pump();
      expect(selectedAsActive?.analysisId, 'anl_latest');

      // Hapus sesi kedua melalui tombol hapus + dialog konfirmasi
      await tester.tap(find.byTooltip('Hapus Riwayat').last);
      await tester.pumpAndSettle();
      expect(find.text('Hapus Riwayat Analisis?'), findsOneWidget);
      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();

      expect(deletedSessionId, 'anl_older');
      expect(find.text('2026-11-29 12:00'), findsNothing);
      expect(find.text('2026-11-30 12:00'), findsOneWidget);
    });
  });
}
