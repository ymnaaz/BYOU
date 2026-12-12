import 'dart:async';
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cocokin/halaman/hasil_page.dart';
import 'package:cocokin/halaman/kamera_page.dart';
import 'package:cocokin/halaman/loading_page.dart';
import 'package:cocokin/models/product_model.dart';
import 'package:cocokin/services/analysis_history_store.dart';
import 'package:cocokin/services/api_service.dart';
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
      expect(find.text('Ini warna yang cocok\nuntukmu!'), findsOneWidget);
      expect(find.textContaining('Karakter warna kulitmu'), findsNothing);
      expect(find.textContaining('#8C6258'), findsNothing);
      expect(find.text('Medium'), findsOneWidget);
      expect(find.text('Skin Tone'), findsOneWidget);
      expect(find.text('Warm'), findsOneWidget);
      expect(find.text('Undertone'), findsOneWidget);
      expect(find.text('HASIL AI COLOR ANALYSIS'), findsNothing);
      expect(find.textContaining('Tingkat keyakinan model AI'), findsNothing);
      expect(find.text('Luminance (L*)'), findsNothing);
      expect(find.text('Sudut ITA'), findsNothing);
      expect(find.text('Rasio b*/a*'), findsNothing);
    });

    testWidgets(
      'HasilPage menyajikan Catatan Kualitas Foto secara objektif dan mempertahankan Catatan Estimasi Undertone',
      (tester) async {
        const sampleResult = AnalysisResultModel(
          analysisId: 'anl_quality_note',
          skinTone: 'Medium',
          skinToneHex: 0xFFDDA98E,
          undertone: 'Warm',
          undertoneHex: 0xFFDEC4A1,
          undertoneConfidence: 'medium',
          undertoneExplanation: 'Rona dasar kulit wajah menunjukkan kecenderungan hangat.',
          personalColor: 'Autumn',
          qualityWarnings: [
            'Pencahayaan dalam ruangan cenderung hangat. Namun fitur wajah dan warna kulit tetap jelas terdeteksi.',
          ],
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

        expect(find.textContaining('Karakter warna kulitmu'), findsNothing);
        expect(find.textContaining('#DDA98E'), findsNothing);
        expect(find.text('Medium'), findsOneWidget);
        expect(find.text('Skin Tone'), findsOneWidget);
        expect(find.text('Warm'), findsOneWidget);
        expect(find.text('Undertone'), findsOneWidget);
        expect(find.text('Undertone (medium)'), findsNothing);
        expect(find.text('Catatan Kualitas Foto'), findsOneWidget);
        expect(
          find.text(
            '• Pencahayaan dalam ruangan cenderung hangat, sehingga dapat memengaruhi persepsi warna kulit dan hasil analisis.',
          ),
          findsOneWidget,
        );
        expect(
          find.textContaining('tetap jelas terdeteksi'),
          findsNothing,
        );
        expect(
          find.text(
            'Hasil analisis merupakan estimasi dan dapat dipengaruhi oleh kondisi pencahayaan serta kualitas kamera perangkat yang digunakan.',
          ),
          findsOneWidget,
        );
        expect(find.text('Catatan Estimasi Undertone'), findsNothing);
        expect(
          find.text('Rona dasar kulit wajah menunjukkan kecenderungan hangat.'),
          findsNothing,
        );
      },
    );

    testWidgets(
      'Progress loading berjalan berurutan 0%..100% tanpa melompat dan sinkron dengan progress bar (kondisi berhasil & lambat)',
      (tester) async {
        final analysisCompleter = Completer<AnalysisResultModel>();
        AnalysisResultModel? finishedResult;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: LoadingPage(
                  capturePayload: const KameraCapturePayload(
                    analysisId: 'anl_seq_progress_01',
                    imagePath: 'kamera_wajah.png',
                  ),
                  userEmail: 'yumna@cocokin.id',
                  autoTransitionDelay: const Duration(milliseconds: 250),
                  analyzerOverride: () => analysisCompleter.future,
                  onFinish: (result) {
                    finishedResult = result;
                  },
                ),
              ),
            ),
          ),
        );

        // Helper membaca nilai persen & LinearProgressIndicator saat ini
        int readPercent() {
          final bar = tester.widget<LinearProgressIndicator>(
            find.byType(LinearProgressIndicator),
          );
          final pct = ((bar.value ?? 0.0) * 100).round();
          expect(find.text('$pct%'), findsOneWidget);
          return pct;
        }

        final observed = <int>[readPercent()];
        expect(observed.first, 0);

        // Simulasi analisis lambat (12 detik) — progress naik +1 per langkah dan tidak boleh mencapai 100%
        for (int i = 0; i < 600; i++) {
          await tester.pump(const Duration(milliseconds: 20));
          final pct = readPercent();
          if (pct != observed.last) {
            expect(
              pct - observed.last,
              1,
              reason: 'Progress melompat dari ${observed.last}% ke $pct%',
            );
            observed.add(pct);
          }
          expect(pct, lessThan(100));
        }
        expect(observed.last, greaterThanOrEqualTo(50));
        expect(observed.last, lessThan(100));
        expect(finishedResult, isNull);

        // Selesaikan analisis -> progress harus melanjutkan berurutan +1 sampai 100% lalu memanggil onFinish
        analysisCompleter.complete(
          const AnalysisResultModel(
            skinTone: 'Medium',
            skinToneHex: 0xFF8C6258,
            undertone: 'Warm',
            undertoneHex: 0xFFDEC4A1,
            personalColor: 'Autumn',
          ),
        );

        for (int i = 0; i < 150; i++) {
          await tester.pump(const Duration(milliseconds: 10));
          if (find.byType(LinearProgressIndicator).evaluate().isNotEmpty) {
            final pct = readPercent();
            if (pct != observed.last) {
              expect(
                pct - observed.last,
                1,
                reason: 'Progress melompat saat penyelesaian dari ${observed.last}% ke $pct%',
              );
              observed.add(pct);
            }
          }
        }

        expect(observed.first, 0);
        expect(observed.last, 100);
        expect(observed.length, 101);
        expect(finishedResult, isNotNull);
        expect(finishedResult!.analysisId, 'anl_seq_progress_01');
      },
    );

    testWidgets(
      'Progress loading berhenti dan tidak dipaksa ke 100% saat analisis gagal / koneksi terputus',
      (tester) async {
        final analysisCompleter = Completer<AnalysisResultModel>();
        bool finishCalled = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: LoadingPage(
                  capturePayload: const KameraCapturePayload(
                    analysisId: 'anl_err_progress_01',
                    imagePath: 'kamera_wajah.png',
                  ),
                  userEmail: 'yumna@cocokin.id',
                  autoTransitionDelay: const Duration(milliseconds: 250),
                  analyzerOverride: () => analysisCompleter.future,
                  onFinish: (_) {
                    finishCalled = true;
                  },
                ),
              ),
            ),
          ),
        );

        // Biarkan progress naik beberapa persen secara bertahap
        for (int i = 0; i < 15; i++) {
          await tester.pump(const Duration(milliseconds: 55));
        }
        final barBeforeError = tester.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        );
        expect((barBeforeError.value ?? 0.0) * 100, greaterThan(0));
        expect((barBeforeError.value ?? 0.0) * 100, lessThan(100));

        // Simulasikan koneksi terputus
        analysisCompleter.completeError(
          const AiAnalysisException(
            errorCode: 'network_error',
            message: 'Tidak dapat terhubung ke layanan analisis AI.',
          ),
        );
        await tester.pumpAndSettle();

        expect(finishCalled, isFalse);
        expect(find.text('100%'), findsNothing);
        expect(find.text('Server Analisis Tidak Terjangkau'), findsOneWidget);
        expect(find.text('Coba Lagi'), findsOneWidget);
        expect(find.text('Ambil Foto Ulang'), findsOneWidget);
      },
    );
  });
}
