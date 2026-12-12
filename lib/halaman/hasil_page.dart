import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import '../main.dart';
import '../models/product_model.dart';
import '../services/analysis_history_store.dart';
import '../services/api_service.dart';
import '../services/premium_access_helper.dart';
import '../services/supabase_config.dart';

class HasilPage extends StatefulWidget {
  final AnalysisResultModel analysisResult;
  final String userEmail;
  final String? userId;
  final AccountType accountType;
  final VoidCallback onGoToRekomendasi;
  final VoidCallback? onGoToRiwayat;
  final VoidCallback? onUpgradePremium;

  const HasilPage({
    super.key,
    required this.analysisResult,
    this.userEmail = 'yumna@gmail.com',
    this.userId,
    this.accountType = AccountType.free,
    required this.onGoToRekomendasi,
    this.onGoToRiwayat,
    this.onUpgradePremium,
  });

  @override
  State<HasilPage> createState() => _HasilPageState();
}

class _HasilPageState extends State<HasilPage> {
  bool _isSaved = false;
  bool _isSaving = false;
  String? _saveErrorMsg;

  @override
  void initState() {
    super.initState();
    final res = widget.analysisResult;
    final aid = res.analysisId;
    final bool isSupabaseMode = SupabaseConfig.clientOrNull != null;
    if (isSupabaseMode) {
      _isSaved = res.isSavedToHistory;
    } else if (aid != null && aid.isNotEmpty) {
      _isSaved = AnalysisHistoryStore.hasSession(widget.userEmail, aid);
    }
    _saveErrorMsg = res.historySaveError;

    if (_saveErrorMsg != null && _saveErrorMsg!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF9E3A3A),
            content: Text(
              _saveErrorMsg!,
              style: const TextStyle(fontSize: 12),
            ),
            duration: const Duration(seconds: 4),
          ),
        );
      });
    }
  }

  Future<void> _handleSaveResult() async {
    if (_isSaving) return;
    final res = widget.analysisResult;
    final bool isSupabaseMode = SupabaseConfig.clientOrNull != null;
    final bool alreadySaved = _isSaved &&
        (isSupabaseMode
            ? ApiService.isSupabaseAuthenticated
            : (res.analysisId != null &&
                AnalysisHistoryStore.hasSession(
                  widget.userEmail,
                  res.analysisId!,
                )));

    if (!alreadySaved) {
      setState(() {
        _isSaving = true;
        _saveErrorMsg = null;
      });

      final bool ok = await ApiService.saveHistory(
        analysisId: res.analysisId,
        userId: widget.userId,
        email: widget.userEmail,
        photoUrl: res.photoUrl,
        photoPath: res.photoPath,
        localPhotoPath: res.localPhotoPath,
        createdAt: res.createdAt,
        skinTone: res.skinTone,
        skinToneHex: res.skinToneHex,
        undertone: res.undertone,
        undertoneHex: res.undertoneHex,
        personalColor: res.personalColor,
        palette: res.palette,
        recommendations: res.recommendations,
        karakteristik: res.summary,
        confidence: res.confidence,
        metrics: res.metrics,
      );

      if (!mounted) return;
      setState(() => _isSaving = false);

      if (!ok) {
        final errMsg = ApiService.lastHistoryError ??
            'Gagal menyimpan hasil analisis ke riwayat server.';
        setState(() {
          _isSaved = false;
          _saveErrorMsg = errMsg;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF9E3A3A),
            content: Text(
              errMsg,
              style: const TextStyle(fontSize: 12),
            ),
            duration: const Duration(seconds: 4),
          ),
        );
        return;
      }

      setState(() {
        _isSaved = true;
        _saveErrorMsg = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: CocokinColors.textDark,
          content: Text(
            'Hasil analisis berhasil disimpan ke Riwayat Akun.',
            style: TextStyle(fontSize: 12),
          ),
          duration: Duration(seconds: 2),
        ),
      );
    }

    if (widget.onGoToRiwayat != null) {
      widget.onGoToRiwayat!();
    }
  }

  Widget? _buildAnalyzedPhotoCard(AnalysisResultModel res) {
    final url = res.photoUrl;
    final localPath = res.localPhotoPath;

    Widget? buildLocalImage() {
      if (!kIsWeb && localPath != null && localPath.isNotEmpty) {
        final file = File(localPath);
        if (file.existsSync()) {
          return Image.file(
            file,
            fit: BoxFit.cover,
            width: double.infinity,
            height: 210,
          );
        }
      }
      return null;
    }

    Widget? imageWidget;
    if (url != null &&
        (url.startsWith('http://') || url.startsWith('https://'))) {
      imageWidget = Image.network(
        url,
        fit: BoxFit.cover,
        width: double.infinity,
        height: 210,
        errorBuilder: (_, __, ___) =>
            buildLocalImage() ?? const SizedBox.shrink(),
      );
    } else {
      imageWidget = buildLocalImage();
    }

    if (imageWidget == null) return null;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: CocokinColors.borderCard),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: imageWidget,
      ),
    );
  }

  static const String _qualityEstimationNote =
      'Hasil analisis merupakan estimasi dan dapat dipengaruhi oleh kondisi pencahayaan serta kualitas kamera perangkat yang digunakan.';

  /// Menyajikan catatan kualitas foto dari backend secara objektif tanpa klaim
  /// berlebihan bahwa fitur wajah/warna kulit tetap terdeteksi dengan jelas.
  static String _formatQualityWarning(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return trimmed;

    final reassurancePattern = RegExp(
      r'[\.,;]?\s*(?:namun|tetapi|tapi|meski begitu|meskipun demikian)\b[^.]*(?:tetap|masih)[^.]*(?:jelas|terdeteksi|terbaca|terlihat)[^.]*\.?',
      caseSensitive: false,
    );
    if (!reassurancePattern.hasMatch(trimmed)) {
      return trimmed;
    }

    final base = trimmed
        .replaceAll(reassurancePattern, '')
        .trim()
        .replaceFirst(RegExp(r'[\.,;\s]+$'), '');
    if (base.isEmpty) {
      return 'Kondisi kualitas foto dapat memengaruhi persepsi warna kulit dan hasil analisis.';
    }
    return '$base, sehingga dapat memengaruhi persepsi warna kulit dan hasil analisis.';
  }

  @override
  Widget build(BuildContext context) {
    final res = widget.analysisResult;
    final analyzedPhotoWidget = _buildAnalyzedPhotoCard(res);

    return Column(
      children: [
        const Text(
          'HASIL ANALISIS WARNA',
          style: TextStyle(
            fontSize: 10.5,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w700,
            color: CocokinColors.primaryMauve,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Ini warna yang cocok\nuntukmu!',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            height: 1.2,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        const SizedBox(height: 18),

        // Foto wajah yang baru dianalisis
        if (analyzedPhotoWidget != null) analyzedPhotoWidget,

        if (res.qualityWarnings.isNotEmpty) ...[
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8EE),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE7D3B3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Catatan Kualitas Foto',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: CocokinColors.textDark,
                  ),
                ),
                const SizedBox(height: 4),
                ...res.qualityWarnings.map(
                  (w) => Text(
                    '• ${_formatQualityWarning(w)}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: CocokinColors.textBody,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  _qualityEstimationNote,
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.35,
                    color: CocokinColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],

        // 2 Kartu Terbuka: Skin Tone & Undertone
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 20,
                  horizontal: 12,
                ),
                decoration: BoxDecoration(
                  color: CocokinColors.bgSoftPink,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: CocokinColors.borderCard),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Color(res.skinToneHex),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      res.skinTone,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: CocokinColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      (res.skinToneSubLabel != null &&
                              res.skinToneSubLabel!.isNotEmpty)
                          ? 'Skin Tone (${res.skinToneSubLabel})'
                          : 'Skin Tone',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        color: CocokinColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 20,
                  horizontal: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: CocokinColors.borderCard),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: res.hasValidUndertone
                            ? Color(res.undertoneHex)
                            : const Color(0xFFEDE7E3),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: CocokinColors.borderLight,
                          width: 1.5,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: !res.hasValidUndertone
                          ? Icon(
                              res.isUndertoneUncertain
                                  ? Icons.help_outline_rounded
                                  : (res.isUndertoneUnavailable
                                      ? Icons.cloud_off_rounded
                                      : Icons.schedule_rounded),
                              size: 20,
                              color: CocokinColors.textMuted,
                            )
                          : null,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      res.hasValidUndertone
                          ? res.undertone
                          : (res.isUndertoneUncertain
                              ? AnalysisResultModel.uncertainUndertoneLabel
                              : (res.isUndertoneUnavailable
                                  ? AnalysisResultModel.unavailableUndertoneLabel
                                  : AnalysisResultModel.deferredUndertoneLabel)),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: res.hasValidUndertone ? 17 : 14,
                        fontWeight: FontWeight.w700,
                        color: res.hasValidUndertone
                            ? CocokinColors.textDark
                            : CocokinColors.textBody,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      res.hasValidUndertone
                          ? 'Undertone'
                          : (res.isUndertoneUncertain
                              ? 'Undertone • Perlu Foto Lain'
                              : (res.isUndertoneUnavailable
                                  ? 'Undertone • Sementara Gangguan'
                                  : 'Undertone • Segera Hadir')),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        color: CocokinColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Kartu Personal Color: Terkunci untuk Free, Terbuka Penuh untuk Premium
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: CocokinColors.borderCard),
          ),
          child: widget.accountType == AccountType.premium
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Personal Color',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: CocokinColors.textMuted,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3E5D8),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: const Text(
                            'Premium',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: CocokinColors.primaryMauve,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      res.personalColor,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: CocokinColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      (res.personalColorExplanation != null &&
                              res.personalColorExplanation!.isNotEmpty)
                          ? res.personalColorExplanation!
                          : res.summary,
                      style: const TextStyle(
                        fontSize: 12,
                        color: CocokinColors.textBody,
                      ),
                    ),
                    if (res.personalColorRecommendation != null &&
                        res.personalColorRecommendation!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Saran: ${res.personalColorRecommendation!}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: CocokinColors.textMuted,
                        ),
                      ),
                    ],
                    if (res.hasValidPersonalColor) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          for (final item in res.palette)
                            Expanded(
                              child: Container(
                                height: 42,
                                margin: const EdgeInsets.only(right: 8),
                                decoration: BoxDecoration(
                                  color: Color(
                                    (item['hex'] as num).toInt(),
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Personal Color',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: CocokinColors.textMuted,
                          ),
                        ),
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 16,
                          color: CocokinColors.primaryMauve,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        vertical: 16,
                        horizontal: 14,
                      ),
                      decoration: BoxDecoration(
                        color: CocokinColors.bgMain,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: CocokinColors.borderLight),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 150,
                            height: 14,
                            decoration: BoxDecoration(
                              color: CocokinColors.borderCard,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: 210,
                            height: 10,
                            decoration: BoxDecoration(
                              color: CocokinColors.borderLight,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Upgrade ke Premium untuk melihat Personal Color',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: CocokinColors.textDark,
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: widget.onUpgradePremium,
                              icon: const Icon(
                                Icons.lock_open_rounded,
                                size: 15,
                              ),
                              label: const Text(
                                'Upgrade ke Premium',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: CocokinColors.primaryMauve,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 16),

        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: widget.onGoToRekomendasi,
            style: ElevatedButton.styleFrom(
              backgroundColor: CocokinColors.primaryMauve,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              'Lihat Rekomendasi Produk →',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (_saveErrorMsg != null && _saveErrorMsg!.isNotEmpty) ...[
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFFBEAEA),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2B3B3)),
            ),
            child: Text(
              _saveErrorMsg!,
              style: const TextStyle(
                fontSize: 11.5,
                color: Color(0xFF9E3A3A),
              ),
            ),
          ),
        ],
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: _isSaving ? null : _handleSaveResult,
            style: OutlinedButton.styleFrom(
              foregroundColor: CocokinColors.textDark,
              side: const BorderSide(color: CocokinColors.borderCard),
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              _isSaving
                  ? 'Menyimpan ke Riwayat...'
                  : (_isSaved
                      ? 'Lihat Riwayat Hasil Analisis'
                      : 'Simpan & Lihat Riwayat Analisis'),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
