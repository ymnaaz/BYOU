import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cocokin/halaman/hasil_page.dart';
import 'package:cocokin/halaman/kamera_page.dart';
import 'package:cocokin/halaman/loading_page.dart';
import 'package:cocokin/models/product_model.dart';
import 'package:cocokin/services/analysis_history_store.dart';
import 'package:cocokin/services/premium_access_helper.dart';

void main() {
  group('Bagian 4 (Step 6) — Auto-Transisi Loading & Pembersihan Copywriting UI', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('cocokin_loading_test_');
      AnalysisHistoryStore.storageDirOverrideForTest = tempDir.path;
    });

    tearDown(() {
      AnalysisHistoryStore.storageDirOverrideForTest = null;
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    testWidgets('LoadingPage otomatis memanggil onFinish tanpa tombol dan tanpa teks teknis/AI', (tester) async {
      AnalysisResultModel? finishedResult;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: LoadingPage(
                capturePayload: const KameraCapturePayload(
                  analysisId: 'anl_auto_01',
                  imagePath: 'kamera_wajah.png',
                ),
                userEmail: 'yumna@cocokin.id',
                autoTransitionDelay: const Duration(milliseconds: 100),
                analyzerOverride: () async => const AnalysisResultModel(
                  skinTone: 'Light',
                  skinToneHex: 0xFFD9AE94,
                  undertone: 'Cool',
                  undertoneHex: 0xFFE8C7C8,
                  personalColor: 'Cool Summer',
                ),
                onFinish: (result) {
                  finishedResult = result;
                },
              ),
            ),
          ),
        ),
      );

      // Copywriting bersih, tanpa istilah teknis/AI-demo & tanpa tombol manual
      expect(find.text('ANALISIS WARNA KULIT'), findsOneWidget);
      expect(find.text('Menganalisis warna kulitmu...'), findsOneWidget);
      expect(find.text('COCOKIN AI COLOR ANALYSIS'), findsNothing);
      expect(find.text('Yang akan kamu dapatkan'), findsNothing);
      expect(find.textContaining('CIE-L*a*b*'), findsNothing);
      expect(find.textContaining('CIE-Lab'), findsNothing);
      expect(find.textContaining('ITA'), findsNothing);
      expect(find.textContaining('RGB'), findsNothing);
      expect(find.textContaining('HSV'), findsNothing);
      expect(find.textContaining('Lihat hasil analisis'), findsNothing);

      // Tunggu auto-transition selesai tanpa menekan tombol apa pun
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump();

      expect(finishedResult, isNotNull);
      expect(finishedResult!.analysisId, 'anl_auto_01');
      expect(finishedResult!.skinTone, 'Light');
      expect(
        AnalysisHistoryStore.hasSession('yumna@cocokin.id', 'anl_auto_01'),
        isTrue,
      );
    });

    testWidgets('HasilPage menampilkan copywriting bersih tanpa istilah model AI atau metrik teknis', (tester) async {
      const sampleResult = AnalysisResultModel(
        analysisId: 'anl_clean_ui',
        skinTone: 'Medium',
        skinToneHex: 0xFF8C6258,
        undertone: 'Warm',
        undertoneHex: 0xFFDEC4A1,
        personalColor: 'Warm Autumn',
        metrics: {
          'Luminance_L': '58.4',
          'ITA': '24.1',
          'ratio_b_a': '1.42',
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: HasilPage(
                analysisResult: sampleResult,
                accountType: AccountType.premium,
                onGoToRekomendasi: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('HASIL ANALISIS WARNA'), findsOneWidget);
      expect(find.textContaining('Karakter warna kulitmu'), findsOneWidget);
      expect(find.text('HASIL AI COLOR ANALYSIS'), findsNothing);
      expect(find.textContaining('Tingkat keyakinan model AI'), findsNothing);
      expect(find.text('Luminance (L*)'), findsNothing);
      expect(find.text('Sudut ITA'), findsNothing);
      expect(find.text('Rasio b*/a*'), findsNothing);
    });
  });
}
