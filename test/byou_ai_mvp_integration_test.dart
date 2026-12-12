import 'dart:io';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cocokin/halaman/hasil_page.dart';
import 'package:cocokin/halaman/kamera_page.dart';
import 'package:cocokin/halaman/loading_page.dart';
import 'package:cocokin/halaman/rekomendasi_page.dart';
import 'package:cocokin/models/product_model.dart';
import 'package:cocokin/services/analysis_history_store.dart';
import 'package:cocokin/services/api_service.dart';
import 'package:cocokin/services/gemini_config.dart';
import 'package:cocokin/services/premium_access_helper.dart';
import 'package:cocokin/services/product_matching_helper.dart';

void main() {
  group('Integrasi BYOU-AI FastAPI MVP — 8 Pengujian Wajib', () {
    late Directory tempDir;
    late String savedHost;
    late int savedPort;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('byou_ai_mvp_test_');
      AnalysisHistoryStore.storageDirOverrideForTest = tempDir.path;
      savedHost = ApiService.serverHost;
      savedPort = ApiService.serverPort;
    });

    tearDown(() {
      ApiService.serverHost = savedHost;
      ApiService.serverPort = savedPort;
      AnalysisHistoryStore.storageDirOverrideForTest = null;
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    final liveEnabled = Platform.environment['BYOU_AI_LIVE_TEST'] == '1';
    final passImgPath = Platform.environment['BYOU_TEST_PASS_IMG'] ?? '';
    final noFaceImgPath = Platform.environment['BYOU_TEST_NOFACE_IMG'] ?? '';
    final multiFaceImgPath = Platform.environment['BYOU_TEST_MULTI_IMG'] ?? '';
    final qFailImgPath = Platform.environment['BYOU_TEST_QFAIL_IMG'] ?? '';

    test(
      '1. Analisis foto valid melalui POST /api/v1/analyze mengembalikan Skin Tone & Personal Color asli dan Undertone deferred',
      () async {
        HttpOverrides.global = null;
        ApiService.setServerHost('127.0.0.1:8000');
        final bytes = await File(passImgPath).readAsBytes();

        final result = await ApiService.analyzeFacePhoto(
          passImgPath,
          imageBytes: bytes,
          analysisId: 'test_live_valid_01',
        );

        expect(result.analysisId, 'test_live_valid_01');
        expect(['Light', 'Medium', 'Deep'], contains(result.skinTone));
        expect(
          ['Spring', 'Summer', 'Autumn', 'Winter'],
          contains(result.personalColor),
        );
        expect(result.skinToneConfidence, isNotNull);
        expect(result.personalColorConfidence, isNotNull);
        expect(result.isUndertoneDeferred, isTrue);
        expect(result.undertone, AnalysisResultModel.deferredUndertoneLabel);
      },
      skip: !liveEnabled || passImgPath.isEmpty,
    );

    test(
      '2. Foto tanpa wajah ditolak backend dengan errorCode no_face tanpa fallback palsu',
      () async {
        HttpOverrides.global = null;
        ApiService.setServerHost('127.0.0.1:8000');
        final bytes = await File(noFaceImgPath).readAsBytes();

        await expectLater(
          () => ApiService.analyzeFacePhoto(
            noFaceImgPath,
            imageBytes: bytes,
            analysisId: 'test_live_noface_02',
          ),
          throwsA(
            isA<AiAnalysisException>()
                .having((e) => e.errorCode, 'errorCode', 'no_face')
                .having((e) => e.statusCode, 'statusCode', 422),
          ),
        );
      },
      skip: !liveEnabled || noFaceImgPath.isEmpty,
    );

    test(
      '3. Foto dengan beberapa wajah ditolak backend dengan errorCode multi_face tanpa fallback palsu',
      () async {
        HttpOverrides.global = null;
        ApiService.setServerHost('127.0.0.1:8000');
        final bytes = await File(multiFaceImgPath).readAsBytes();

        await expectLater(
          () => ApiService.analyzeFacePhoto(
            multiFaceImgPath,
            imageBytes: bytes,
            analysisId: 'test_live_multi_03',
          ),
          throwsA(
            isA<AiAnalysisException>()
                .having((e) => e.errorCode, 'errorCode', 'multi_face')
                .having((e) => e.statusCode, 'statusCode', 422),
          ),
        );
      },
      skip: !liveEnabled || multiFaceImgPath.isEmpty,
    );

    test(
      '4. Foto kualitas buruk ditolak backend dengan errorCode quality_failed tanpa fallback palsu',
      () async {
        HttpOverrides.global = null;
        ApiService.setServerHost('127.0.0.1:8000');
        final bytes = await File(qFailImgPath).readAsBytes();

        await expectLater(
          () => ApiService.analyzeFacePhoto(
            qFailImgPath,
            imageBytes: bytes,
            analysisId: 'test_live_qfail_04',
          ),
          throwsA(
            isA<AiAnalysisException>()
                .having((e) => e.errorCode, 'errorCode', 'quality_failed')
                .having((e) => e.statusCode, 'statusCode', 422),
          ),
        );
      },
      skip: !liveEnabled || qFailImgPath.isEmpty,
    );

    test(
      '5. Tanpa GEMINI_API_KEY melempar AiAnalysisException api_key_missing dan TIDAK mengarang hasil',
      () async {
        GeminiConfig.setTestOverrides(apiKey: '');
        addTearDown(GeminiConfig.resetTestOverrides);
        final dummyJpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10]);

        await expectLater(
          () => ApiService.analyzeFacePhoto(
            'offline.jpg',
            imageBytes: dummyJpeg,
            analysisId: 'test_offline_05',
            requestTimeout: const Duration(seconds: 5),
          ),
          throwsA(
            isA<AiAnalysisException>()
                .having((e) => e.errorCode, 'errorCode', 'api_key_missing'),
          ),
        );
      },
    );

    testWidgets(
      '6. Kegagalan analisis pada LoadingPage TIDAK membuka HasilPage, TIDAK menyimpan riwayat, dan menampilkan tombol Retry & Retake',
      (tester) async {
        bool finishCalled = false;
        bool retakeCalled = false;
        int attempts = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: LoadingPage(
                  capturePayload: const KameraCapturePayload(
                    analysisId: 'anl_fail_06',
                    imagePath: 'no_face.jpg',
                  ),
                  userEmail: 'tester@byou.id',
                  autoTransitionDelay: Duration.zero,
                  onRetakePhoto: () {
                    retakeCalled = true;
                  },
                  analyzerOverride: () async {
                    attempts++;
                    throw const AiAnalysisException(
                      errorCode: 'no_face',
                      message: 'Wajah tidak terdeteksi pada foto.',
                      statusCode: 422,
                    );
                  },
                  onFinish: (_) {
                    finishCalled = true;
                  },
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(finishCalled, isFalse);
        expect(
          AnalysisHistoryStore.hasSession('tester@byou.id', 'anl_fail_06'),
          isFalse,
        );
        expect(find.text('Wajah Tidak Terdeteksi'), findsOneWidget);
        expect(find.text('Wajah tidak terdeteksi pada foto.'), findsOneWidget);
        expect(find.text('Ambil Foto Ulang'), findsOneWidget);
        expect(find.text('Coba Lagi'), findsOneWidget);

        await tester.tap(find.text('Coba Lagi'));
        await tester.pumpAndSettle();
        expect(attempts, 2);
        expect(finishCalled, isFalse);

        await tester.tap(find.text('Ambil Foto Ulang'));
        await tester.pumpAndSettle();
        expect(retakeCalled, isTrue);
      },
    );

    testWidgets(
      '7. HasilPage menampilkan Undertone sebagai Belum Tersedia (Segera Hadir) dan menampilkan Skin Tone & Personal Color asli',
      (tester) async {
        final apiResult = AnalysisResultModel.fromAnalyzeApiJson({
          'success': true,
          'status': 'completed',
          'model_status': 'EXPERIMENTAL MVP — PENDING FINAL VALIDATION',
          'skin_tone': {
            'label': 'Light',
            'confidence': 0.812,
            'hex': '#D8B29F',
          },
          'personal_color': {
            'label': 'Autumn',
            'confidence': 0.945,
          },
          'undertone': {
            'status': 'deferred',
            'label': null,
          },
          'quality_status': 'pass',
          'quality_warnings': [],
        });

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: HasilPage(
                  analysisResult: apiResult,
                  accountType: AccountType.premium,
                  onGoToRekomendasi: () {},
                ),
              ),
            ),
          ),
        );

        expect(find.text('Light'), findsOneWidget);
        expect(find.text('Autumn'), findsOneWidget);
        expect(find.text('Belum Tersedia'), findsOneWidget);
        expect(find.text('Undertone • Segera Hadir'), findsOneWidget);
        expect(find.text('Warm'), findsNothing);
        expect(find.text('Cool'), findsNothing);
        expect(find.text('Neutral'), findsNothing);
      },
    );

    test(
      '8. Rekomendasi produk tetap bekerja dengan Skin Tone & Personal Color saja ketika Undertone deferred',
      () {
        final analysis = AnalysisResultModel.fromAnalyzeApiJson({
          'skin_tone': {'label': 'Medium', 'confidence': 0.78, 'hex': '#A87C64'},
          'personal_color': {'label': 'Autumn', 'confidence': 0.91},
          'undertone': {'status': 'deferred', 'label': null},
        });

        final ranked = ProductMatchingHelper.evaluateCatalogProducts(
          kCatalogProducts,
          analysis: analysis,
        );

        expect(ranked, isNotEmpty);
        expect(ranked.first['isPersonalized'], isTrue);
        expect((ranked.first['matchScore'] as int), greaterThan(0));
        expect((ranked.first['matchScore'] as int), lessThanOrEqualTo(5));
        final whyMatch = (ranked.first['whyMatch'] ?? '').toString().toLowerCase();
        expect(whyMatch.contains('undertone'), isFalse);
      },
    );
  });
}
