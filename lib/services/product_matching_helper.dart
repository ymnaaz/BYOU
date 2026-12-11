import '../models/product_model.dart';

/// Helper deterministik untuk pemisahan State A (tanpa analisis) vs State B (sudah analisis),
/// serta perhitungan skor kecocokan produk & shade:
/// - Personal Color = +3
/// - Undertone      = +2
/// - Skin Tone      = +2
class ProductMatchingHelper {
  /// Memeriksa apakah nilai URL merupakan URL HTTP/HTTPS yang valid (bukan nama file dummy seperti 'blush.png').
  static bool isValidHttpImageUrl(dynamic raw) {
    final url = (raw ?? '').toString().trim();
    return url.startsWith('https://') || url.startsWith('http://');
  }

  /// Memeriksa apakah URL katalog produksi menggunakan HTTPS resmi dan bukan placeholder.
  static bool isVerifiedHttpsCatalogUrl(dynamic raw) {
    final url = (raw ?? '').toString().trim();
    if (!url.startsWith('https://')) return false;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty || !uri.host.contains('.')) {
      return false;
    }
    final host = uri.host.toLowerCase();
    if (host == 'example.com' ||
        host.endsWith('.example.com') ||
        host == 'localhost' ||
        host == '127.0.0.1') {
      return false;
    }
    return uri.path.isNotEmpty && uri.path != '/';
  }

  /// Menghitung jumlah shade dalam suatu produk yang memiliki `shade_image_url` HTTP/HTTPS valid.
  static int countVerifiedShadeImages(Map<String, dynamic> prod) {
    final shades = prod['allShades'];
    if (shades is! List) return 0;
    int count = 0;
    for (final s in shades) {
      if (s is Map &&
          isValidHttpImageUrl(s['imageUrl'] ?? s['shade_image_url'])) {
        count++;
      }
    }
    return count;
  }

  /// Menghitung skor kecocokan satu shade terhadap [analysis].
  static int scoreShadeForAnalysis(
    Map<String, dynamic> shade,
    AnalysisResultModel analysis,
  ) {
    final targetPc = analysis.hasValidPersonalColor
        ? analysis.personalColor.trim().toLowerCase()
        : '';
    final targetUt = analysis.hasValidUndertone
        ? analysis.undertone.trim().toLowerCase()
        : '';
    final targetSt = analysis.hasValidSkinTone
        ? analysis.skinTone.trim().toLowerCase()
        : '';

    final shadePc =
        (shade['personalColor'] ?? shade['personal_color'] ?? '')
            .toString()
            .toLowerCase();
    final shadeUt = (shade['undertone'] ?? '').toString().toLowerCase();
    final shadeSt =
        (shade['skinTone'] ?? shade['skin_tone'] ?? '')
            .toString()
            .toLowerCase();
    final shadeName = (shade['name'] ?? shade['nama_shade'] ?? '')
        .toString()
        .toLowerCase();

    int score = 0;

    if (targetPc.isNotEmpty && _matchesTokenOrSubstring(shadePc, targetPc)) {
      score += 3;
    }
    if (targetUt.isNotEmpty &&
        (_matchesTokenOrSubstring(shadeUt, targetUt) ||
            (shadeUt.isEmpty && shadeName.contains(targetUt)))) {
      score += 2;
    }
    if (targetSt.isNotEmpty && _matchesTokenOrSubstring(shadeSt, targetSt)) {
      score += 2;
    }

    return score;
  }

  static bool _matchesTokenOrSubstring(String fieldValue, String target) {
    if (fieldValue.isEmpty || target.isEmpty) return false;
    final tokens = fieldValue
        .split(',')
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList();
    if (tokens.isEmpty) return fieldValue.contains(target);
    return tokens.any((t) => t == target || t.contains(target));
  }

  /// Mengevaluasi daftar produk katalog sesuai state analisis:
  /// - **State A** (`analysis == null`): mengembalikan katalog umum yang
  ///   terdeduplikasi (1 kartu per produk induk) tanpa klaim personal.
  /// - **State B** (`analysis != null`): menghitung skor +3/+2/+2 untuk setiap
  ///   shade, memilih shade dengan skor tertinggi sebagai shade utama kartu,
  ///   menghasilkan satu kartu per produk induk, dan mengurutkan berdasarkan skor.
  static List<Map<String, dynamic>> evaluateCatalogProducts(
    List<Map<String, dynamic>> catalog, {
    AnalysisResultModel? analysis,
  }) {
    // Deduplikasi berdasarkan ID produk induk (fallback nama+brand)
    final seenKeys = <String>{};
    final uniqueProducts = <Map<String, dynamic>>[];

    for (final raw in catalog) {
      final copy = Map<String, dynamic>.from(raw);
      if (copy['allShades'] is List) {
        copy['allShades'] = (copy['allShades'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
      final key = (copy['id']?.toString().trim().isNotEmpty == true)
          ? copy['id'].toString().trim()
          : '${copy['brand']}_${copy['name']}'.toLowerCase();
      if (seenKeys.add(key)) {
        uniqueProducts.add(copy);
      }
    }

    // State A: Belum ada analisis -> katalog umum netral tanpa klaim personal
    if (analysis == null) {
      final indexedNeutral = <Map<String, dynamic>>[];
      for (int idx = 0; idx < uniqueProducts.length; idx++) {
        final prod = uniqueProducts[idx];
        final shades = (prod['allShades'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        final defaultShadeName = (prod['shade'] ?? '').toString();
        Map<String, dynamic>? activeShade;
        if (shades.isNotEmpty) {
          activeShade = shades.firstWhere(
            (s) => (s['name'] ?? '').toString() == defaultShadeName,
            orElse: () => shades.first,
          );
        }
        final activeShadeImg =
            (activeShade?['imageUrl'] ?? activeShade?['shade_image_url'] ?? '')
                .toString()
                .trim();

        prod['isPersonalized'] = false;
        prod['matchScore'] = null;
        prod['whyMatch'] = '';
        if (isValidHttpImageUrl(activeShadeImg)) {
          prod['shadeImageUrl'] = activeShadeImg;
        } else {
          prod.remove('shadeImageUrl');
        }

        indexedNeutral.add({
          'originalIndex': idx,
          'shadeImgCount': countVerifiedShadeImages(prod),
          'hasParentImg': isValidHttpImageUrl(prod['imageName']),
          'product': prod,
        });
      }

      indexedNeutral.sort((a, b) {
        final aCount = a['shadeImgCount'] as int;
        final bCount = b['shadeImgCount'] as int;
        final hasShadeCmp = (bCount > 0 ? 1 : 0).compareTo(aCount > 0 ? 1 : 0);
        if (hasShadeCmp != 0) return hasShadeCmp;
        final countCmp = bCount.compareTo(aCount);
        if (countCmp != 0) return countCmp;
        final parentCmp = ((b['hasParentImg'] as bool) ? 1 : 0)
            .compareTo((a['hasParentImg'] as bool) ? 1 : 0);
        if (parentCmp != 0) return parentCmp;
        return (a['originalIndex'] as int).compareTo(b['originalIndex'] as int);
      });

      return indexedNeutral
          .map((e) => e['product'] as Map<String, dynamic>)
          .toList();
    }

    // State B: Sudah ada analisis -> scoring deterministik +3/+2/+2 & pilih shade terbaik
    final indexedScored = <Map<String, dynamic>>[];
    for (int idx = 0; idx < uniqueProducts.length; idx++) {
      final prod = uniqueProducts[idx];
      final shades = (prod['allShades'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      String bestShadeName = (prod['shade'] ?? 'Universal').toString();
      int bestShadeHex = (prod['shadeHex'] as num?)?.toInt() ?? 0xFFB6634B;
      int bestScore = -1;
      Map<String, dynamic>? bestShadeObj;

      if (shades.isNotEmpty) {
        for (final shade in shades) {
          final score = scoreShadeForAnalysis(shade, analysis);
          final shadeHasImg =
              isValidHttpImageUrl(shade['imageUrl'] ?? shade['shade_image_url']);
          final bestHasImg = bestShadeObj != null &&
              isValidHttpImageUrl(
                bestShadeObj['imageUrl'] ?? bestShadeObj['shade_image_url'],
              );
          if (score > bestScore ||
              (score == bestScore && shadeHasImg && !bestHasImg)) {
            bestScore = score;
            bestShadeObj = shade;
            final sName = (shade['name'] ?? '').toString();
            if (sName.isNotEmpty) bestShadeName = sName;
            bestShadeHex = (shade['hex'] as num?)?.toInt() ?? bestShadeHex;
          }
        }
      } else {
        bestScore = 0;
      }

      final effectiveScore = bestScore < 0 ? 0 : bestScore;
      prod['shade'] = bestShadeName;
      prod['recommendedShade'] = bestShadeName;
      prod['shadeHex'] = bestShadeHex;
      if (bestShadeObj?['id'] != null) {
        prod['shadeId'] = bestShadeObj!['id'].toString();
      }
      final bestShadeImg =
          (bestShadeObj?['imageUrl'] ?? bestShadeObj?['shade_image_url'] ?? '')
              .toString()
              .trim();
      if (isValidHttpImageUrl(bestShadeImg)) {
        prod['shadeImageUrl'] = bestShadeImg;
      } else {
        prod.remove('shadeImageUrl');
      }
      prod['matchScore'] = effectiveScore;
      prod['isPersonalized'] = true;
      prod['whyMatch'] = buildWhyMatchForShade(
        shadeName: bestShadeName,
        shade: bestShadeObj,
        analysis: analysis,
        score: effectiveScore,
      );

      indexedScored.add({
        'originalIndex': idx,
        'score': effectiveScore,
        'shadeImgCount': countVerifiedShadeImages(prod),
        'hasParentImg': isValidHttpImageUrl(prod['imageName']),
        'product': prod,
      });
    }

    indexedScored.sort((a, b) {
      final scoreCmp = (b['score'] as int).compareTo(a['score'] as int);
      if (scoreCmp != 0) return scoreCmp;
      final aCount = a['shadeImgCount'] as int;
      final bCount = b['shadeImgCount'] as int;
      final hasShadeCmp = (bCount > 0 ? 1 : 0).compareTo(aCount > 0 ? 1 : 0);
      if (hasShadeCmp != 0) return hasShadeCmp;
      final countCmp = bCount.compareTo(aCount);
      if (countCmp != 0) return countCmp;
      final parentCmp = ((b['hasParentImg'] as bool) ? 1 : 0)
          .compareTo((a['hasParentImg'] as bool) ? 1 : 0);
      if (parentCmp != 0) return parentCmp;
      return (a['originalIndex'] as int).compareTo(b['originalIndex'] as int);
    });

    return indexedScored
        .map((e) => e['product'] as Map<String, dynamic>)
        .toList();
  }

  /// Membangun penjelasan kecocokan dinamis untuk satu shade terhadap [analysis].
  static String buildWhyMatchForShade({
    required String shadeName,
    required Map<String, dynamic>? shade,
    required AnalysisResultModel analysis,
    int? score,
  }) {
    final resolvedScore =
        score ?? (shade != null ? scoreShadeForAnalysis(shade, analysis) : 0);
    if (resolvedScore <= 0) {
      return 'Shade $shadeName merupakan pilihan varian dari produk ini. Cek variasi shade lain yang tersedia jika ingin menyesuaikan lebih lanjut.';
    }

    final reasons = <String>[];
    if (shade != null) {
      final sPc = (shade['personalColor'] ?? shade['personal_color'] ?? '')
          .toString()
          .toLowerCase();
      final sUt = (shade['undertone'] ?? '').toString().toLowerCase();
      final sSt = (shade['skinTone'] ?? shade['skin_tone'] ?? '')
          .toString()
          .toLowerCase();

      if (_matchesTokenOrSubstring(sPc, analysis.personalColor.toLowerCase())) {
        reasons.add('palet warna personalmu');
      }
      if (!analysis.isUndertoneDeferred &&
          _matchesTokenOrSubstring(sUt, analysis.undertone.toLowerCase())) {
        reasons.add('undertone ${analysis.undertone}');
      }
      if (_matchesTokenOrSubstring(sSt, analysis.skinTone.toLowerCase())) {
        reasons.add('skin tone ${analysis.skinTone}');
      }
    }

    final int maxScore = analysis.isUndertoneDeferred ? 5 : 7;

    if (reasons.isEmpty) {
      if (analysis.isUndertoneDeferred) {
        return 'Shade $shadeName dipilih sebagai kecocokan terbaik untuk karakter kulit ${analysis.skinTone} dan palet ${analysis.personalColor}.';
      }
      return 'Shade $shadeName dipilih sebagai kecocokan terbaik untuk karakter kulit ${analysis.skinTone} dengan undertone ${analysis.undertone}.';
    }

    return 'Shade $shadeName paling selaras dengan ${reasons.join(', ')} (Skor kecocokan: $resolvedScore/$maxScore).';
  }
}
