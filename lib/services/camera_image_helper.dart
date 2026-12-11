import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

/// Hasil crop gambar sebenarnya dari viewport `InteractiveViewer`.
class CroppedImageResult {
  final Uint8List bytes;
  final int width;
  final int height;
  final ui.Rect sourceCropRect;

  const CroppedImageResult({
    required this.bytes,
    required this.width,
    required this.height,
    required this.sourceCropRect,
  });
}

/// Helper untuk menormalisasi orientasi, membalik horizontal (un-mirror)
/// hasil tangkapan kamera depan, serta melakukan crop gambar sebenarnya
/// dari posisi zoom/pan pada preview sebelum dikirim ke backend BYOU-AI.
class CameraImageHelper {
  /// Menormalisasi [rawBytes] (menghormati EXIF orientation bawaan decoder)
  /// dan membalik horizontal jika [flipHorizontal] bernilai `true` (kamera depan).
  ///
  /// Dimensi maksimum dibatasi ke [maxDimension] px agar proses cepat dan hemat memori.
  static Future<Uint8List> normalizeCapturedPhotoBytes(
    Uint8List rawBytes, {
    required bool flipHorizontal,
    int maxDimension = 1080,
  }) async {
    if (rawBytes.isEmpty) return rawBytes;

    try {
      final ui.Codec codec = await ui.instantiateImageCodec(rawBytes);
      final ui.FrameInfo frameInfo = await codec.getNextFrame();
      final ui.Image srcImage = frameInfo.image;

      final int srcW = srcImage.width;
      final int srcH = srcImage.height;
      if (srcW <= 0 || srcH <= 0) {
        srcImage.dispose();
        return rawBytes;
      }

      int targetW = srcW;
      int targetH = srcH;
      if (srcW > maxDimension || srcH > maxDimension) {
        if (srcW >= srcH) {
          targetW = maxDimension;
          targetH = (srcH * maxDimension / srcW).round().clamp(1, maxDimension);
        } else {
          targetH = maxDimension;
          targetW = (srcW * maxDimension / srcH).round().clamp(1, maxDimension);
        }
      }

      final ui.PictureRecorder recorder = ui.PictureRecorder();
      final ui.Canvas canvas = ui.Canvas(
        recorder,
        ui.Rect.fromLTWH(0, 0, targetW.toDouble(), targetH.toDouble()),
      );

      if (flipHorizontal) {
        canvas.translate(targetW.toDouble(), 0);
        canvas.scale(-1.0, 1.0);
      }

      final ui.Rect srcRect =
          ui.Rect.fromLTWH(0, 0, srcW.toDouble(), srcH.toDouble());
      final ui.Rect dstRect =
          ui.Rect.fromLTWH(0, 0, targetW.toDouble(), targetH.toDouble());
      final ui.Paint paint = ui.Paint()..filterQuality = ui.FilterQuality.high;

      canvas.drawImageRect(srcImage, srcRect, dstRect, paint);

      final ui.Picture picture = recorder.endRecording();
      final ui.Image outImage = await picture.toImage(targetW, targetH);
      final ByteData? pngData = await outImage.toByteData(
        format: ui.ImageByteFormat.png,
      );

      srcImage.dispose();
      outImage.dispose();

      if (pngData == null) return rawBytes;
      final Uint8List encoded = pngData.buffer.asUint8List();
      // Pastikan ukuran hasil normalisasi selalu di bawah batas 5 MB bucket `analysis-images`
      if (encoded.lengthInBytes > 4500000 && maxDimension > 720) {
        return await normalizeCapturedPhotoBytes(
          rawBytes,
          flipHorizontal: flipHorizontal,
          maxDimension: 720,
        );
      }
      return encoded;
    } catch (_) {
      return rawBytes;
    }
  }

  /// Menyimpan [normalizedBytes] ke file baru di direktori yang sama dengan [originalPath]
  /// agar file foto yang tersimpan pada disk juga sudah tidak mirrored.
  static Future<String> saveNormalizedPhotoFile(
    String originalPath,
    Uint8List normalizedBytes,
  ) async {
    try {
      final originalFile = File(originalPath);
      final dirPath = originalFile.parent.path;
      final outPath =
          '$dirPath/cocokin_capture_${DateTime.now().millisecondsSinceEpoch}.png';
      final outFile = File(outPath);
      await outFile.writeAsBytes(normalizedBytes, flush: true);
      return outFile.path;
    } catch (_) {
      return originalPath;
    }
  }

  /// Membaca dimensi piksel aktual (setelah normalisasi EXIF oleh codec Flutter)
  /// dari [imageBytes] tanpa mengubah konten gambar.
  static Future<ui.Size?> decodeImageDimensions(Uint8List imageBytes) async {
    if (imageBytes.isEmpty) return null;
    try {
      final ui.Codec codec = await ui.instantiateImageCodec(imageBytes);
      final ui.FrameInfo frameInfo = await codec.getNextFrame();
      final ui.Image img = frameInfo.image;
      final size = ui.Size(img.width.toDouble(), img.height.toDouble());
      img.dispose();
      return size;
    } catch (_) {
      return null;
    }
  }

  /// Menghitung skala `BoxFit.contain` agar seluruh foto muat di dalam [viewportSize].
  static double computeContainFitScale({
    required double srcWidth,
    required double srcHeight,
    required ui.Size viewportSize,
  }) {
    final double vpW = math.max(1.0, viewportSize.width);
    final double vpH = math.max(1.0, viewportSize.height);
    final double sW = math.max(1.0, srcWidth);
    final double sH = math.max(1.0, srcHeight);
    return math.min(vpW / sW, vpH / sH);
  }

  /// Menghitung skala `BoxFit.cover` penuh agar foto selalu memenuhi SELURUH
  /// [viewportSize] tanpa ruang kosong di sisi kiri/kanan/atas/bawah, sambil
  /// mempertahankan proporsi asli dan tetap membiarkan seluruh sisi foto digeser
  /// pada `InteractiveViewer(constrained: false)`.
  static double computeCoverFitScale({
    required double srcWidth,
    required double srcHeight,
    required ui.Size viewportSize,
  }) {
    final double vpW = math.max(1.0, viewportSize.width);
    final double vpH = math.max(1.0, viewportSize.height);
    final double sW = math.max(1.0, srcWidth);
    final double sH = math.max(1.0, srcHeight);
    return math.max(vpW / sW, vpH / sH);
  }

  /// Menghitung matriks translasi awal agar child gambar berukuran `childSize`
  /// berada tepat di tengah [viewportSize] pada `InteractiveViewer(constrained: false)`.
  static Float64List computeCenteredTransformStorage({
    required ui.Size childSize,
    required ui.Size viewportSize,
  }) {
    final double tx = (viewportSize.width - childSize.width) / 2.0;
    final double ty = (viewportSize.height - childSize.height) / 2.0;
    return Float64List.fromList(<double>[
      1.0, 0.0, 0.0, 0.0,
      0.0, 1.0, 0.0, 0.0,
      0.0, 0.0, 1.0, 0.0,
      tx, ty, 0.0, 1.0,
    ]);
  }

  /// Memetakan area crop [cropRectInViewport] pada viewport `InteractiveViewer`
  /// ke koordinat piksel asli gambar sumber [srcWidth] x [srcHeight].
  ///
  /// - Jika [useUnclippedContain] == `true` (mode galeri/preview baru): child pada
  ///   `InteractiveViewer(constrained: false)` berukuran tepat `(srcW * containScale, srcH * containScale)`
  ///   dengan `BoxFit.fill`, sehingga seluruh bagian foto (termasuk wajah di sisi kiri/kanan)
  ///   dapat digeser & dizoom tanpa pernah terpotong oleh layout box.
  /// - Jika [useUnclippedContain] == `false` (kompatibilitas lama `BoxFit.cover` pada `vpW x vpH`):
  ///   memetakan dengan `BoxFit.cover` dan membatasi koordinat child agar hanya piksel yang
  ///   benar-benar tampil di layar yang ikut dicrop.
  ///
  /// [matrixStorage] adalah `TransformationController.value.storage` (column-major 4x4).
  static ui.Rect computeSourceCropRect({
    required int srcWidth,
    required int srcHeight,
    required ui.Size viewportSize,
    required ui.Rect cropRectInViewport,
    required Float64List matrixStorage,
    bool useUnclippedContain = false,
    bool useUnclippedCover = false,
  }) {
    final double vpW = math.max(1.0, viewportSize.width);
    final double vpH = math.max(1.0, viewportSize.height);
    final double sW = math.max(1.0, srcWidth.toDouble());
    final double sH = math.max(1.0, srcHeight.toDouble());

    // Matrix4 column-major: scaleX = [0], scaleY = [5], tx = [12], ty = [13]
    final double scaleX = matrixStorage[0].abs() < 1e-6 ? 1.0 : matrixStorage[0];
    final double scaleY = matrixStorage[5].abs() < 1e-6 ? 1.0 : matrixStorage[5];
    final double tx = matrixStorage[12];
    final double ty = matrixStorage[13];

    if (useUnclippedCover || useUnclippedContain) {
      final double fitScale = useUnclippedCover
          ? computeCoverFitScale(
              srcWidth: sW,
              srcHeight: sH,
              viewportSize: viewportSize,
            )
          : computeContainFitScale(
              srcWidth: sW,
              srcHeight: sH,
              viewportSize: viewportSize,
            );
      final double childW = sW * fitScale;
      final double childH = sH * fitScale;

      final double rawLeft = (cropRectInViewport.left - tx) / scaleX;
      final double rawTop = (cropRectInViewport.top - ty) / scaleY;
      final double rawRight = (cropRectInViewport.right - tx) / scaleX;
      final double rawBottom = (cropRectInViewport.bottom - ty) / scaleY;

      // Clamp ke batas child yang benar-benar terlihat (0..childW, 0..childH)
      final double clampedChildLeft = rawLeft.clamp(0.0, childW);
      final double clampedChildTop = rawTop.clamp(0.0, childH);
      final double clampedChildRight = rawRight.clamp(0.0, childW);
      final double clampedChildBottom = rawBottom.clamp(0.0, childH);

      final double left = (clampedChildLeft / fitScale).clamp(0.0, sW - 1.0);
      final double top = (clampedChildTop / fitScale).clamp(0.0, sH - 1.0);
      final double right =
          (clampedChildRight / fitScale).clamp(left + 1.0, sW);
      final double bottom =
          (clampedChildBottom / fitScale).clamp(top + 1.0, sH);

      return ui.Rect.fromLTRB(left, top, right, bottom);
    }

    // Mode kompatibilitas lama: BoxFit.cover pada child berukuran vpW x vpH
    final double coverScale = math.max(vpW / sW, vpH / sH);
    final double drawnW = sW * coverScale;
    final double drawnH = sH * coverScale;
    final double offsetX = (vpW - drawnW) / 2.0;
    final double offsetY = (vpH - drawnH) / 2.0;

    ui.Offset viewportToSource(ui.Offset vpPt) {
      final double childX = ((vpPt.dx - tx) / scaleX).clamp(0.0, vpW);
      final double childY = ((vpPt.dy - ty) / scaleY).clamp(0.0, vpH);
      final double imgX = (childX - offsetX) / coverScale;
      final double imgY = (childY - offsetY) / coverScale;
      return ui.Offset(imgX, imgY);
    }

    final topLeft = viewportToSource(cropRectInViewport.topLeft);
    final bottomRight = viewportToSource(cropRectInViewport.bottomRight);

    final double left = topLeft.dx.clamp(0.0, sW - 1.0);
    final double top = topLeft.dy.clamp(0.0, sH - 1.0);
    final double right = bottomRight.dx.clamp(left + 1.0, sW);
    final double bottom = bottomRight.dy.clamp(top + 1.0, sH);

    return ui.Rect.fromLTRB(left, top, right, bottom);
  }

  /// Melakukan crop SEBENARNYA pada [imageBytes] (menghormati orientasi EXIF bawaan
  /// `ui.instantiateImageCodec`) berdasarkan posisi zoom/pan [matrixStorage] dan
  /// area crop [cropRectInViewport]. Mempertahankan rasio aspek tanpa distorsi.
  static Future<CroppedImageResult> cropImageFromViewport({
    required Uint8List imageBytes,
    required ui.Size viewportSize,
    required ui.Rect cropRectInViewport,
    required Float64List matrixStorage,
    bool useUnclippedContain = false,
    bool useUnclippedCover = false,
    int maxOutputDimension = 1080,
  }) async {
    final ui.Codec codec = await ui.instantiateImageCodec(imageBytes);
    final ui.FrameInfo frameInfo = await codec.getNextFrame();
    final ui.Image srcImage = frameInfo.image;

    try {
      final int srcW = srcImage.width;
      final int srcH = srcImage.height;
      final ui.Rect srcRect = computeSourceCropRect(
        srcWidth: srcW,
        srcHeight: srcH,
        viewportSize: viewportSize,
        cropRectInViewport: cropRectInViewport,
        matrixStorage: matrixStorage,
        useUnclippedContain: useUnclippedContain,
        useUnclippedCover: useUnclippedCover,
      );

      final double cropW = math.max(1.0, srcRect.width);
      final double cropH = math.max(1.0, srcRect.height);

      // Pertahankan rasio aspek hasil crop tanpa distorsi; batasi dimensi maks ke maxOutputDimension
      int outW = cropW.round().clamp(1, maxOutputDimension);
      int outH = cropH.round().clamp(1, maxOutputDimension);
      if (cropW > maxOutputDimension || cropH > maxOutputDimension) {
        if (cropW >= cropH) {
          outW = maxOutputDimension;
          outH = (cropH * maxOutputDimension / cropW)
              .round()
              .clamp(1, maxOutputDimension);
        } else {
          outH = maxOutputDimension;
          outW = (cropW * maxOutputDimension / cropH)
              .round()
              .clamp(1, maxOutputDimension);
        }
      }

      final ui.PictureRecorder recorder = ui.PictureRecorder();
      final ui.Canvas canvas = ui.Canvas(
        recorder,
        ui.Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble()),
      );
      final ui.Rect dstRect =
          ui.Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble());
      final ui.Paint paint = ui.Paint()..filterQuality = ui.FilterQuality.high;

      canvas.drawImageRect(srcImage, srcRect, dstRect, paint);

      final ui.Picture picture = recorder.endRecording();
      final ui.Image outImage = await picture.toImage(outW, outH);
      final ByteData? pngData = await outImage.toByteData(
        format: ui.ImageByteFormat.png,
      );
      outImage.dispose();

      if (pngData == null) {
        throw StateError('Gagal mengonversi hasil crop ke PNG.');
      }

      return CroppedImageResult(
        bytes: pngData.buffer.asUint8List(),
        width: outW,
        height: outH,
        sourceCropRect: srcRect,
      );
    } finally {
      srcImage.dispose();
    }
  }

  /// Menyimpan hasil crop ke file gambar baru pada disk agar terpisah dari file asli.
  static Future<String> saveCroppedPhotoFile(
    String originalPath,
    Uint8List croppedBytes,
  ) async {
    final ts = DateTime.now().millisecondsSinceEpoch;
    try {
      String dirPath;
      if (originalPath.isNotEmpty && originalPath != 'kamera_wajah.png') {
        final origDir = File(originalPath).parent;
        dirPath = origDir.existsSync() ? origDir.path : Directory.systemTemp.path;
      } else {
        dirPath = Directory.systemTemp.path;
      }
      final outPath = '$dirPath/byou_cropped_$ts.png';
      final outFile = File(outPath);
      await outFile.writeAsBytes(croppedBytes, flush: true);
      return outFile.path;
    } catch (_) {
      final fallback = File('${Directory.systemTemp.path}/byou_cropped_$ts.png');
      await fallback.writeAsBytes(croppedBytes, flush: true);
      return fallback.path;
    }
  }
}
