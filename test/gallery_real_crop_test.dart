import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cocokin/halaman/kamera_page.dart';
import 'package:cocokin/halaman/loading_page.dart';
import 'package:cocokin/services/api_service.dart';
import 'package:cocokin/services/camera_image_helper.dart';

/// Membuat gambar PNG sintetis dengan beberapa panel warna berbeda (simulasi 1, 2, atau 3 wajah)
/// sehingga kita dapat memverifikasi secara piksel-akurat wilayah mana yang benar-benar masuk ke hasil crop.
Future<Uint8List> _createStripedPng({
  required int width,
  required int height,
  required List<ui.Color> horizontalStripes,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(
    recorder,
    ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
  );
  final stripeW = width / horizontalStripes.length;
  for (int i = 0; i < horizontalStripes.length; i++) {
    final paint = ui.Paint()..color = horizontalStripes[i];
    canvas.drawRect(
      ui.Rect.fromLTWH(i * stripeW, 0, stripeW + 1, height.toDouble()),
      paint,
    );
  }
  final picture = recorder.endRecording();
  final img = await picture.toImage(width, height);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  return data!.buffer.asUint8List();
}

/// Membuat gambar PNG 2x2 kuadran warna berbeda untuk uji zoom + pan di posisi berbeda.
Future<Uint8List> _createQuadrantPng({
  required int width,
  required int height,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(
    recorder,
    ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
  );
  final hw = width / 2.0;
  final hh = height / 2.0;
  // Kiri-atas: Merah, Kanan-atas: Hijau, Kiri-bawah: Biru, Kanan-bawah: Kuning
  canvas.drawRect(ui.Rect.fromLTWH(0, 0, hw, hh), ui.Paint()..color = const ui.Color(0xFFD9534F));
  canvas.drawRect(ui.Rect.fromLTWH(hw, 0, hw, hh), ui.Paint()..color = const ui.Color(0xFF5CB85C));
  canvas.drawRect(ui.Rect.fromLTWH(0, hh, hw, hh), ui.Paint()..color = const ui.Color(0xFF428BCA));
  canvas.drawRect(ui.Rect.fromLTWH(hw, hh, hw, hh), ui.Paint()..color = const ui.Color(0xFFF0AD4E));
  final picture = recorder.endRecording();
  final img = await picture.toImage(width, height);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  img.dispose();
  return data!.buffer.asUint8List();
}

/// Mengambil rata-rata warna RGB dari gambar hasil crop.
Future<List<double>> _meanRgb(Uint8List pngBytes) async {
  final codec = await ui.instantiateImageCodec(pngBytes);
  final frame = await codec.getNextFrame();
  final img = frame.image;
  final rgba = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
  img.dispose();
  final bytes = rgba!.buffer.asUint8List();
  double r = 0, g = 0, b = 0;
  final count = bytes.length ~/ 4;
  for (int i = 0; i < bytes.length; i += 4) {
    r += bytes[i];
    g += bytes[i + 1];
    b += bytes[i + 2];
  }
  return [r / count, g / count, b / count];
}

/// Membangun matriks zoom + pan yang memusatkan titik sumber (targetSrcX, targetSrcY)
/// tepat ke tengah `cropRect` pada mode `useUnclippedContain: true`.
Float64List _matrixFocusingSourcePoint({
  required int srcW,
  required int srcH,
  required ui.Size viewportSize,
  required ui.Rect cropRect,
  required double targetSrcX,
  required double targetSrcY,
  required double zoomScale,
}) {
  final containScale = CameraImageHelper.computeContainFitScale(
    srcWidth: srcW.toDouble(),
    srcHeight: srcH.toDouble(),
    viewportSize: viewportSize,
  );
  final childX = targetSrcX * containScale;
  final childY = targetSrcY * containScale;
  final tx = cropRect.center.dx - childX * zoomScale;
  final ty = cropRect.center.dy - childY * zoomScale;
  return Float64List.fromList(<double>[
    zoomScale, 0.0, 0.0, 0.0,
    0.0, zoomScale, 0.0, 0.0,
    0.0, 0.0, 1.0, 0.0,
    tx, ty, 0.0, 1.0,
  ]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const viewport = ui.Size(340, 360);
  final cropRect = KameraPage.computeCropRect(viewport);

  group('Gallery Real Image Cropping — 6 Skenario Wajib', () {
    test('1. Foto satu orang tanpa zoom -> hasil crop mencakup area wajah penuh tanpa distorsi', () async {
      // Foto portrait 600x800 (1 subjek berwarna kulit netral merata)
      final png = await _createStripedPng(
        width: 600,
        height: 800,
        horizontalStripes: const [ui.Color(0xFFC89B7B)],
      );
      final containScale = CameraImageHelper.computeContainFitScale(
        srcWidth: 600,
        srcHeight: 800,
        viewportSize: viewport,
      );
      final centered = CameraImageHelper.computeCenteredTransformStorage(
        childSize: ui.Size(600 * containScale, 800 * containScale),
        viewportSize: viewport,
      );

      final cropped = await CameraImageHelper.cropImageFromViewport(
        imageBytes: png,
        viewportSize: viewport,
        cropRectInViewport: cropRect,
        matrixStorage: centered,
        useUnclippedContain: true,
      );

      expect(cropped.width, greaterThan(400));
      expect(cropped.height, greaterThan(500));
      expect(cropped.sourceCropRect.left, greaterThanOrEqualTo(0));
      expect(cropped.sourceCropRect.right, lessThanOrEqualTo(600));
      final rgb = await _meanRgb(cropped.bytes);
      expect(rgb[0], closeTo(200, 6));
      expect(rgb[1], closeTo(155, 6));
      expect(rgb[2], closeTo(123, 6));
    });

    test('2. Foto dua orang, zoom ke wajah kiri atau kanan -> hasil crop HANYA berisi 1 wajah terpilih', () async {
      // Landscape 1200x600: Kiri = Orang 1 (Merah), Kanan = Orang 2 (Biru)
      final png = await _createStripedPng(
        width: 1200,
        height: 600,
        horizontalStripes: const [ui.Color(0xFFD9534F), ui.Color(0xFF428BCA)],
      );

      // Zoom 3.0x ke Orang 1 (pusat di x=280, y=300)
      final matLeft = _matrixFocusingSourcePoint(
        srcW: 1200,
        srcH: 600,
        viewportSize: viewport,
        cropRect: cropRect,
        targetSrcX: 280,
        targetSrcY: 300,
        zoomScale: 3.0,
      );
      final cropLeft = await CameraImageHelper.cropImageFromViewport(
        imageBytes: png,
        viewportSize: viewport,
        cropRectInViewport: cropRect,
        matrixStorage: matLeft,
        useUnclippedContain: true,
      );
      expect(cropLeft.sourceCropRect.right, lessThan(600),
          reason: 'Area Orang 2 (x >= 600) tidak boleh masuk ke hasil crop Orang 1');
      final rgbLeft = await _meanRgb(cropLeft.bytes);
      expect(rgbLeft[0], greaterThan(200)); // Dominan merah (Orang 1)
      expect(rgbLeft[2], lessThan(100)); // Tidak mengandung biru (Orang 2)

      // Zoom 3.0x ke Orang 2 (pusat di x=920, y=300)
      final matRight = _matrixFocusingSourcePoint(
        srcW: 1200,
        srcH: 600,
        viewportSize: viewport,
        cropRect: cropRect,
        targetSrcX: 920,
        targetSrcY: 300,
        zoomScale: 3.0,
      );
      final cropRight = await CameraImageHelper.cropImageFromViewport(
        imageBytes: png,
        viewportSize: viewport,
        cropRectInViewport: cropRect,
        matrixStorage: matRight,
        useUnclippedContain: true,
      );
      expect(cropRight.sourceCropRect.left, greaterThan(600),
          reason: 'Area Orang 1 (x < 600) tidak boleh masuk ke hasil crop Orang 2');
      final rgbRight = await _meanRgb(cropRight.bytes);
      expect(rgbRight[2], greaterThan(180)); // Dominan biru (Orang 2)
      expect(rgbRight[0], lessThan(90)); // Tidak mengandung merah (Orang 1)
    });

    test('3. Foto tiga orang (kiri, tengah, kanan) -> masing-masing wajah dapat diisolasi penuh tanpa clipping', () async {
      // Wide 1500x500: Orang 1 (Merah 0..500), Orang 2 (Hijau 500..1000), Orang 3 (Biru 1000..1500)
      final png = await _createStripedPng(
        width: 1500,
        height: 500,
        horizontalStripes: const [
          ui.Color(0xFFD9534F),
          ui.Color(0xFF5CB85C),
          ui.Color(0xFF428BCA),
        ],
      );

      // Isolasi Orang 1 (paling kiri — sebelumnya tidak terjangkau oleh BoxFit.cover!)
      final matP1 = _matrixFocusingSourcePoint(
        srcW: 1500,
        srcH: 500,
        viewportSize: viewport,
        cropRect: cropRect,
        targetSrcX: 250,
        targetSrcY: 250,
        zoomScale: 4.0,
      );
      final cropP1 = await CameraImageHelper.cropImageFromViewport(
        imageBytes: png,
        viewportSize: viewport,
        cropRectInViewport: cropRect,
        matrixStorage: matP1,
        useUnclippedContain: true,
      );
      expect(cropP1.sourceCropRect.right, lessThan(500));
      final rgbP1 = await _meanRgb(cropP1.bytes);
      expect(rgbP1[0], greaterThan(200));

      // Isolasi Orang 3 (paling kanan)
      final matP3 = _matrixFocusingSourcePoint(
        srcW: 1500,
        srcH: 500,
        viewportSize: viewport,
        cropRect: cropRect,
        targetSrcX: 1250,
        targetSrcY: 250,
        zoomScale: 4.0,
      );
      final cropP3 = await CameraImageHelper.cropImageFromViewport(
        imageBytes: png,
        viewportSize: viewport,
        cropRectInViewport: cropRect,
        matrixStorage: matP3,
        useUnclippedContain: true,
      );
      expect(cropP3.sourceCropRect.left, greaterThan(1000));
      final rgbP3 = await _meanRgb(cropP3.bytes);
      expect(rgbP3[2], greaterThan(180));
    });

    testWidgets(
      '4. Foto dua orang masih mencakup keduanya -> multi_face ditolak dan tampilkan instruksi zoom/crop ulang',
      (tester) async {
        // Verifikasi crop tanpa zoom masih mencakup kedua wilayah (x < 600 & x > 600)
        final cropBoth = await tester.runAsync(() async {
          final png = await _createStripedPng(
            width: 1200,
            height: 600,
            horizontalStripes: const [ui.Color(0xFFD9534F), ui.Color(0xFF428BCA)],
          );
          final containScale = CameraImageHelper.computeContainFitScale(
            srcWidth: 1200,
            srcHeight: 600,
            viewportSize: viewport,
          );
          final centered = CameraImageHelper.computeCenteredTransformStorage(
            childSize: ui.Size(1200 * containScale, 600 * containScale),
            viewportSize: viewport,
          );
          return CameraImageHelper.cropImageFromViewport(
            imageBytes: png,
            viewportSize: viewport,
            cropRectInViewport: cropRect,
            matrixStorage: centered,
            useUnclippedContain: true,
          );
        });
        expect(cropBoth, isNotNull);
        expect(cropBoth!.sourceCropRect.left, lessThan(500));
        expect(cropBoth.sourceCropRect.right, greaterThan(700));

        // Verifikasi LoadingPage menampilkan pesan instruksi zoom/crop saat backend menolak multi_face
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: LoadingPage(
                  onFinish: (_) {},
                  onRetakePhoto: () {},
                  analyzerOverride: () async {
                    throw const AiAnalysisException(
                      errorCode: 'multi_face',
                      message:
                          'Terdeteksi lebih dari satu wajah. Gunakan foto yang hanya menampilkan satu wajah.',
                      statusCode: 422,
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Terdeteksi Lebih dari Satu Wajah'), findsOneWidget);
        expect(find.textContaining('Perbesar (zoom) atau atur ulang posisi area crop'), findsOneWidget);
      },
    );

    test('5. Foto portrait (normalisasi EXIF tegak) -> dimensi tegak & rasio aspek tetap terjaga', () async {
      final portraitRaw = await _createStripedPng(
        width: 900,
        height: 1600,
        horizontalStripes: const [ui.Color(0xFFC89B7B)],
      );
      final normalized = await CameraImageHelper.normalizeCapturedPhotoBytes(
        portraitRaw,
        flipHorizontal: false,
        maxDimension: 1440,
      );
      final dims = await CameraImageHelper.decodeImageDimensions(normalized);
      expect(dims, isNotNull);
      expect(dims!.height, greaterThan(dims.width));
      expect(dims.height, closeTo(1440, 2));
      expect(dims.width, closeTo(810, 2));
    });

    test('6. Foto dengan zoom dan pan pada 4 kuadran berbeda -> crop presisi sesuai posisi yang dipilih', () async {
      final quadPng = await _createQuadrantPng(width: 1000, height: 1000);

      // Kuadran kiri-atas (Merah)
      final cTL = await CameraImageHelper.cropImageFromViewport(
        imageBytes: quadPng,
        viewportSize: viewport,
        cropRectInViewport: cropRect,
        matrixStorage: _matrixFocusingSourcePoint(
          srcW: 1000,
          srcH: 1000,
          viewportSize: viewport,
          cropRect: cropRect,
          targetSrcX: 250,
          targetSrcY: 250,
          zoomScale: 3.0,
        ),
        useUnclippedContain: true,
      );
      final rgbTL = await _meanRgb(cTL.bytes);
      expect(rgbTL[0], greaterThan(200));
      expect(rgbTL[1], lessThan(100));

      // Kuadran kanan-bawah (Kuning: R~240, G~173, B~78)
      final cBR = await CameraImageHelper.cropImageFromViewport(
        imageBytes: quadPng,
        viewportSize: viewport,
        cropRectInViewport: cropRect,
        matrixStorage: _matrixFocusingSourcePoint(
          srcW: 1000,
          srcH: 1000,
          viewportSize: viewport,
          cropRect: cropRect,
          targetSrcX: 750,
          targetSrcY: 750,
          zoomScale: 3.0,
        ),
        useUnclippedContain: true,
      );
      final rgbBR = await _meanRgb(cBR.bytes);
      expect(rgbBR[0], greaterThan(220));
      expect(rgbBR[1], greaterThan(150));
      expect(rgbBR[2], lessThan(100));
    });

    test('7. Mode full-bleed unclipped cover -> nol ruang kosong kiri/kanan & crop 1:1 WYSIWYG untuk portrait & 2 orang', () async {
      final fullCropRect = KameraPage.computeCropRect(viewport);
      expect(fullCropRect, const ui.Rect.fromLTWH(0, 0, 340, 360));

      // (A) Portrait 810x1440: childW tepat 340 (tidak ada ruang kosong kiri/kanan)
      final coverScalePortrait = CameraImageHelper.computeCoverFitScale(
        srcWidth: 810,
        srcHeight: 1440,
        viewportSize: viewport,
      );
      expect(810 * coverScalePortrait, closeTo(viewport.width, 0.01));
      expect(1440 * coverScalePortrait, greaterThan(viewport.height));

      // (B) Landscape 2 orang 1200x600: geser ke kiri (tx=0) -> hanya Orang 1 (Merah), Orang 2 (Biru) terpotong habis
      final twoPersonPng = await _createStripedPng(
        width: 1200,
        height: 600,
        horizontalStripes: const [ui.Color(0xFFD9534F), ui.Color(0xFF428BCA)],
      );
      final coverScaleLand = CameraImageHelper.computeCoverFitScale(
        srcWidth: 1200,
        srcHeight: 600,
        viewportSize: viewport,
      );
      expect(600 * coverScaleLand, closeTo(viewport.height, 0.01));
      expect(1200 * coverScaleLand, greaterThan(viewport.width));

      // Pan ke tepi kiri (tx=0, ty=0, scale=1.0) -> memilih Orang 1
      final matLeftOnly = Float64List.fromList(<double>[
        1.0, 0.0, 0.0, 0.0,
        0.0, 1.0, 0.0, 0.0,
        0.0, 0.0, 1.0, 0.0,
        0.0, 0.0, 0.0, 1.0,
      ]);
      final croppedLeft = await CameraImageHelper.cropImageFromViewport(
        imageBytes: twoPersonPng,
        viewportSize: viewport,
        cropRectInViewport: fullCropRect,
        matrixStorage: matLeftOnly,
        useUnclippedCover: true,
      );
      expect(croppedLeft.sourceCropRect.right, lessThan(600));
      final rgbLeft = await _meanRgb(croppedLeft.bytes);
      expect(rgbLeft[0], greaterThan(200));
      expect(rgbLeft[2], lessThan(100));
    });
  });
}
