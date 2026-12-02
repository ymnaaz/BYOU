import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

/// Helper untuk menormalisasi orientasi dan membalik horizontal (un-mirror)
/// hasil tangkapan kamera depan sehingga foto yang tersimpan/dikirim ke analisis
/// selalu tegak dan tidak dalam kondisi mirrored.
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
}
