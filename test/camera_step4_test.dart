import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cocokin/halaman/kamera_page.dart';
import 'package:cocokin/services/app_storage_helper.dart';
import 'package:cocokin/services/camera_image_helper.dart';

/// Membuat PNG uji 4x2 piksel: sisi kiri (x=0,1) MERAH, sisi kanan (x=2,3) BIRU.
Future<Uint8List> _createLeftRedRightBluePng() async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder, const ui.Rect.fromLTWH(0, 0, 4, 2));
  canvas.drawRect(
    const ui.Rect.fromLTWH(0, 0, 2, 2),
    ui.Paint()..color = const ui.Color(0xFFFF0000),
  );
  canvas.drawRect(
    const ui.Rect.fromLTWH(2, 0, 2, 2),
    ui.Paint()..color = const ui.Color(0xFF0000FF),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(4, 2);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

Future<Uint8List> _decodeRgbaPixels(Uint8List pngBytes) async {
  final codec = await ui.instantiateImageCodec(pngBytes);
  final frame = await codec.getNextFrame();
  final img = frame.image;
  final raw = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
  img.dispose();
  return raw!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Step 4 — Camera Image Un-Mirror & Orientation Helper', () {
    test('Kamera depan (flipHorizontal: true) membalik gambar horizontal sehingga tidak mirrored', () async {
      final inputPng = await _createLeftRedRightBluePng();

      final unmirroredPng = await CameraImageHelper.normalizeCapturedPhotoBytes(
        inputPng,
        flipHorizontal: true,
      );

      final pixels = await _decodeRgbaPixels(unmirroredPng);
      // Piksel (x=0, y=0) sekarang harus BIRU (R=0, G=0, B=255)
      expect(pixels[0], lessThan(10));
      expect(pixels[2], greaterThan(245));

      // Piksel (x=3, y=0) sekarang harus MERAH (R=255, G=0, B=0)
      const rightIdx = 3 * 4;
      expect(pixels[rightIdx], greaterThan(245));
      expect(pixels[rightIdx + 2], lessThan(10));
    });

    test('Kamera belakang (flipHorizontal: false) mempertahankan orientasi kiri-kanan asli', () async {
      final inputPng = await _createLeftRedRightBluePng();

      final outputPng = await CameraImageHelper.normalizeCapturedPhotoBytes(
        inputPng,
        flipHorizontal: false,
      );

      final pixels = await _decodeRgbaPixels(outputPng);
      // Piksel (x=0, y=0) tetap MERAH
      expect(pixels[0], greaterThan(245));
      expect(pixels[2], lessThan(10));

      // Piksel (x=3, y=0) tetap BIRU
      const rightIdx = 3 * 4;
      expect(pixels[rightIdx], lessThan(10));
      expect(pixels[rightIdx + 2], greaterThan(245));
    });

    test('saveNormalizedPhotoFile menyimpan file hasil un-mirror ke disk', () async {
      final inputPng = await _createLeftRedRightBluePng();
      final tempOrigin = File(
        '${Directory.systemTemp.path}/cocokin_orig_${DateTime.now().microsecondsSinceEpoch}.jpg',
      );
      final savedPath = await CameraImageHelper.saveNormalizedPhotoFile(
        tempOrigin.path,
        inputPng,
      );
      final savedFile = File(savedPath);
      expect(savedFile.existsSync(), isTrue);
      expect(savedFile.lengthSync(), greaterThan(0));
      savedFile.deleteSync();
    });
  });

  group('Step 4 — Camera Switch Logic (Depan <-> Belakang)', () {
    test('Switch camera berpindah langsung antara Depan dan Belakang meski ada banyak lensa belakang', () {
      const cameras = [
        CameraDescription(
          name: '0',
          lensDirection: CameraLensDirection.back,
          sensorOrientation: 90,
        ),
        CameraDescription(
          name: '1',
          lensDirection: CameraLensDirection.front,
          sensorOrientation: 270,
        ),
        CameraDescription(
          name: '2',
          lensDirection: CameraLensDirection.back,
          sensorOrientation: 90,
        ),
        CameraDescription(
          name: '3',
          lensDirection: CameraLensDirection.back,
          sensorOrientation: 90,
        ),
      ];

      // Dari depan (1) -> belakang (0)
      expect(findSwitchedCameraIndex(cameras, 1), 0);
      // Dari belakang (0) -> depan (1)
      expect(findSwitchedCameraIndex(cameras, 0), 1);
    });
  });

  group('Step 4 — KameraPage UI Single Switch Control', () {
    testWidgets('Hanya ada tepat satu tombol switch kamera (tidak ada tombol ganda)', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: KameraPage(
                onCapture: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Tombol ganda di kanan atas sudah dihapus
      expect(find.byIcon(Icons.cameraswitch_outlined), findsNothing);
      // Hanya ada satu tombol switch kamera di bagian kontrol bawah
      expect(find.byIcon(Icons.flip_camera_android_outlined), findsOneWidget);
      expect(find.text('Putar'), findsOneWidget);
    });
  });

  group('Bagian 5 — Resolusi Permission Kamera & AppStorageHelper', () {
    test('resolveCameraPermissionStatus membedakan granted, denied, dan permanentlyDenied secara akurat', () {
      expect(
        resolveCameraPermissionStatus(granted: true),
        CameraPermissionStatus.granted,
      );
      expect(
        resolveCameraPermissionStatus(
          granted: false,
          shouldShowRationale: true,
          deniedCount: 1,
        ),
        CameraPermissionStatus.denied,
      );
      expect(
        resolveCameraPermissionStatus(
          granted: false,
          shouldShowRationale: false,
          deniedCount: 1,
        ),
        CameraPermissionStatus.permanentlyDenied,
      );
      expect(
        resolveCameraPermissionStatus(
          granted: false,
          errorCode: 'cameraAccessDeniedWithoutPrompt',
          deniedCount: 1,
        ),
        CameraPermissionStatus.permanentlyDenied,
      );
    });

    test('AppStorageHelper mengembalikan file persisten yang dapat ditulis dan dibaca', () {
      final tempDir = Directory.systemTemp.createTempSync('cocokin_storage_');
      AppStorageHelper.baseDirOverrideForTest = tempDir.path;
      try {
        final file = AppStorageHelper.getAppFile('test_session.json');
        expect(file, isNotNull);
        file!.writeAsStringSync('{"ok":true}');
        expect(file.existsSync(), isTrue);
        expect(file.readAsStringSync(), '{"ok":true}');
      } finally {
        AppStorageHelper.baseDirOverrideForTest = null;
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      }
    });
  });
}
