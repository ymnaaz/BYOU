class ProductModel {
  final String id;
  final String name;
  final String brand;
  final String shade;
  final int shadeHex;
  final int price;
  final String priceLabel;
  final String category;
  final String type;
  final String description;
  final String whyMatch;
  final String imageName;
  final String? shadeImageUrl;
  final List<Map<String, dynamic>> allShades;
  final String shopeeUrl;
  final String tokopediaUrl;

  const ProductModel({
    required this.id,
    required this.name,
    required this.brand,
    required this.shade,
    required this.shadeHex,
    required this.price,
    required this.priceLabel,
    required this.category,
    required this.type,
    required this.description,
    required this.whyMatch,
    this.imageName = '',
    this.shadeImageUrl,
    required this.allShades,
    required this.shopeeUrl,
    required this.tokopediaUrl,
  });

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    final rawShadeImg =
        (json['shadeImageUrl'] ?? json['shade_image_url'] ?? '')
            .toString()
            .trim();
    return ProductModel(
      id: json['id'] as String,
      name: json['name'] as String,
      brand: json['brand'] as String,
      shade: json['shade'] as String,
      shadeHex: json['shadeHex'] as int,
      price: json['price'] as int,
      priceLabel: json['priceLabel'] as String,
      category: json['category'] as String,
      type: json['type'] as String,
      description: json['description'] as String,
      whyMatch: json['whyMatch'] as String,
      imageName: (json['imageName'] ?? json['image_url'] ?? '')
          .toString()
          .trim(),
      shadeImageUrl: rawShadeImg.isNotEmpty ? rawShadeImg : null,
      allShades: (json['allShades'] as List).cast<Map<String, dynamic>>(),
      shopeeUrl: json['shopeeUrl'] as String,
      tokopediaUrl: json['tokopediaUrl'] as String,
    );
  }
}

class AnalysisResultModel {
  /// Menormalkan nilai warna integer (baik RGB 24-bit dari PostgreSQL `int4`
  /// maupun ARGB 32-bit dari Dart) menjadi ARGB 32-bit opaque (`0xFFRRGGBB`).
  static int normalizeOpaqueColorHex(int rawHex) {
    if ((rawHex & 0xFF000000) == 0) {
      return 0xFF000000 | (rawHex & 0xFFFFFF);
    }
    return rawHex & 0xFFFFFFFF;
  }

  /// Mengonversi warna ARGB 32-bit Dart (`0xFFRRGGBB`) menjadi RGB 24-bit positif (`0..16777215`)
  /// agar aman disimpan pada kolom PostgreSQL `INTEGER` (`int4`) tanpa overflow `22003`.
  static int toDbRgbInt(int hex) => hex & 0xFFFFFF;

  final String? analysisId;
  final String? photoUrl;
  final String? photoPath;
  final String? localPhotoPath;
  final String? createdAt;
  final String skinTone;
  final int skinToneHex;
  final String undertone;
  final int undertoneHex;
  final String personalColor;
  final String summary;
  final String confidence;
  final List<Map<String, dynamic>> palette;
  final Map<String, dynamic>? metrics;
  final bool isPremiumLocked;
  final bool isSavedToHistory;
  final String? historySaveError;
  final List<AnalysisRecommendationRef> recommendations;

  const AnalysisResultModel({
    this.analysisId,
    this.photoUrl,
    this.photoPath,
    this.localPhotoPath,
    this.createdAt,
    required this.skinTone,
    required this.skinToneHex,
    required this.undertone,
    required this.undertoneHex,
    required this.personalColor,
    this.summary =
        'Palet warna hangat dengan nuansa earthy yang bisa kamu jadikan referensi.',
    this.confidence = '85.0%',
    this.palette = const [
      {'name': 'Deep Espresso', 'hex': 0xFF6B381B},
      {'name': 'Warm Caramel', 'hex': 0xFFC6946E},
      {'name': 'Soft Sand Peach', 'hex': 0xFFE1BBA0},
      {'name': 'Muted Sage Olive', 'hex': 0xFF8EAE86},
    ],
    this.metrics,
    this.isPremiumLocked = true,
    this.isSavedToHistory = false,
    this.historySaveError,
    this.recommendations = const [],
  });

  AnalysisResultModel copyWith({
    String? analysisId,
    String? photoUrl,
    String? photoPath,
    String? localPhotoPath,
    String? createdAt,
    String? skinTone,
    int? skinToneHex,
    String? undertone,
    int? undertoneHex,
    String? personalColor,
    String? summary,
    String? confidence,
    List<Map<String, dynamic>>? palette,
    Map<String, dynamic>? metrics,
    bool? isPremiumLocked,
    bool? isSavedToHistory,
    String? historySaveError,
    bool clearHistorySaveError = false,
    List<AnalysisRecommendationRef>? recommendations,
  }) {
    return AnalysisResultModel(
      analysisId: analysisId ?? this.analysisId,
      photoUrl: photoUrl ?? this.photoUrl,
      photoPath: photoPath ?? this.photoPath,
      localPhotoPath: localPhotoPath ?? this.localPhotoPath,
      createdAt: createdAt ?? this.createdAt,
      skinTone: skinTone ?? this.skinTone,
      skinToneHex: skinToneHex ?? this.skinToneHex,
      undertone: undertone ?? this.undertone,
      undertoneHex: undertoneHex ?? this.undertoneHex,
      personalColor: personalColor ?? this.personalColor,
      summary: summary ?? this.summary,
      confidence: confidence ?? this.confidence,
      palette: palette ?? this.palette,
      metrics: metrics ?? this.metrics,
      isPremiumLocked: isPremiumLocked ?? this.isPremiumLocked,
      isSavedToHistory: isSavedToHistory ?? this.isSavedToHistory,
      historySaveError: clearHistorySaveError
          ? null
          : (historySaveError ?? this.historySaveError),
      recommendations: recommendations ?? this.recommendations,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (analysisId != null) 'analysisId': analysisId,
      if (photoUrl != null) 'photoUrl': photoUrl,
      if (photoPath != null) 'photoPath': photoPath,
      if (localPhotoPath != null) 'localPhotoPath': localPhotoPath,
      if (createdAt != null) 'createdAt': createdAt,
      'skinTone': skinTone,
      'skinToneHex': skinToneHex,
      'undertone': undertone,
      'undertoneHex': undertoneHex,
      'personalColor': personalColor,
      'summary': summary,
      'confidence': confidence,
      'palette': palette,
      if (metrics != null) 'metrics': metrics,
      'isPremiumLocked': isPremiumLocked,
      'isSavedToHistory': isSavedToHistory,
      if (recommendations.isNotEmpty)
        'recommendations': recommendations.map((r) => r.toJson()).toList(),
    };
  }

  factory AnalysisResultModel.fromJson(Map<String, dynamic> json) {
    final rawPalette = json['palette'] as List?;
    final parsedPalette = rawPalette != null
        ? rawPalette
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList()
        : const [
            {'name': 'Deep Espresso', 'hex': 0xFF6B381B},
            {'name': 'Warm Caramel', 'hex': 0xFFC6946E},
            {'name': 'Soft Sand Peach', 'hex': 0xFFE1BBA0},
            {'name': 'Muted Sage Olive', 'hex': 0xFF8EAE86},
          ];

    final rawSkinHex = (json['skinToneHex'] ?? json['skin_tone_hex']) as num?;
    final rawUtHex = (json['undertoneHex'] ?? json['undertone_hex']) as num?;
    final rawRecs = json['recommendations'] as List?;
    final parsedRecs = rawRecs != null
        ? rawRecs
            .whereType<Map>()
            .map(
              (e) => AnalysisRecommendationRef.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList()
        : const <AnalysisRecommendationRef>[];

    return AnalysisResultModel(
      analysisId: (json['analysisId'] ?? json['analysis_id'] ?? json['id'])
          ?.toString(),
      photoUrl: (json['photoUrl'] ?? json['photo_url'] ?? json['foto_wajah'])
          ?.toString(),
      photoPath: (json['photoPath'] ?? json['photo_path'])?.toString(),
      localPhotoPath: json['localPhotoPath']?.toString(),
      createdAt: (json['createdAt'] ??
              json['created_at'] ??
              json['date'] ??
              json['tanggal_analisis'])
          ?.toString(),
      skinTone: (json['skinTone'] ?? json['skin_tone']) as String? ?? 'Medium',
      skinToneHex: rawSkinHex != null
          ? normalizeOpaqueColorHex(rawSkinHex.toInt())
          : 0xFF8C6258,
      undertone: json['undertone'] as String? ?? 'Warm',
      undertoneHex: rawUtHex != null
          ? normalizeOpaqueColorHex(rawUtHex.toInt())
          : 0xFFDEC4A1,
      personalColor:
          (json['personalColor'] ?? json['personal_color']) as String? ??
              'Warm Autumn',
      summary: (json['summary'] ?? json['karakteristik']) as String? ??
          'Palet warna referensi yang selaras dengan karakteristik rona kulitmu.',
      confidence: json['confidence'] as String? ?? '85.0%',
      palette: parsedPalette,
      metrics: json['metrics'] != null
          ? Map<String, dynamic>.from(json['metrics'] as Map)
          : null,
      isPremiumLocked: json['isPremiumLocked'] as bool? ?? true,
      isSavedToHistory: json['isSavedToHistory'] as bool? ?? false,
      recommendations: parsedRecs,
    );
  }
}

/// Referensi ringkas produk & shade yang direkomendasikan pada satu sesi analisis.
/// Menyimpan referensi ID produk & shade (tidak menduplikasi seluruh isi katalog).
class AnalysisRecommendationRef {
  final String productId;
  final String? shadeId;
  final String shadeName;
  final int shadeHex;
  final int ranking;
  final int score;

  const AnalysisRecommendationRef({
    required this.productId,
    this.shadeId,
    required this.shadeName,
    required this.shadeHex,
    required this.ranking,
    required this.score,
  });

  Map<String, dynamic> toJson() {
    return {
      'productId': productId,
      if (shadeId != null && shadeId!.isNotEmpty) 'shadeId': shadeId,
      'shadeName': shadeName,
      'shadeHex': shadeHex,
      'ranking': ranking,
      'score': score,
    };
  }

  factory AnalysisRecommendationRef.fromJson(Map<String, dynamic> json) {
    final rawShadeId = (json['shadeId'] ?? json['shade_id'])?.toString().trim();
    final rawShadeHex = (json['shadeHex'] ?? json['shade_hex']) as num?;
    return AnalysisRecommendationRef(
      productId: (json['productId'] ?? json['product_id'] ?? '').toString(),
      shadeId: (rawShadeId != null && rawShadeId.isNotEmpty) ? rawShadeId : null,
      shadeName: (json['shadeName'] ?? json['shade_name'] ?? '').toString(),
      shadeHex: rawShadeHex != null
          ? AnalysisResultModel.normalizeOpaqueColorHex(rawShadeHex.toInt())
          : 0xFFB6634B,
      ranking: (json['ranking'] as num?)?.toInt() ?? 1,
      score: (json['score'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Model satu sesi Riwayat Analisis persisten (`1 analysisId = 1 history session`).
class AnalysisHistorySession {
  final String analysisId;
  final String userEmail;
  final String? userId;
  final String? photoUrl;
  final String? photoPath;
  final String? localPhotoPath;
  final String skinTone;
  final int skinToneHex;
  final String undertone;
  final int undertoneHex;
  final String personalColor;
  final String summary;
  final List<Map<String, dynamic>> palette;
  final String createdAt;
  final List<AnalysisRecommendationRef> recommendations;

  const AnalysisHistorySession({
    required this.analysisId,
    required this.userEmail,
    this.userId,
    this.photoUrl,
    this.photoPath,
    this.localPhotoPath,
    required this.skinTone,
    required this.skinToneHex,
    required this.undertone,
    required this.undertoneHex,
    required this.personalColor,
    required this.summary,
    required this.palette,
    required this.createdAt,
    this.recommendations = const [],
  });

  AnalysisResultModel toAnalysisResult() {
    return AnalysisResultModel(
      analysisId: analysisId,
      photoUrl: photoUrl,
      photoPath: photoPath,
      localPhotoPath: localPhotoPath,
      createdAt: createdAt,
      skinTone: skinTone,
      skinToneHex: skinToneHex,
      undertone: undertone,
      undertoneHex: undertoneHex,
      personalColor: personalColor,
      summary: summary,
      palette: palette,
      isSavedToHistory: true,
      recommendations: recommendations,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': analysisId,
      'analysisId': analysisId,
      'userEmail': userEmail,
      if (userId != null) 'userId': userId,
      if (photoUrl != null) 'photoUrl': photoUrl,
      if (photoPath != null) 'photoPath': photoPath,
      if (localPhotoPath != null) 'localPhotoPath': localPhotoPath,
      'skinTone': skinTone,
      'skinToneHex': skinToneHex,
      'undertone': undertone,
      'undertoneHex': undertoneHex,
      'personalColor': personalColor,
      'summary': summary,
      'palette': palette,
      'date': createdAt,
      'createdAt': createdAt,
      'recommendations': recommendations.map((r) => r.toJson()).toList(),
    };
  }

  factory AnalysisHistorySession.fromJson(Map<String, dynamic> json) {
    final rawPalette = json['palette'] as List?;
    final parsedPalette = rawPalette != null && rawPalette.isNotEmpty
        ? rawPalette
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList()
        : const [
            {'name': 'Deep Espresso', 'hex': 0xFF6B381B},
            {'name': 'Warm Caramel', 'hex': 0xFFC6946E},
            {'name': 'Soft Sand Peach', 'hex': 0xFFE1BBA0},
            {'name': 'Muted Sage Olive', 'hex': 0xFF8EAE86},
          ];

    final rawRecs =
        (json['recommendations'] ?? json['analysis_recommendations']) as List?;
    final parsedRecs = rawRecs != null
        ? rawRecs
            .whereType<Map>()
            .map(
              (e) => AnalysisRecommendationRef.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList()
        : const <AnalysisRecommendationRef>[];
    if (parsedRecs.length > 1) {
      parsedRecs.sort((a, b) => a.ranking.compareTo(b.ranking));
    }

    final skinTone =
        (json['skinTone'] ?? json['skin_tone'])?.toString().trim() ?? 'Medium';
    final undertone =
        (json['undertone'])?.toString().trim() ?? 'Warm';
    final personalColor =
        (json['personalColor'] ?? json['personal_color'])?.toString().trim() ??
            'Warm Autumn';

    final rawId = (json['analysisId'] ??
            json['analysis_id'] ??
            json['id'] ??
            json['id_analisis'])
        ?.toString()
        .trim();

    final rawDate = (json['createdAt'] ??
            json['created_at'] ??
            json['date'] ??
            json['tanggal_analisis'])
        ?.toString()
        .trim();

    final rawPhoto =
        (json['photoUrl'] ?? json['photo_url'] ?? json['foto_wajah'])
            ?.toString()
            .trim();
    final rawPhotoPath =
        (json['photoPath'] ?? json['photo_path'])?.toString().trim();

    final rawSkinHex = (json['skinToneHex'] ?? json['skin_tone_hex']) as num?;
    final rawUtHex = (json['undertoneHex'] ?? json['undertone_hex']) as num?;

    return AnalysisHistorySession(
      analysisId: (rawId != null && rawId.isNotEmpty)
          ? rawId
          : 'hist-${skinTone.toLowerCase()}-${rawDate ?? 'unknown'}',
      userEmail:
          (json['userEmail'] ?? json['email'] ?? '').toString().trim().toLowerCase(),
      userId: (json['userId'] ?? json['user_id'] ?? json['id_pengguna'])
          ?.toString(),
      photoUrl: (rawPhoto != null && rawPhoto.isNotEmpty) ? rawPhoto : null,
      photoPath:
          (rawPhotoPath != null && rawPhotoPath.isNotEmpty) ? rawPhotoPath : null,
      localPhotoPath: json['localPhotoPath']?.toString(),
      skinTone: skinTone.isEmpty ? 'Medium' : skinTone,
      skinToneHex: rawSkinHex != null
          ? AnalysisResultModel.normalizeOpaqueColorHex(rawSkinHex.toInt())
          : _defaultSkinToneHex(skinTone),
      undertone: undertone.isEmpty ? 'Warm' : undertone,
      undertoneHex: rawUtHex != null
          ? AnalysisResultModel.normalizeOpaqueColorHex(rawUtHex.toInt())
          : _defaultUndertoneHex(undertone),
      personalColor: personalColor.isEmpty ? 'Warm Autumn' : personalColor,
      summary: (json['summary'] ?? json['karakteristik'])?.toString() ??
          'Palet warna referensi yang selaras dengan karakteristik rona kulitmu.',
      palette: parsedPalette,
      createdAt: _formatDisplayDate(rawDate),
      recommendations: parsedRecs,
    );
  }

  static int _defaultSkinToneHex(String skinTone) {
    switch (skinTone.toLowerCase()) {
      case 'light':
      case 'fair':
        return 0xFFD9AE94;
      case 'deep':
      case 'dark':
        return 0xFF5E3F38;
      default:
        return 0xFF8C6258;
    }
  }

  static int _defaultUndertoneHex(String undertone) {
    switch (undertone.toLowerCase()) {
      case 'cool':
        return 0xFFE8C7C8;
      case 'neutral':
        return 0xFFE2CFC2;
      default:
        return 0xFFDEC4A1;
    }
  }

  static String _formatDisplayDate(String? raw) {
    if (raw == null || raw.isEmpty) return 'Baru saja';
    final parsed = DateTime.tryParse(raw);
    if (parsed != null) {
      final local = parsed.toLocal();
      return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} '
          '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    }
    return raw;
  }
}
