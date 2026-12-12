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

  static const String deferredUndertoneLabel = 'Belum Tersedia';
  static const String uncertainUndertoneLabel = 'Belum Pasti';
  static const String unavailableUndertoneLabel = 'Tidak Tersedia';
  static const int deferredUndertoneHex = 0xFFD9D3CE;

  static bool isDeferredUndertoneValue(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    return normalized.isEmpty ||
        normalized == 'deferred' ||
        normalized == 'belum tersedia' ||
        normalized == 'segera hadir' ||
        normalized == 'uncertain' ||
        normalized == 'belum pasti' ||
        normalized == 'unavailable' ||
        normalized == 'tidak tersedia' ||
        normalized == 'failed' ||
        normalized == 'pending' ||
        normalized == 'null' ||
        normalized == 'n/a';
  }

  static int swatchHexForUndertone(String label) {
    final lower = label.trim().toLowerCase();
    if (lower == 'warm') return 0xFFDEC4A1;
    if (lower == 'cool') return 0xFFE8C7C8;
    if (lower == 'neutral') return 0xFFE2D4C5;
    return deferredUndertoneHex;
  }

  static String formatUndertoneDisplayLabel(String rawLabel) {
    final lower = rawLabel.trim().toLowerCase();
    if (lower == 'warm') return 'Warm';
    if (lower == 'cool') return 'Cool';
    if (lower == 'neutral') return 'Neutral';
    if (lower == 'uncertain') return uncertainUndertoneLabel;
    return rawLabel.trim();
  }

  static int parseHexColorString(String? hexStr, {int fallback = 0xFF8C6258}) {
    if (hexStr == null || hexStr.trim().isEmpty) return fallback;
    final cleaned = hexStr.trim().replaceFirst('#', '');
    final parsed = int.tryParse(cleaned, radix: 16);
    if (parsed == null) return fallback;
    return normalizeOpaqueColorHex(parsed);
  }

  static List<Map<String, dynamic>> defaultPaletteForPersonalColor(
    String personalColor,
  ) {
    final lower = personalColor.trim().toLowerCase();
    if (lower.contains('spring')) {
      return const [
        {'name': 'Warm Coral', 'hex': 0xFFE67E66},
        {'name': 'Golden Peach', 'hex': 0xFFF2B38A},
        {'name': 'Fresh Mint', 'hex': 0xFF8BC4A6},
        {'name': 'Sunny Camel', 'hex': 0xFFD29B63},
      ];
    }
    if (lower.contains('summer')) {
      return const [
        {'name': 'Soft Rose', 'hex': 0xFFC98B9A},
        {'name': 'Dusty Mauve', 'hex': 0xFF9F7A8E},
        {'name': 'Powder Blue', 'hex': 0xFF8EA9C1},
        {'name': 'Cool Cocoa', 'hex': 0xFF7D6266},
      ];
    }
    if (lower.contains('winter')) {
      return const [
        {'name': 'Berry Crimson', 'hex': 0xFF8F2442},
        {'name': 'Plum Wine', 'hex': 0xFF632B4F},
        {'name': 'Royal Navy', 'hex': 0xFF283A63},
        {'name': 'Icy Taupe', 'hex': 0xFFA69CA2},
      ];
    }
    return const [
      {'name': 'Deep Espresso', 'hex': 0xFF6B381B},
      {'name': 'Warm Caramel', 'hex': 0xFFC6946E},
      {'name': 'Soft Sand Peach', 'hex': 0xFFE1BBA0},
      {'name': 'Muted Sage Olive', 'hex': 0xFF8EAE86},
    ];
  }

  static String defaultSummaryForPersonalColor(
    String personalColor,
    String skinTone,
  ) {
    final lower = personalColor.trim().toLowerCase();
    if (lower.contains('spring')) {
      return 'Palet warna Spring bernuansa cerah dan segar yang selaras dengan skin tone $skinTone.';
    }
    if (lower.contains('summer')) {
      return 'Palet warna Summer bernuansa lembut dan sejuk yang selaras dengan skin tone $skinTone.';
    }
    if (lower.contains('winter')) {
      return 'Palet warna Winter bernuansa tegas dan kontras yang selaras dengan skin tone $skinTone.';
    }
    if (lower.contains('autumn')) {
      return 'Palet warna Autumn bernuansa hangat dan earthy yang selaras dengan skin tone $skinTone.';
    }
    if (lower == 'belum pasti' || lower == 'uncertain') {
      return 'Bukti visual dari foto belum cukup kuat untuk menentukan Personal Color secara pasti. Kamu tetap dapat melihat hasil Skin Tone $skinTone.';
    }
    if (lower == 'tidak tersedia' || lower == 'unavailable') {
      return 'Analisis Personal Color sementara tidak tersedia. Hasil Skin Tone $skinTone tetap dapat digunakan.';
    }
    return 'Palet warna referensi yang selaras dengan karakteristik skin tone $skinTone.';
  }

  final String? analysisId;
  final String? photoUrl;
  final String? photoPath;
  final String? localPhotoPath;
  final String? createdAt;
  final String skinTone;
  final String skinToneStatus; // 'completed' | 'uncertain' | 'unavailable'
  final int skinToneHex;
  final String undertone;
  final int undertoneHex;
  final String undertoneStatus; // 'completed' | 'uncertain' | 'unavailable' | 'deferred'
  final String? undertoneConfidence; // 'low' | 'medium' | 'high' (internal qualitative level)
  final String? undertoneExplanation;
  final String? undertoneRecommendation;
  final List<String> undertoneQualityConcerns;
  final String personalColor;
  final String personalColorStatus; // 'completed' | 'uncertain' | 'unavailable'
  final String? personalColorConfidenceLevel; // 'low' | 'medium' | 'high'
  final String? personalColorExplanation;
  final String? personalColorRecommendation;
  final String summary;
  final String confidence;
  final double? skinToneConfidence;
  final double? personalColorConfidence;
  final String? qualityStatus;
  final List<String> qualityWarnings;
  final String? modelStatus;
  final List<Map<String, dynamic>> palette;
  final Map<String, dynamic>? metrics;
  final bool isPremiumLocked;
  final bool isSavedToHistory;
  final String? historySaveError;
  final List<AnalysisRecommendationRef> recommendations;

  bool get isPersonalColorUncertain =>
      personalColorStatus == 'uncertain' ||
      personalColor.trim().toLowerCase() == 'uncertain' ||
      personalColor.trim().toLowerCase() == 'belum pasti';
  bool get isPersonalColorUnavailable =>
      personalColorStatus == 'unavailable' ||
      personalColorStatus == 'failed' ||
      personalColor.trim().isEmpty ||
      personalColor.trim().toLowerCase() == 'tidak tersedia';
  bool get hasValidPersonalColor =>
      !isPersonalColorUncertain && !isPersonalColorUnavailable;

  bool get isSkinToneUncertain =>
      skinToneStatus == 'uncertain' ||
      skinTone.trim().toLowerCase() == 'uncertain' ||
      skinTone.trim().toLowerCase() == 'belum pasti';
  bool get isSkinToneUnavailable =>
      skinToneStatus == 'unavailable' ||
      skinToneStatus == 'failed' ||
      skinTone.trim().isEmpty ||
      skinTone.trim().toLowerCase() == 'tidak tersedia';
  bool get hasValidSkinTone => !isSkinToneUncertain && !isSkinToneUnavailable;

  /// Menurunkan sub-label rinci Skin Tone dari skala Monk Skin Tone (`1..10`).
  static String? skinToneSubLabelForMstScale(int? mstScale) {
    switch (mstScale) {
      case 1:
        return 'Fair';
      case 2:
        return 'Fair to Light';
      case 3:
        return 'Light';
      case 4:
        return 'Light to Medium';
      case 5:
        return 'Medium';
      case 6:
        return 'Medium to Deep';
      case 7:
      case 8:
        return 'Deep';
      case 9:
      case 10:
        return 'Rich Deep';
      default:
        return null;
    }
  }

  /// Sub-label rinci Skin Tone berbasis MST (`Fair`, `Light to Medium`, dll.) jika tersedia.
  /// Mengembalikan `null` untuk data riwayat lama yang belum memiliki metadata MST.
  String? get skinToneSubLabel {
    final rawSub = (metrics?['skin_tone_sub_label'] ??
            metrics?['skinToneSubLabel'])
        ?.toString()
        .trim();
    if (rawSub != null && rawSub.isNotEmpty) {
      return rawSub;
    }
    final rawMst = metrics?['mst_scale'];
    if (rawMst is int) {
      return skinToneSubLabelForMstScale(rawMst);
    }
    if (rawMst is num) {
      return skinToneSubLabelForMstScale(rawMst.toInt());
    }
    return null;
  }

  bool get isUndertoneDeferred =>
      undertoneStatus == 'deferred' || isDeferredUndertoneValue(undertone);
  bool get isUndertoneUncertain =>
      undertoneStatus == 'uncertain' ||
      undertone.trim().toLowerCase() == 'uncertain' ||
      undertone.trim().toLowerCase() == 'belum pasti';
  bool get isUndertoneUnavailable =>
      undertoneStatus == 'unavailable' ||
      undertoneStatus == 'failed' ||
      undertone.trim().toLowerCase() == 'tidak tersedia';
  bool get hasValidUndertone =>
      !isUndertoneDeferred && !isUndertoneUncertain && !isUndertoneUnavailable;

  const AnalysisResultModel({
    this.analysisId,
    this.photoUrl,
    this.photoPath,
    this.localPhotoPath,
    this.createdAt,
    required this.skinTone,
    this.skinToneStatus = 'completed',
    required this.skinToneHex,
    required this.undertone,
    required this.undertoneHex,
    this.undertoneStatus = 'completed',
    this.undertoneConfidence,
    this.undertoneExplanation,
    this.undertoneRecommendation,
    this.undertoneQualityConcerns = const [],
    required this.personalColor,
    this.personalColorStatus = 'completed',
    this.personalColorConfidenceLevel,
    this.personalColorExplanation,
    this.personalColorRecommendation,
    this.summary =
        'Palet warna hangat dengan nuansa earthy yang bisa kamu jadikan referensi.',
    this.confidence = '',
    this.skinToneConfidence,
    this.personalColorConfidence,
    this.qualityStatus,
    this.qualityWarnings = const [],
    this.modelStatus,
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
    String? skinToneStatus,
    int? skinToneHex,
    String? undertone,
    int? undertoneHex,
    String? undertoneStatus,
    String? undertoneConfidence,
    String? undertoneExplanation,
    String? undertoneRecommendation,
    List<String>? undertoneQualityConcerns,
    String? personalColor,
    String? personalColorStatus,
    String? personalColorConfidenceLevel,
    String? personalColorExplanation,
    String? personalColorRecommendation,
    String? summary,
    String? confidence,
    double? skinToneConfidence,
    double? personalColorConfidence,
    String? qualityStatus,
    List<String>? qualityWarnings,
    String? modelStatus,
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
      skinToneStatus: skinToneStatus ?? this.skinToneStatus,
      skinToneHex: skinToneHex ?? this.skinToneHex,
      undertone: undertone ?? this.undertone,
      undertoneHex: undertoneHex ?? this.undertoneHex,
      undertoneStatus: undertoneStatus ?? this.undertoneStatus,
      undertoneConfidence: undertoneConfidence ?? this.undertoneConfidence,
      undertoneExplanation: undertoneExplanation ?? this.undertoneExplanation,
      undertoneRecommendation:
          undertoneRecommendation ?? this.undertoneRecommendation,
      undertoneQualityConcerns:
          undertoneQualityConcerns ?? this.undertoneQualityConcerns,
      personalColor: personalColor ?? this.personalColor,
      personalColorStatus: personalColorStatus ?? this.personalColorStatus,
      personalColorConfidenceLevel:
          personalColorConfidenceLevel ?? this.personalColorConfidenceLevel,
      personalColorExplanation:
          personalColorExplanation ?? this.personalColorExplanation,
      personalColorRecommendation:
          personalColorRecommendation ?? this.personalColorRecommendation,
      summary: summary ?? this.summary,
      confidence: confidence ?? this.confidence,
      skinToneConfidence: skinToneConfidence ?? this.skinToneConfidence,
      personalColorConfidence:
          personalColorConfidence ?? this.personalColorConfidence,
      qualityStatus: qualityStatus ?? this.qualityStatus,
      qualityWarnings: qualityWarnings ?? this.qualityWarnings,
      modelStatus: modelStatus ?? this.modelStatus,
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
      'undertoneStatus': undertoneStatus,
      if (undertoneConfidence != null)
        'undertoneConfidence': undertoneConfidence,
      if (undertoneExplanation != null)
        'undertoneExplanation': undertoneExplanation,
      if (undertoneRecommendation != null)
        'undertoneRecommendation': undertoneRecommendation,
      if (undertoneQualityConcerns.isNotEmpty)
        'undertoneQualityConcerns': undertoneQualityConcerns,
      'personalColor': personalColor,
      'personalColorStatus': personalColorStatus,
      if (personalColorConfidenceLevel != null)
        'personalColorConfidenceLevel': personalColorConfidenceLevel,
      if (personalColorExplanation != null)
        'personalColorExplanation': personalColorExplanation,
      if (personalColorRecommendation != null)
        'personalColorRecommendation': personalColorRecommendation,
      'summary': summary,
      'confidence': confidence,
      if (skinToneConfidence != null) 'skinToneConfidence': skinToneConfidence,
      if (personalColorConfidence != null)
        'personalColorConfidence': personalColorConfidence,
      if (qualityStatus != null) 'qualityStatus': qualityStatus,
      if (qualityWarnings.isNotEmpty) 'qualityWarnings': qualityWarnings,
      if (modelStatus != null) 'modelStatus': modelStatus,
      'palette': palette,
      if (metrics != null) 'metrics': metrics,
      'isPremiumLocked': isPremiumLocked,
      'isSavedToHistory': isSavedToHistory,
      if (recommendations.isNotEmpty)
        'recommendations': recommendations.map((r) => r.toJson()).toList(),
    };
  }

  /// Parser khusus respons resmi FastAPI `POST /api/v1/analyze` (BYOU-AI MVP).
  factory AnalysisResultModel.fromAnalyzeApiJson(Map<String, dynamic> json) {
    final skinToneObj = json['skin_tone'] is Map
        ? Map<String, dynamic>.from(json['skin_tone'] as Map)
        : const <String, dynamic>{};
    final personalColorObj = json['personal_color'] is Map
        ? Map<String, dynamic>.from(json['personal_color'] as Map)
        : const <String, dynamic>{};
    final undertoneObj = json['undertone'] is Map
        ? Map<String, dynamic>.from(json['undertone'] as Map)
        : const <String, dynamic>{};

    final rawSkinStatus =
        (skinToneObj['status'] ?? 'completed').toString().trim().toLowerCase();
    final rawSkinLabel = (skinToneObj['label'] ?? '').toString().trim();
    String skinToneLabel;
    String resolvedSkinStatus;
    if (rawSkinStatus == 'uncertain' ||
        rawSkinLabel.toLowerCase() == 'uncertain') {
      skinToneLabel = 'Belum Pasti';
      resolvedSkinStatus = 'uncertain';
    } else if (rawSkinStatus == 'unavailable' ||
        rawSkinStatus == 'failed' ||
        rawSkinLabel.isEmpty) {
      skinToneLabel = 'Tidak Tersedia';
      resolvedSkinStatus = 'unavailable';
    } else {
      skinToneLabel = rawSkinLabel;
      resolvedSkinStatus = 'completed';
    }
    final rawPcStatus =
        (personalColorObj['status'] ?? 'completed').toString().trim().toLowerCase();
    final rawPcLabel = (personalColorObj['label'] ?? '').toString().trim();
    final rawPcConfLevel =
        personalColorObj['confidence_level']?.toString().trim();
    final rawPcExpl = personalColorObj['explanation']?.toString().trim();
    final rawPcRec = personalColorObj['recommendation']?.toString().trim();

    String personalColorLabel;
    String resolvedPcStatus;
    if (rawPcStatus == 'uncertain' || rawPcLabel.toLowerCase() == 'uncertain') {
      personalColorLabel = 'Belum Pasti';
      resolvedPcStatus = 'uncertain';
    } else if (rawPcStatus == 'unavailable' ||
        rawPcStatus == 'failed' ||
        rawPcLabel.isEmpty) {
      personalColorLabel = 'Tidak Tersedia';
      resolvedPcStatus = 'unavailable';
    } else {
      personalColorLabel = rawPcLabel;
      resolvedPcStatus = 'completed';
    }

    final skinToneConf = (skinToneObj['confidence'] as num?)?.toDouble();
    final personalColorConf =
        (personalColorObj['confidence'] as num?)?.toDouble();

    final rawSkinHexStr = skinToneObj['hex']?.toString();
    final defaultSkinHex = skinToneLabel.toLowerCase() == 'light'
        ? 0xFFD9AE94
        : skinToneLabel.toLowerCase() == 'deep'
            ? 0xFF54382E
            : 0xFF8C6258;
    final resolvedSkinHex =
        parseHexColorString(rawSkinHexStr, fallback: defaultSkinHex);

    final rawUndertoneStatus =
        (undertoneObj['status'] ?? 'deferred').toString().trim().toLowerCase();
    final rawUndertoneLabel = undertoneObj['label']?.toString().trim() ?? '';
    final rawUtConf = undertoneObj['confidence']?.toString().trim();
    final rawUtExpl = undertoneObj['explanation']?.toString().trim();
    final rawUtRec = undertoneObj['recommendation']?.toString().trim();
    final rawUtConcerns = undertoneObj['quality_concern'];
    final parsedUtConcerns = rawUtConcerns is List
        ? rawUtConcerns
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : const <String>[];

    String resolvedUndertone;
    String resolvedUtStatus;
    int resolvedUtHex;

    if (rawUndertoneStatus == 'completed' &&
        (rawUndertoneLabel.toLowerCase() == 'warm' ||
            rawUndertoneLabel.toLowerCase() == 'cool' ||
            rawUndertoneLabel.toLowerCase() == 'neutral')) {
      resolvedUndertone = formatUndertoneDisplayLabel(rawUndertoneLabel);
      resolvedUtStatus = 'completed';
      resolvedUtHex = swatchHexForUndertone(resolvedUndertone);
    } else if (rawUndertoneStatus == 'uncertain' ||
        rawUndertoneLabel.toLowerCase() == 'uncertain') {
      resolvedUndertone = uncertainUndertoneLabel;
      resolvedUtStatus = 'uncertain';
      resolvedUtHex = deferredUndertoneHex;
    } else if (rawUndertoneStatus == 'unavailable' ||
        rawUndertoneStatus == 'failed') {
      resolvedUndertone = unavailableUndertoneLabel;
      resolvedUtStatus = 'unavailable';
      resolvedUtHex = deferredUndertoneHex;
    } else {
      resolvedUndertone = deferredUndertoneLabel;
      resolvedUtStatus = 'deferred';
      resolvedUtHex = deferredUndertoneHex;
    }

    final warningsRaw = json['quality_warnings'];
    final parsedWarnings = warningsRaw is List
        ? warningsRaw
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : const <String>[];

    final confidenceStr = skinToneConf != null
        ? '${(skinToneConf * 100).toStringAsFixed(1)}%'
        : '';
    final parsedMetrics = json['metrics'] is Map
        ? Map<String, dynamic>.from(json['metrics'] as Map)
        : null;

    return AnalysisResultModel(
      skinTone: skinToneLabel,
      skinToneStatus: resolvedSkinStatus,
      skinToneHex: resolvedSkinHex,
      undertone: resolvedUndertone,
      undertoneHex: resolvedUtHex,
      undertoneStatus: resolvedUtStatus,
      undertoneConfidence:
          (rawUtConf != null && rawUtConf.isNotEmpty) ? rawUtConf : null,
      undertoneExplanation:
          (rawUtExpl != null && rawUtExpl.isNotEmpty) ? rawUtExpl : null,
      undertoneRecommendation:
          (rawUtRec != null && rawUtRec.isNotEmpty) ? rawUtRec : null,
      undertoneQualityConcerns: parsedUtConcerns,
      personalColor: personalColorLabel,
      personalColorStatus: resolvedPcStatus,
      personalColorConfidenceLevel:
          (rawPcConfLevel != null && rawPcConfLevel.isNotEmpty)
              ? rawPcConfLevel
              : null,
      personalColorExplanation:
          (rawPcExpl != null && rawPcExpl.isNotEmpty) ? rawPcExpl : null,
      personalColorRecommendation:
          (rawPcRec != null && rawPcRec.isNotEmpty) ? rawPcRec : null,
      summary: defaultSummaryForPersonalColor(
        personalColorLabel,
        skinToneLabel,
      ),
      confidence: confidenceStr,
      skinToneConfidence: skinToneConf,
      personalColorConfidence: personalColorConf,
      qualityStatus: json['quality_status']?.toString(),
      qualityWarnings: parsedWarnings,
      modelStatus: json['model_status']?.toString(),
      palette: defaultPaletteForPersonalColor(personalColorLabel),
      metrics: parsedMetrics,
      isPremiumLocked: true,
    );
  }

  factory AnalysisResultModel.fromJson(Map<String, dynamic> json) {
    // Jika payload berasal langsung dari FastAPI `/api/v1/analyze` (nested object)
    if (json['skin_tone'] is Map || json['personal_color'] is Map) {
      return AnalysisResultModel.fromAnalyzeApiJson(json);
    }

    final rawPalette = json['palette'] as List?;
    final parsedSkinTone =
        (json['skinTone'] ?? json['skin_tone']) as String? ?? 'Medium';
    final parsedPersonalColor =
        (json['personalColor'] ?? json['personal_color']) as String? ??
            'Autumn';
    final parsedPalette = rawPalette != null
        ? rawPalette
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList()
        : defaultPaletteForPersonalColor(parsedPersonalColor);

    final rawSkinHex = (json['skinToneHex'] ?? json['skin_tone_hex']) as num?;
    final rawUtHex = (json['undertoneHex'] ?? json['undertone_hex']) as num?;
    final rawUndertone = json['undertone'] as String?;
    final bool utDeferred = isDeferredUndertoneValue(rawUndertone);
    final rawWarnings =
        (json['qualityWarnings'] ?? json['quality_warnings']) as List?;
    final parsedWarnings = rawWarnings != null
        ? rawWarnings
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : const <String>[];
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
      skinTone: parsedSkinTone,
      skinToneHex: rawSkinHex != null
          ? normalizeOpaqueColorHex(rawSkinHex.toInt())
          : 0xFF8C6258,
      undertone: utDeferred ? deferredUndertoneLabel : rawUndertone!,
      undertoneHex: rawUtHex != null
          ? normalizeOpaqueColorHex(rawUtHex.toInt())
          : (utDeferred ? deferredUndertoneHex : 0xFFDEC4A1),
      personalColor: parsedPersonalColor,
      summary: (json['summary'] ?? json['karakteristik']) as String? ??
          defaultSummaryForPersonalColor(parsedPersonalColor, parsedSkinTone),
      confidence: json['confidence'] as String? ?? '',
      skinToneConfidence:
          (json['skinToneConfidence'] as num?)?.toDouble(),
      personalColorConfidence:
          (json['personalColorConfidence'] as num?)?.toDouble(),
      qualityStatus:
          (json['qualityStatus'] ?? json['quality_status'])?.toString(),
      qualityWarnings: parsedWarnings,
      modelStatus: (json['modelStatus'] ?? json['model_status'])?.toString(),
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
