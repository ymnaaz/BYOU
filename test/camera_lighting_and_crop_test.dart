import 'dart:io';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cocokin/halaman/kamera_page.dart';
import 'package:cocokin/services/api_service.dart';
import 'package:cocokin/services/camera_image_helper.dart';
import 'package:cocokin/services/lighting_quality_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BYOU Camera Lighting Detection & Gallery Real Crop — 10 Skenario Wajib', () {
    late String savedHost;
    late int savedPort;

    setUp(() {
      savedHost = ApiService.serverHost;
      savedPort = ApiService.serverPort;
    });

    tearDown(() {
      ApiService.serverHost = savedHost;
      ApiService.serverPort = savedPort;
    });

    final live = Platform.environment['BYOU_AI_LIVE_TEST'] == '1';
    final normalPath = Platform.environment['BYOU_TEST_NORMAL'] ?? '';
    final yellowPath = Platform.environment['BYOU_TEST_YELLOW'] ?? '';
    final bluePath = Platform.environment['BYOU_TEST_BLUE'] ?? '';
    final darkPath = Platform.environment['BYOU_TEST_DARK'] ?? '';
    final shadowPath = Platform.environment['BYOU_TEST_SHADOW'] ?? '';
    final twoFacesPath = Platform.environment['BYOU_TEST_TWO_FACES'] ?? '';

    test(
      '1. Kamera cahaya alami merata -> LightingQuality good & backend completed (200)',
      () async {
        HttpOverrides.global = null;
        ApiService.setServerHost('127.0.0.1:8000');
        final bytes = await File(normalPath).readAsBytes();

        final assessment = await LightingQualityHelper.evaluateImageBytes(bytes);
        expect(assessment.isAcceptable, isTrue, reason: '${assessment.statusLabel}: ${assessment.instruction}');
        expect(assessment.condition, LightingCondition.good);

        final res = await ApiService.analyzeFacePhoto(normalPath, imageBytes: bytes);
        expect(['Light', 'Medium', 'Deep'], contains(res.skinTone));
        expect(['Spring', 'Summer', 'Autumn', 'Winter'], contains(res.personalColor));
        expect(res.isUndertoneDeferred, isTrue);
      },
      skip: !live || normalPath.isEmpty,
    );

    test(
      '2. Kamera dengan lampu kuning -> LightingQuality warmColorCast & ditolak backend',
      () async {
        HttpOverrides.global = null;
        ApiService.setServerHost('127.0.0.1:8000');
        final bytes = await File(yellowPath).readAsBytes();

        final assessment = await LightingQualityHelper.evaluateImageBytes(bytes);
        expect(assessment.isAcceptable, isFalse);
        expect(assessment.condition, LightingCondition.warmColorCast);
        expect(assessment.instruction.toLowerCase(), contains('kuning'));

        await expectLater(
          () => ApiService.analyzeFacePhoto(yellowPath, imageBytes: bytes),
          throwsA(isA<AiAnalysisException>()),
        );
      },
      skip: !live || yellowPath.isEmpty,
    );

    test(
      '3. Kamera dengan lampu putih/biru ekstrem -> LightingQuality coolColorCast & ditolak backend',
      () async {
        HttpOverrides.global = null;
        ApiService.setServerHost('127.0.0.1:8000');
        final bytes = await File(bluePath).readAsBytes();

        final assessment = await LightingQualityHelper.evaluateImageBytes(bytes);
        expect(assessment.isAcceptable, isFalse);
        expect(assessment.condition, LightingCondition.coolColorCast);
        expect(assessment.instruction.toLowerCase(), contains('biru'));

        await expectLater(
          () => ApiService.analyzeFacePhoto(bluePath, imageBytes: bytes),
          throwsA(isA<AiAnalysisException>()),
        );
      },
      skip: !live || bluePath.isEmpty,
    );

    test(
      '4. Kamera dalam kondisi gelap -> LightingQuality underexposed & ditolak backend',
      () async {
        HttpOverrides.global = null;
        ApiService.setServerHost('127.0.0.1:8000');
        final bytes = await File(darkPath).readAsBytes();

        final assessment = await LightingQualityHelper.evaluateImageBytes(bytes);
        expect(assessment.isAcceptable, isFalse);
        expect(assessment.condition, LightingCondition.underexposed);
        expect(assessment.instruction.toLowerCase(), contains('gelap'));

        await expectLater(
          () => ApiService.analyzeFacePhoto(darkPath, imageBytes: bytes),
          throwsA(isA<AiAnalysisException>()),
        );
      },
      skip: !live || darkPath.isEmpty,
    );

    test(
      '5. Kamera pencahayaan satu sisi (shadow ekstrem) -> LightingQuality shadow/uneven & ditolak backend',
      () async {
        HttpOverrides.global = null;
        ApiService.setServerHost('127.0.0.1:8000');
        final bytes = await File(shadowPath).readAsBytes();

        final assessment = await LightingQualityHelper.evaluateImageBytes(bytes);
        expect(assessment.isAcceptable, isFalse);
        expect(
          [LightingCondition.extremeShadow, LightingCondition.unevenLighting],
          contains(assessment.condition),
        );

        await expectLater(
          () => ApiService.analyzeFacePhoto(shadowPath, imageBytes: bytes),
          throwsA(isA<AiAnalysisException>()),
        );
      },
      skip: !live || shadowPath.isEmpty,
    );

    test(
      '6. Foto galeri dua orang tanpa crop -> ditolak backend dengan multi_face (422)',
      () async {
        HttpOverrides.global = null;
        ApiService.setServerHost('127.0.0.1:8000');
        final bytes = await File(twoFacesPath).readAsBytes();

        await expectLater(
          () => ApiService.analyzeFacePhoto(twoFacesPath, imageBytes: bytes),
          throwsA(
            isA<AiAnalysisException>()
                .having((e) => e.errorCode, 'errorCode', 'multi_face')
                .having((e) => e.statusCode, 'statusCode', 422),
          ),
        );
      },
      skip: !live || twoFacesPath.isEmpty,
    );

    test(
      '7. Foto galeri dua orang yang dicrop menjadi satu wajah -> file baru & LOLOS backend (200)',
      () async {
        HttpOverrides.global = null;
        ApiService.setServerHost('127.0.0.1:8000');
        final origBytes = await File(twoFacesPath).readAsBytes();

        // Viewport 320x360; gambar 2 wajah berdampingan (landscape 2:1).
        // Dengan BoxFit.cover, gambar sudah ter-scale tinggi=360 (drawnW=720, offsetX=-200).
        // Pan ke kanan (+180px) memusatkan wajah kiri tepat di dalam cropRect!
        const vp = ui.Size(320, 360);
        final cropRect = KameraPage.computeCropRect(vp);
        final matrix = Matrix4.identity()..translateByDouble(180.0, 0.0, 0.0, 1.0);

        final cropped = await CameraImageHelper.cropImageFromViewport(
          imageBytes: origBytes,
          viewportSize: vp,
          cropRectInViewport: cropRect,
          matrixStorage: matrix.storage,
        );
        final savedCropPath = await CameraImageHelper.saveCroppedPhotoFile(
          twoFacesPath,
          cropped.bytes,
        );
        try {
          expect(savedCropPath, isNot(equals(twoFacesPath)));
          expect(File(savedCropPath).existsSync(), isTrue);
          expect(cropped.bytes.length, isNot(equals(origBytes.length)));

          final res = await ApiService.analyzeFacePhoto(
            savedCropPath,
            imageBytes: cropped.bytes,
          );
          expect(['Light', 'Medium', 'Deep'], contains(res.skinTone));
          expect(['Spring', 'Summer', 'Autumn', 'Winter'], contains(res.personalColor));
          expect(res.isUndertoneDeferred, isTrue);
        } finally {
          final f = File(savedCropPath);
          if (f.existsSync()) f.deleteSync();
        }
      },
      skip: !live || twoFacesPath.isEmpty,
    );

    test(
      '8. Foto galeri satu wajah tanpa crop (default framing) -> LOLOS backend (200)',
      () async {
        HttpOverrides.global = null;
        ApiService.setServerHost('127.0.0.1:8000');
        final origBytes = await File(normalPath).readAsBytes();

        final res = await ApiService.analyzeFacePhoto(
          normalPath,
          imageBytes: origBytes,
        );
        expect(['Light', 'Medium', 'Deep'], contains(res.skinTone));
        expect(['Spring', 'Summer', 'Autumn', 'Winter'], contains(res.personalColor));
      },
      skip: !live || normalPath.isEmpty,
    );

    test(
      '9. Foto hasil crop terlalu dekat (zoom 3.5x) -> tetap DITOLAK oleh Quality Gate backend',
      () async {
        HttpOverrides.global = null;
        ApiService.setServerHost('127.0.0.1:8000');
        final origBytes = await File(normalPath).readAsBytes();

        const vp = ui.Size(320, 360);
        final cropRect = KameraPage.computeCropRect(vp);
        // Zoom 3.6x ke bagian atas wajah -> wajah terpotong signifikan
        final matrix = Matrix4.identity()
          ..translateByDouble(160.0, 180.0, 0.0, 1.0)
          ..scaleByDouble(3.6, 3.6, 1.0, 1.0)
          ..translateByDouble(-160.0, -100.0, 0.0, 1.0);

        final cropped = await CameraImageHelper.cropImageFromViewport(
          imageBytes: origBytes,
          viewportSize: vp,
          cropRectInViewport: cropRect,
          matrixStorage: matrix.storage,
        );

        await expectLater(
          () => ApiService.analyzeFacePhoto(
            'too_close_crop.png',
            imageBytes: cropped.bytes,
          ),
          throwsA(
            isA<AiAnalysisException>()
                .having((e) => e.statusCode, 'statusCode', 422),
          ),
        );
      },
      skip: !live || normalPath.isEmpty,
    );

    test(
      '10. Foto hasil crop yang masih berisi dua wajah -> DITOLAK backend dengan multi_face (422)',
      () async {
        HttpOverrides.global = null;
        ApiService.setServerHost('127.0.0.1:8000');
        final origBytes = await File(twoFacesPath).readAsBytes();

        // Zoom out 0.55x sehingga kedua wajah tetap masuk dalam cropRect
        const vp = ui.Size(320, 360);
        final cropRect = KameraPage.computeCropRect(vp);
        final matrix = Matrix4.identity()
          ..translateByDouble(160.0, 180.0, 0.0, 1.0)
          ..scaleByDouble(0.50, 0.50, 1.0, 1.0)
          ..translateByDouble(-160.0, -180.0, 0.0, 1.0);

        final cropped = await CameraImageHelper.cropImageFromViewport(
          imageBytes: origBytes,
          viewportSize: vp,
          cropRectInViewport: cropRect,
          matrixStorage: matrix.storage,
        );

        await expectLater(
          () => ApiService.analyzeFacePhoto(
            'still_two_faces_crop.png',
            imageBytes: cropped.bytes,
          ),
          throwsA(
            isA<AiAnalysisException>()
                .having((e) => e.errorCode, 'errorCode', 'multi_face')
                .having((e) => e.statusCode, 'statusCode', 422),
          ),
        );
      },
      skip: !live || twoFacesPath.isEmpty,
    );

    testWidgets(
      'Widget KameraPage: tampilan preview sederhana tanpa oval/status cahaya menyesatkan & kirim hasil crop',
      (tester) async {
        final samplePng = await tester.runAsync(() async {
          final rec = ui.PictureRecorder();
          final canvas = ui.Canvas(rec, const ui.Rect.fromLTWH(0, 0, 240, 420));
          canvas.drawRect(
            const ui.Rect.fromLTWH(0, 0, 240, 420),
            ui.Paint()..color = const ui.Color(0xFFC89B7B),
          );
          final img = await rec.endRecording().toImage(240, 420);
          final data = (await img.toByteData(format: ui.ImageByteFormat.png))!
              .buffer
              .asUint8List();
          img.dispose();
          return data;
        });

        KameraCapturePayload? captured;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: KameraPage(
                  initialPreviewBytes: samplePng,
                  initialPreviewPath: 'portrait_test.png',
                  onCapture: (p) => captured = p,
                ),
              ),
            ),
          ),
        );
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
        await tester.pumpAndSettle();

        // Tidak ada status cahaya menyesatkan ataupun instruksi oval
        expect(find.text('Cahaya Baik'), findsNothing);
        expect(find.text('Terlalu Gelap'), findsNothing);
        expect(find.textContaining('oval'), findsNothing);

        final btn = find.text('Gunakan Foto & Analisis →');
        await tester.ensureVisible(btn);
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(btn);
          for (int i = 0; i < 30 && captured == null; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 100));
          }
        });
        await tester.pump();

        expect(captured, isNotNull);
        expect(captured!.imageBytes, isNotNull);
        expect(captured!.imageBytes!.isNotEmpty, isTrue);
      },
    );
  });
}
