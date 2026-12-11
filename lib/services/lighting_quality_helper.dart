import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:camera/camera.dart';

/// Kondisi pencahayaan yang dideteksi secara lokal pada kamera / preview foto.
/// Selaras dengan threshold Quality Gate backend BYOU-AI (`src/preprocessing/config.py`).
enum LightingCondition {
  good,
  underexposed,
  overexposed,
  extremeShadow,
  unevenLighting,
  warmColorCast,
  coolColorCast,
  otherColorCast,
}

class LightingAssessment {
  final LightingCondition condition;
  final bool isAcceptable;
  final String statusLabel;
  final String instruction;
  final double meanLuma;
  final double darkClipRatio;
  final double brightClipRatio;
  final double leftRightLumaDiff;
  final double leftRightLumaRatio;
  final double darkerSideShadowRatio;
  final double labA;
  final double labB;

  const LightingAssessment({
    required this.condition,
    required this.isAcceptable,
    required this.statusLabel,
    required this.instruction,
    required this.meanLuma,
    required this.darkClipRatio,
    required this.brightClipRatio,
    required this.leftRightLumaDiff,
    required this.leftRightLumaRatio,
    required this.darkerSideShadowRatio,
    required this.labA,
    required this.labB,
  });

  static const LightingAssessment checking = LightingAssessment(
    condition: LightingCondition.good,
    isAcceptable: true,
    statusLabel: 'Memeriksa Cahaya...',
    instruction: 'Arahkan wajah ke dalam bingkai dengan pencahayaan merata.',
    meanLuma: 120,
    darkClipRatio: 0,
    brightClipRatio: 0,
    leftRightLumaDiff: 0,
    leftRightLumaRatio: 0,
    darkerSideShadowRatio: 0,
    labA: 12,
    labB: 12,
  );
}

/// Detector kualitas pencahayaan ringan untuk live camera stream dan preview gambar.
///
/// Threshold diselaraskan dengan `QualityGateConfig` backend (`src/preprocessing/config.py`):
/// - Underexposure: mean luma < 55 (dengan p95 < 110) / < 42, atau dark clip (< 28) >= 0.35
/// - Overexposure: mean luma > 205, atau bright clip (> 238) >= 0.18
/// - Extreme shadow: sisi lebih gelap punya >= 40% piksel < 35 dan selisih kiri-kanan >= 35
/// - Uneven lighting: selisih kiri-kanan >= 38 dan rasio >= 0.32
/// - Color cast (CIE-Lab area wajah):
///   - Warm / kuning-oranye: b* > 31.0
///   - Cool / biru: b* < -5.0
///   - Hijau / magenta ekstrem: a* < 0.0 atau a* > 27.0
///
/// Catatan: Tidak pernah menyimpulkan undertone kulit dari warna pencahayaan.
class LightingQualityHelper {
  static const double brightnessDarkFail = 42.0;
  static const double brightnessDarkReview = 55.0;
  static const double brightnessDarkReviewP95Max = 110.0;
  static const double brightnessBrightReview = 205.0;
  static const double brightnessBrightFail = 225.0;

  static const int darkClipPixelValue = 28;
  static const int brightClipPixelValue = 238;
  static const double darkClipReviewRatio = 0.35;
  static const double brightClipReviewRatio = 0.18;

  static const double unevenLightingDiff = 38.0;
  static const double unevenLightingRatio = 0.32;
  static const int shadowPixelValue = 35;
  static const double extremeShadowSideDarkRatio = 0.40;
  static const double extremeShadowMinLrDiff = 35.0;

  static const double colorCastBlueMaxB = -5.0;
  static const double colorCastYellowMinB = 31.0;
  static const double colorCastGreenMaxA = 0.0;
  static const double colorCastRedMinA = 27.0;

  /// Evaluasi pencahayaan dari bytes PNG/JPEG/WEBP (untuk foto kamera & hasil crop galeri).
  static Future<LightingAssessment> evaluateImageBytes(
    Uint8List imageBytes,
  ) async {
    if (imageBytes.isEmpty) {
      return const LightingAssessment(
        condition: LightingCondition.underexposed,
        isAcceptable: false,
        statusLabel: 'Foto Kosong',
        instruction: 'File foto tidak terbaca. Silakan ambil foto ulang.',
        meanLuma: 0,
        darkClipRatio: 1,
        brightClipRatio: 0,
        leftRightLumaDiff: 0,
        leftRightLumaRatio: 0,
        darkerSideShadowRatio: 1,
        labA: 0,
        labB: 0,
      );
    }

    try {
      final codec = await ui.instantiateImageCodec(
        imageBytes,
        targetWidth: 160,
      );
      final frame = await codec.getNextFrame();
      final img = frame.image;
      final byteData = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
      final w = img.width;
      final h = img.height;
      img.dispose();

      if (byteData == null || w <= 0 || h <= 0) {
        return LightingAssessment.checking;
      }
      return evaluateRgbaPixels(byteData.buffer.asUint8List(), w, h);
    } catch (_) {
      return LightingAssessment.checking;
    }
  }

  /// Evaluasi pencahayaan sangat cepat (< 2ms) dari `CameraImage` live stream
  /// dengan subsampling pada area wajah di tengah frame agar kamera tidak melambat.
  static LightingAssessment evaluateCameraImage(
    CameraImage image, {
    int sensorOrientation = 0,
  }) {
    final int w = image.width;
    final int h = image.height;
    if (w <= 0 || h <= 0 || image.planes.isEmpty) {
      return LightingAssessment.checking;
    }

    const int grid = 28;
    final rgba = Uint8List(grid * grid * 4);

    if (image.format.group == ImageFormatGroup.bgra8888) {
      final plane = image.planes[0];
      final bytes = plane.bytes;
      final rowStride = plane.bytesPerRow;

      for (int gy = 0; gy < grid; gy++) {
        final sy = ((gy + 0.5) * h / grid).floor().clamp(0, h - 1);
        for (int gx = 0; gx < grid; gx++) {
          final sx = ((gx + 0.5) * w / grid).floor().clamp(0, w - 1);
          final idx = sy * rowStride + sx * 4;
          if (idx + 3 >= bytes.length) continue;
          final outIdx = (gy * grid + gx) * 4;
          rgba[outIdx] = bytes[idx + 2]; // R
          rgba[outIdx + 1] = bytes[idx + 1]; // G
          rgba[outIdx + 2] = bytes[idx]; // B
          rgba[outIdx + 3] = 255;
        }
      }
      return evaluateRgbaPixels(rgba, grid, grid);
    }

    // Android YUV420 / NV21
    if (image.planes.length >= 3) {
      final yPlane = image.planes[0];
      final uPlane = image.planes[1];
      final vPlane = image.planes[2];
      final yBytes = yPlane.bytes;
      final uBytes = uPlane.bytes;
      final vBytes = vPlane.bytes;
      final yRowStride = yPlane.bytesPerRow;
      final uvRowStride = uPlane.bytesPerRow;
      final uvPixelStride = uPlane.bytesPerPixel ?? 1;

      final bool rotate90 = sensorOrientation == 90 || sensorOrientation == 270;

      for (int gy = 0; gy < grid; gy++) {
        for (int gx = 0; gx < grid; gx++) {
          final double nx = (gx + 0.5) / grid;
          final double ny = (gy + 0.5) / grid;
          final int sx = (rotate90 ? ny * w : nx * w).floor().clamp(0, w - 1);
          final int sy = (rotate90 ? (1.0 - nx) * h : ny * h).floor().clamp(0, h - 1);

          final yIdx = sy * yRowStride + sx;
          final uvIdx = (sy >> 1) * uvRowStride + (sx >> 1) * uvPixelStride;
          if (yIdx >= yBytes.length ||
              uvIdx >= uBytes.length ||
              uvIdx >= vBytes.length) {
            continue;
          }

          final yv = yBytes[yIdx].toDouble();
          final uv = uBytes[uvIdx].toDouble() - 128.0;
          final vv = vBytes[uvIdx].toDouble() - 128.0;

          final r = (yv + 1.402 * vv).round().clamp(0, 255);
          final g = (yv - 0.344136 * uv - 0.714136 * vv).round().clamp(0, 255);
          final b = (yv + 1.772 * uv).round().clamp(0, 255);

          final outIdx = (gy * grid + gx) * 4;
          rgba[outIdx] = r;
          rgba[outIdx + 1] = g;
          rgba[outIdx + 2] = b;
          rgba[outIdx + 3] = 255;
        }
      }
      return evaluateRgbaPixels(rgba, grid, grid);
    }

    return LightingAssessment.checking;
  }

  /// Inti evaluasi pencahayaan pada buffer piksel RGBA (area wajah tengah 55% x 60%).
  static LightingAssessment evaluateRgbaPixels(
    Uint8List rgba,
    int width,
    int height,
  ) {
    if (rgba.length < width * height * 4 || width < 4 || height < 4) {
      return LightingAssessment.checking;
    }

    // Fokus pada area tengah frame (area oval wajah)
    final int x1 = (width * 0.22).floor();
    final int x2 = math.max(x1 + 2, (width * 0.78).ceil());
    final int y1 = (height * 0.18).floor();
    final int y2 = math.max(y1 + 2, (height * 0.80).ceil());
    final int midX = (x1 + x2) ~/ 2;

    final int strideX = math.max(1, (x2 - x1) ~/ 36);
    final int strideY = math.max(1, (y2 - y1) ~/ 36);

    final List<double> lumas = <double>[];
    double sumLuma = 0;
    int darkClipCnt = 0;
    int brightClipCnt = 0;

    double leftSum = 0;
    int leftCnt = 0;
    int leftDarkCnt = 0;

    double rightSum = 0;
    int rightCnt = 0;
    int rightDarkCnt = 0;

    double sumLabA = 0;
    double sumLabB = 0;
    int labCnt = 0;

    final int innerX1 = x1 + ((x2 - x1) * 0.15).floor();
    final int innerX2 = x2 - ((x2 - x1) * 0.15).floor();
    final int innerY1 = y1 + ((y2 - y1) * 0.15).floor();
    final int innerY2 = y2 - ((y2 - y1) * 0.15).floor();

    for (int y = y1; y < y2; y += strideY) {
      for (int x = x1; x < x2; x += strideX) {
        final idx = (y * width + x) * 4;
        final double r = rgba[idx].toDouble();
        final double g = rgba[idx + 1].toDouble();
        final double b = rgba[idx + 2].toDouble();

        final double luma = 0.299 * r + 0.587 * g + 0.114 * b;
        lumas.add(luma);
        sumLuma += luma;

        if (luma < darkClipPixelValue) darkClipCnt++;
        if (luma > brightClipPixelValue) brightClipCnt++;

        if (x < midX) {
          leftSum += luma;
          leftCnt++;
          if (luma < shadowPixelValue) leftDarkCnt++;
        } else {
          rightSum += luma;
          rightCnt++;
          if (luma < shadowPixelValue) rightDarkCnt++;
        }

        if (x >= innerX1 && x < innerX2 && y >= innerY1 && y < innerY2) {
          final lab = _rgbToLabAB(r, g, b);
          sumLabA += lab.$1;
          sumLabB += lab.$2;
          labCnt++;
        }
      }
    }

    if (lumas.isEmpty) return LightingAssessment.checking;

    lumas.sort();
    final int n = lumas.length;
    final double meanLuma = sumLuma / n;
    final double p95Luma = lumas[((n - 1) * 0.95).round()];
    final double darkClip = darkClipCnt / n;
    final double brightClip = brightClipCnt / n;

    final double leftMean = leftCnt > 0 ? leftSum / leftCnt : meanLuma;
    final double rightMean = rightCnt > 0 ? rightSum / rightCnt : meanLuma;
    final double lrDiff = (leftMean - rightMean).abs();
    final double lrRatio = lrDiff / math.max(20.0, meanLuma);

    final double leftDarkRatio = leftCnt > 0 ? leftDarkCnt / leftCnt : 0.0;
    final double rightDarkRatio = rightCnt > 0 ? rightDarkCnt / rightCnt : 0.0;
    final double darkerSideRatio = math.max(leftDarkRatio, rightDarkRatio);

    final double meanA = labCnt > 0 ? sumLabA / labCnt : 0.0;
    final double meanB = labCnt > 0 ? sumLabB / labCnt : 0.0;

    // 1. Underexposure / Terlalu Gelap
    if (meanLuma < brightnessDarkFail ||
        darkClip >= darkClipReviewRatio ||
        (meanLuma < brightnessDarkReview && p95Luma < brightnessDarkReviewP95Max)) {
      return LightingAssessment(
        condition: LightingCondition.underexposed,
        isAcceptable: false,
        statusLabel: 'Terlalu Gelap',
        instruction:
            'Pencahayaan terlalu gelap. Pindah ke tempat yang lebih terang.',
        meanLuma: meanLuma,
        darkClipRatio: darkClip,
        brightClipRatio: brightClip,
        leftRightLumaDiff: lrDiff,
        leftRightLumaRatio: lrRatio,
        darkerSideShadowRatio: darkerSideRatio,
        labA: meanA,
        labB: meanB,
      );
    }

    // 2. Overexposure / Terlalu Terang
    if (meanLuma > brightnessBrightReview ||
        brightClip >= brightClipReviewRatio) {
      return LightingAssessment(
        condition: LightingCondition.overexposed,
        isAcceptable: false,
        statusLabel: 'Terlalu Terang',
        instruction:
            'Foto terlalu terang. Hindari cahaya yang langsung mengenai wajah.',
        meanLuma: meanLuma,
        darkClipRatio: darkClip,
        brightClipRatio: brightClip,
        leftRightLumaDiff: lrDiff,
        leftRightLumaRatio: lrRatio,
        darkerSideShadowRatio: darkerSideRatio,
        labA: meanA,
        labB: meanB,
      );
    }

    // 3. Extreme Shadow (bayangan kuat pada satu sisi wajah)
    if (darkerSideRatio >= extremeShadowSideDarkRatio &&
        lrDiff >= extremeShadowMinLrDiff) {
      return LightingAssessment(
        condition: LightingCondition.extremeShadow,
        isAcceptable: false,
        statusLabel: 'Terkena Bayangan',
        instruction:
            'Wajah terkena bayangan. Hadapkan wajah ke sumber cahaya.',
        meanLuma: meanLuma,
        darkClipRatio: darkClip,
        brightClipRatio: brightClip,
        leftRightLumaDiff: lrDiff,
        leftRightLumaRatio: lrRatio,
        darkerSideShadowRatio: darkerSideRatio,
        labA: meanA,
        labB: meanB,
      );
    }

    // 4. Uneven Lighting (pencahayaan kiri-kanan tidak merata)
    if (lrDiff >= unevenLightingDiff && lrRatio >= unevenLightingRatio) {
      return LightingAssessment(
        condition: LightingCondition.unevenLighting,
        isAcceptable: false,
        statusLabel: 'Cahaya Tidak Merata',
        instruction:
            'Pencahayaan wajah tidak merata. Hadapkan wajah langsung ke sumber cahaya.',
        meanLuma: meanLuma,
        darkClipRatio: darkClip,
        brightClipRatio: brightClip,
        leftRightLumaDiff: lrDiff,
        leftRightLumaRatio: lrRatio,
        darkerSideShadowRatio: darkerSideRatio,
        labA: meanA,
        labB: meanB,
      );
    }

    // 5. Color Cast (Warm/Yellow, Cool/Blue, atau dominasi warna ekstrem)
    if (meanB > colorCastYellowMinB) {
      return LightingAssessment(
        condition: LightingCondition.warmColorCast,
        isAcceptable: false,
        statusLabel: 'Cahaya Terlalu Kuning',
        instruction:
            'Pencahayaan ruangan terlalu kuning. Gunakan cahaya yang lebih netral.',
        meanLuma: meanLuma,
        darkClipRatio: darkClip,
        brightClipRatio: brightClip,
        leftRightLumaDiff: lrDiff,
        leftRightLumaRatio: lrRatio,
        darkerSideShadowRatio: darkerSideRatio,
        labA: meanA,
        labB: meanB,
      );
    }

    if (meanB < colorCastBlueMaxB) {
      return LightingAssessment(
        condition: LightingCondition.coolColorCast,
        isAcceptable: false,
        statusLabel: 'Cahaya Terlalu Biru',
        instruction:
            'Pencahayaan ruangan terlalu biru/dingin. Gunakan cahaya alami yang lebih netral.',
        meanLuma: meanLuma,
        darkClipRatio: darkClip,
        brightClipRatio: brightClip,
        leftRightLumaDiff: lrDiff,
        leftRightLumaRatio: lrRatio,
        darkerSideShadowRatio: darkerSideRatio,
        labA: meanA,
        labB: meanB,
      );
    }

    if (meanA < colorCastGreenMaxA || meanA > colorCastRedMinA) {
      return LightingAssessment(
        condition: LightingCondition.otherColorCast,
        isAcceptable: false,
        statusLabel: 'Warna Cahaya Tidak Netral',
        instruction:
            'Warna pencahayaan kurang netral sehingga dapat mengubah warna kulit. Gunakan cahaya alami.',
        meanLuma: meanLuma,
        darkClipRatio: darkClip,
        brightClipRatio: brightClip,
        leftRightLumaDiff: lrDiff,
        leftRightLumaRatio: lrRatio,
        darkerSideShadowRatio: darkerSideRatio,
        labA: meanA,
        labB: meanB,
      );
    }

    return LightingAssessment(
      condition: LightingCondition.good,
      isAcceptable: true,
      statusLabel: 'Cahaya Baik',
      instruction: 'Pencahayaan baik dan merata. Siap untuk mengambil foto.',
      meanLuma: meanLuma,
      darkClipRatio: darkClip,
      brightClipRatio: brightClip,
      leftRightLumaDiff: lrDiff,
      leftRightLumaRatio: lrRatio,
      darkerSideShadowRatio: darkerSideRatio,
      labA: meanA,
      labB: meanB,
    );
  }

  /// Konversi sRGB (0..255) ke CIE-Lab (a*, b*) D65 agar konsisten dengan OpenCV backend.
  static (double, double) _rgbToLabAB(double r255, double g255, double b255) {
    double lin(double c) {
      final v = c / 255.0;
      return v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    }

    final r = lin(r255);
    final g = lin(g255);
    final b = lin(b255);

    final x = (0.4124564 * r + 0.3575761 * g + 0.1804375 * b) / 0.95047;
    final y = (0.2126729 * r + 0.7151522 * g + 0.0721750 * b) / 1.00000;
    final z = (0.0193339 * r + 0.1191920 * g + 0.9503041 * b) / 1.08883;

    double f(double t) {
      return t > 0.008856
          ? math.pow(t, 1.0 / 3.0).toDouble()
          : (7.787 * t) + (16.0 / 116.0);
    }

    final fx = f(x);
    final fy = f(y);
    final fz = f(z);

    final a = 500.0 * (fx - fy);
    final bLab = 200.0 * (fy - fz);
    return (a, bLab);
  }
}
