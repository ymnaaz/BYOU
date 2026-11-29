import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cocokin/backend/analysis_controller.dart';
import 'package:cocokin/backend/database_helper.dart';
import 'package:cocokin/halaman/detail_riwayat_page.dart';
import 'package:cocokin/halaman/rekomendasi_page.dart';
import 'package:cocokin/halaman/riwayat_page.dart';
import 'package:cocokin/models/product_model.dart';
import 'package:cocokin/services/analysis_history_store.dart';
import 'package:cocokin/services/premium_access_helper.dart';

void main() {
  group('Bagian 2 (Step 3) — Idempotensi, Isolasi, Foto, & Parsing Riwayat', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('cocokin_hist_test_');
      AnalysisHistoryStore.storageDirOverrideForTest = tempDir.path;
    });

    tearDown(() {
      AnalysisHistoryStore.storageDirOverrideForTest = null;
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('generateAnalysisId menghasilkan ID unik setiap sesi', () {
      final ids = List.generate(20, (_) => AnalysisHistoryStore.generateAnalysisId());
      expect(ids.toSet().length, 20);
      expect(ids.every((id) => id.startsWith('anl_')), isTrue);
    });

    test('AnalysisHistoryStore menjamin idempotensi (1 analysisId = 1 record meski disimpan 10x) dan tidak menimpa sesi lama', () {
      const email = 'yumna@cocokin.id';
      const session1 = AnalysisHistorySession(
        analysisId: 'anl_session_1',
        userEmail: email,
        skinTone: 'Light',
        skinToneHex: 0xFFD9AE94,
        undertone: 'Cool',
        undertoneHex: 0xFFE8C7C8,
        personalColor: 'Cool Summer',
        summary: 'Sesi pertama.',
        palette: [
          {'name': 'Rosewood', 'hex': 0xFF7D3C52},
        ],
        createdAt: '2026-11-29 10:00',
        recommendations: [
          AnalysisRecommendationRef(
            productId: 'prod-1',
            shadeName: 'Dusty Rose',
            shadeHex: 0xFFB86B79,
            ranking: 1,
            score: 5,
          ),
        ],
      );

      // Simpan 1x -> 1 record
      expect(AnalysisHistoryStore.upsertSession(session1), isTrue);
      expect(AnalysisHistoryStore.getSessionsForUser(email).length, 1);

      // Simpan 10x dengan analysisId sama -> tetap 1 record
      for (int i = 0; i < 10; i++) {
        expect(AnalysisHistoryStore.upsertSession(session1), isFalse);
      }
      expect(AnalysisHistoryStore.getSessionsForUser(email).length, 1);

      // Simpan sesi baru dengan analysisId berbeda -> 2 record, sesi lama tetap utuh
      const session2 = AnalysisHistorySession(
        analysisId: 'anl_session_2',
        userEmail: email,
        skinTone: 'Deep',
        skinToneHex: 0xFF5E3F38,
        undertone: 'Warm',
        undertoneHex: 0xFFDEC4A1,
        personalColor: 'Warm Autumn',
        summary: 'Sesi kedua.',
        palette: [
          {'name': 'Espresso', 'hex': 0xFF6B381B},
        ],
        createdAt: '2026-11-30 10:00',
      );
      expect(AnalysisHistoryStore.upsertSession(session2), isTrue);

      final all = AnalysisHistoryStore.getSessionsForUser(email);
      expect(all.length, 2);
      final oldSession = all.firstWhere((s) => s.analysisId == 'anl_session_1');
      expect(oldSession.skinTone, 'Light');
      expect(oldSession.personalColor, 'Cool Summer');
      expect(oldSession.recommendations.length, 1);
      expect(oldSession.recommendations.first.shadeName, 'Dusty Rose');
    });

    test('saveLocalAnalysisPhoto menyimpan foto pada struktur analysis-images/<user>/<analysisId>.jpg dan clearForUser membersihkannya', () async {
      const email = 'foto_user@cocokin.id';
      const analysisId = 'anl_photo_001';
      final bytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]);

      final savedPath = await AnalysisHistoryStore.saveLocalAnalysisPhoto(
        userKey: email,
        analysisId: analysisId,
        bytes: bytes,
      );
      expect(savedPath, isNotNull);
      expect(File(savedPath!).existsSync(), isTrue);
      expect(savedPath.contains('analysis-images'), isTrue);
      expect(savedPath.endsWith('$analysisId.jpg'), isTrue);

      AnalysisHistoryStore.clearForUser(email);
      expect(File(savedPath).existsSync(), isFalse);
    });

    test('AnalysisHistorySession.fromJson memparsing kolom snake_case Supabase secara akurat', () {
      final supabaseRow = <String, dynamic>{
        'id_analisis': 42,
        'id_pengguna': 7,
        'foto_wajah': 'https://example.supabase.co/storage/v1/object/public/analysis-images/7/anl_supa_42.jpg',
        'skin_tone': 'Light',
        'undertone': 'Cool',
        'personal_color': 'Cool Summer',
        'karakteristik': 'Palet sejuk dan lembut.',
        'tanggal_analisis': '2026-11-30T01:30:00Z',
      };

      final session = AnalysisHistorySession.fromJson(supabaseRow);
      expect(session.skinTone, 'Light');
      expect(session.undertone, 'Cool');
      expect(session.personalColor, 'Cool Summer');
      expect(session.summary, 'Palet sejuk dan lembut.');
      expect(session.photoUrl, contains('anl_supa_42.jpg'));
      expect(session.createdAt, isNot('Baru saja'));
      expect(session.userId, '7');
    });

    test('AnalysisController menjamin idempotensi POST /api/history dan isolasi pengguna pada GET /api/history', () {
      final dbFile = File('${tempDir.path}/backend_db.json');
      dbFile.writeAsStringSync('{"users":[],"analysis_history":[],"products":[]}');
      final dbHelper = DatabaseHelper(dbPath: dbFile.path);
      final controller = AnalysisController(dbHelper);

      final payload = {
        'analysisId': 'anl_backend_1',
        'email': 'alice@gmail.com',
        'skinTone': 'Light',
        'undertone': 'Cool',
        'personalColor': 'Cool Summer',
        'photoUrl': 'https://example.com/alice_1.jpg',
      };

      // Simpan pertama -> 201 Created
      final r1 = controller.handleSaveHistory(payload);
      expect(r1['statusCode'], HttpStatus.created);
      expect((r1['data'] as Map)['alreadyExisted'], isFalse);

      // Simpan ulang 5x dengan analysisId yang sama -> tetap 1 record
      for (int i = 0; i < 5; i++) {
        final rDup = controller.handleSaveHistory(payload);
        expect(rDup['statusCode'], HttpStatus.ok);
        expect((rDup['data'] as Map)['alreadyExisted'], isTrue);
      }
      expect(dbHelper.getHistory().length, 1);

      // Isolasi pengguna: Bob yang belum punya riwayat HARUS mendapat list kosong (bukan riwayat Alice!)
      final bobHist = controller.handleGetHistory('bob@gmail.com');
      expect((bobHist['data'] as Map)['total'], 0);
      expect(((bobHist['data'] as Map)['history'] as List), isEmpty);

      final aliceHist = controller.handleGetHistory('alice@gmail.com');
      expect((aliceHist['data'] as Map)['total'], 1);
    });
  });

  group('Bagian 2 (Step 3) — Widget UI RiwayatPage & DetailRiwayatPage', () {
    const sampleSession = AnalysisHistorySession(
      analysisId: 'anl_ui_01',
      userEmail: 'yumna@cocokin.id',
      skinTone: 'Light',
      skinToneHex: 0xFFD9AE94,
      undertone: 'Cool',
      undertoneHex: 0xFFE8C7C8,
      personalColor: 'Cool Summer',
      summary: 'Palet sejuk dusty rose untuk sesi 30 Nov.',
      palette: [
        {'name': 'Rosewood', 'hex': 0xFF7D3C52},
        {'name': 'Dusty Mauve', 'hex': 0xFFB6768A},
      ],
      createdAt: '2026-11-30 09:15',
      recommendations: [
        AnalysisRecommendationRef(
          productId: 'prod-1',
          shadeName: 'Dusty Rose',
          shadeHex: 0xFFB86B79,
          ranking: 1,
          score: 5,
        ),
        AnalysisRecommendationRef(
          productId: 'prod-2',
          shadeName: 'Soft Mauve',
          shadeHex: 0xFFCFA0A8,
          ranking: 2,
          score: 4,
        ),
      ],
    );

    testWidgets('RiwayatPage membuka sesi terpilih dan menghormati status Free/Premium', (tester) async {
      AnalysisHistorySession? tappedSession;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: RiwayatPage(
                userEmail: 'yumna@cocokin.id',
                accountType: AccountType.free,
                initialSessions: const [sampleSession],
                onGoToRekomendasi: () {},
                onNewAnalysis: () {},
                onSelectSession: (s) => tappedSession = s,
              ),
            ),
          ),
        ),
      );

      expect(find.text('2026-11-30 09:15'), findsOneWidget);
      expect(find.text('Light'), findsOneWidget);
      expect(find.text('Cool'), findsOneWidget);
      // Free user tidak melihat teks Personal Color
      expect(find.textContaining('Cool Summer'), findsNothing);
      expect(find.text('Personal Color: Terkunci (Premium)'), findsOneWidget);

      await tester.tap(find.text('Detail Sesi'));
      await tester.pump();
      expect(tappedSession?.analysisId, 'anl_ui_01');
    });

    testWidgets('DetailRiwayatPage menampilkan hasil & rekomendasi sesi historis (Free terkunci, Premium terbuka)', (tester) async {
      // 1. Mode Free: Personal Color terkunci, namun hasil Skin Tone/Undertone & rekomendasi historis tampil
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DetailRiwayatPage(
                session: sampleSession,
                accountType: AccountType.free,
                initialCatalog: kCatalogProducts,
                onUpgradePremium: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('2026-11-30 09:15'), findsOneWidget);
      expect(find.text('Light'), findsOneWidget);
      expect(find.text('Cool'), findsOneWidget);
      expect(find.text('Cool Summer'), findsNothing);
      expect(find.text('Upgrade ke Premium'), findsOneWidget);
      expect(find.text('Make Over • Lip Cream'), findsOneWidget);
      expect(find.text('Shade: Dusty Rose • Lip Product'), findsOneWidget);

      // 2. Mode Premium: Personal Color & summary sesi historis terbuka penuh
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DetailRiwayatPage(
                session: sampleSession,
                accountType: AccountType.premium,
                initialCatalog: kCatalogProducts,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Cool Summer'), findsOneWidget);
      expect(find.text('Palet sejuk dusty rose untuk sesi 30 Nov.'), findsOneWidget);
      expect(find.text('Shade: Soft Mauve • Blush'), findsOneWidget);
    });
  });
}
