import '../models/product_model.dart';

/// Helper deterministik untuk pemisahan State A (tanpa analisis) vs State B (sudah analisis),
/// serta perhitungan skor kecocokan produk & shade:
/// - Personal Color = +3
/// - Undertone      = +2
/// - Skin Tone      = +2
class ProductMatchingHelper {
  /// Menghitung skor kecocokan satu shade terhadap [analysis].
  static int scoreShadeForAnalysis(
    Map<String, dynamic> shade,
    AnalysisResultModel analysis,
  ) {
    final targetPc = analysis.personalColor.trim().toLowerCase();
    final targetUt = analysis.undertone.trim().toLowerCase();
    final targetSt = analysis.skinTone.trim().toLowerCase();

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
      return uniqueProducts.map((prod) {
        prod['isPersonalized'] = false;
        prod['matchScore'] = null;
        prod['whyMatch'] = '';
        return prod;
      }).toList();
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
          if (score > bestScore) {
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
      prod['shadeHex'] = bestShadeHex;
      if (bestShadeObj?['id'] != null) {
        prod['shadeId'] = bestShadeObj!['id'].toString();
      }
      prod['matchScore'] = effectiveScore;
      prod['isPersonalized'] = true;
      prod['whyMatch'] = _buildWhyMatchText(
        shadeName: bestShadeName,
        shade: bestShadeObj,
        analysis: analysis,
        score: effectiveScore,
      );

      indexedScored.add({
        'originalIndex': idx,
        'score': effectiveScore,
        'product': prod,
      });
    }

    indexedScored.sort((a, b) {
      final scoreCmp = (b['score'] as int).compareTo(a['score'] as int);
      if (scoreCmp != 0) return scoreCmp;
      return (a['originalIndex'] as int).compareTo(b['originalIndex'] as int);
    });

    return indexedScored
        .map((e) => e['product'] as Map<String, dynamic>)
        .toList();
  }

  static String _buildWhyMatchText({
    required String shadeName,
    required Map<String, dynamic>? shade,
    required AnalysisResultModel analysis,
    required int score,
  }) {
    if (score <= 0) {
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
      if (_matchesTokenOrSubstring(sUt, analysis.undertone.toLowerCase())) {
        reasons.add('undertone ${analysis.undertone}');
      }
      if (_matchesTokenOrSubstring(sSt, analysis.skinTone.toLowerCase())) {
        reasons.add('skin tone ${analysis.skinTone}');
      }
    }

    if (reasons.isEmpty) {
      return 'Shade $shadeName dipilih sebagai kecocokan terbaik untuk karakter kulit ${analysis.skinTone} dengan undertone ${analysis.undertone}.';
    }

    return 'Shade $shadeName paling selaras dengan ${reasons.join(', ')} (Skor kecocokan: $score/7).';
  }
}
