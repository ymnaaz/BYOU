import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import '../main.dart';
import '../models/product_model.dart';
import '../services/analysis_history_store.dart';
import '../services/api_service.dart';
import '../services/supabase_config.dart';
import 'kamera_page.dart';
import 'rekomendasi_page.dart';

class LoadingPage extends StatefulWidget {
  final KameraCapturePayload? capturePayload;
  final String userEmail;
  final String? userId;
  final ValueChanged<AnalysisResultModel> onFinish;
  final Duration autoTransitionDelay;
  final Future<AnalysisResultModel> Function()? analyzerOverride;

  const LoadingPage({
    super.key,
    this.capturePayload,
    this.userEmail = 'yumna@gmail.com',
    this.userId,
    required this.onFinish,
    this.autoTransitionDelay = const Duration(milliseconds: 250),
    this.analyzerOverride,
  });

  @override
  State<LoadingPage> createState() => _LoadingPageState();
}

class _LoadingPageState extends State<LoadingPage> {
  double _progress = 0.25;
  String _statusText = 'Memeriksa pencahayaan dan area wajah...';
  bool _isAnalyzing = true;
  bool _hasStartedAnalysis = false;
  Timer? _transitionTimer;

  @override
  void initState() {
    super.initState();
    _runAnalysis();
  }

  @override
  void dispose() {
    _transitionTimer?.cancel();
    super.dispose();
  }

  Future<void> _runAnalysis() async {
    if (_hasStartedAnalysis) return;
    _hasStartedAnalysis = true;

    final payload = widget.capturePayload;
    final analysisId = (payload?.analysisId != null &&
            payload!.analysisId!.trim().isNotEmpty)
        ? payload.analysisId!.trim()
        : AnalysisHistoryStore.generateAnalysisId();

    setState(() {
      _progress = 0.45;
      _statusText = 'Mengenali karakter skin tone dan undertone...';
    });

    final rawResult = widget.analyzerOverride != null
        ? await widget.analyzerOverride!()
        : await ApiService.analyzeFacePhoto(
            payload?.imagePath ?? 'kamera_wajah.png',
            imageBytes: payload?.imageBytes,
            sampleKey: payload?.sampleKey ?? 'sample_medium_warm',
            analysisId: analysisId,
            email: widget.userEmail,
          );

    if (!mounted) return;
    setState(() {
      _progress = 0.78;
      _statusText = 'Menyimpan hasil dan menyiapkan rekomendasi...';
    });

    // Persiapkan foto analisis (simpan salinan lokal persisten + upload ke Supabase Storage)
    Uint8List? photoBytes = payload?.imageBytes;
    if ((photoBytes == null || photoBytes.isEmpty) &&
        payload?.imagePath != null &&
        payload!.imagePath.isNotEmpty &&
        payload.imagePath != 'kamera_wajah.png') {
      try {
        final f = File(payload.imagePath);
        if (f.existsSync()) {
          photoBytes = await f.readAsBytes();
        }
      } catch (_) {}
    }

    String? localPhotoPath;
    String? remotePhotoUrl;
    String? remotePhotoPath;
    bool uploadFailedOnSupabase = false;
    final sbClient = SupabaseConfig.clientOrNull;
    final bool isSupabaseConfigured = sbClient != null;

    if (widget.analyzerOverride == null && isSupabaseConfigured) {
      debugPrint(
        '[History] LoadingPage analysisId=$analysisId, '
        'currentUser=${sbClient.auth.currentUser?.id ?? 'null'}',
      );
    }

    if (photoBytes != null && photoBytes.isNotEmpty) {
      final userKey = widget.userId ?? widget.userEmail;
      localPhotoPath = await AnalysisHistoryStore.saveLocalAnalysisPhoto(
        userKey: widget.userEmail,
        analysisId: analysisId,
        bytes: photoBytes,
      );
      if (widget.analyzerOverride == null && isSupabaseConfigured) {
        if (!ApiService.isSupabaseAuthenticated) {
          uploadFailedOnSupabase = true;
        } else {
          final uploaded = await ApiService.uploadAnalysisPhotoWithPath(
            userKey: userKey,
            analysisId: analysisId,
            bytes: photoBytes,
          );
          if (uploaded != null) {
            remotePhotoPath = uploaded.storagePath;
            remotePhotoUrl = uploaded.signedUrl;
          } else {
            uploadFailedOnSupabase = true;
          }
        }
      }
    } else if (widget.analyzerOverride == null && isSupabaseConfigured) {
      uploadFailedOnSupabase = true;
      debugPrint(
        '[History] ERROR LoadingPage: photoBytes kosong pada mode Supabase untuk analysisId=$analysisId',
      );
    }

    // Ambil katalog produk untuk menyimpan referensi rekomendasi sesi ini
    List<Map<String, dynamic>> catalog = kCatalogProducts;
    if (widget.analyzerOverride == null) {
      try {
        final fetched = await ApiService.fetchProducts();
        if (fetched.isNotEmpty) {
          catalog = fetched;
        }
      } catch (_) {}
    }

    final createdAt = AnalysisHistoryStore.formatTimestamp(DateTime.now());
    final baseResult = rawResult.copyWith(
      analysisId: analysisId,
      photoUrl: remotePhotoUrl,
      photoPath: remotePhotoPath,
      localPhotoPath: localPhotoPath,
      createdAt: createdAt,
    );
    final recRefs = AnalysisHistoryStore.buildRecommendationRefs(
      catalog: catalog,
      analysis: baseResult,
    );

    // Auto-save tepat 1 kali dengan idempotensi `1 analysisId = 1 history record`
    bool savedOk = false;
    String? saveError;
    if (widget.analyzerOverride != null) {
      AnalysisHistoryStore.upsertSession(
        AnalysisHistorySession(
          analysisId: analysisId,
          userEmail: widget.userEmail,
          userId: widget.userId,
          photoUrl: remotePhotoUrl,
          photoPath: remotePhotoPath,
          localPhotoPath: localPhotoPath,
          skinTone: baseResult.skinTone,
          skinToneHex: baseResult.skinToneHex,
          undertone: baseResult.undertone,
          undertoneHex: baseResult.undertoneHex,
          personalColor: baseResult.personalColor,
          summary: baseResult.summary,
          palette: baseResult.palette,
          createdAt: createdAt,
          recommendations: recRefs,
        ),
      );
      savedOk = true;
    } else if (uploadFailedOnSupabase) {
      // Jangan menyimpan history ke Supabase seolah foto sudah tersimpan bila upload foto gagal / sesi tidak aktif
      savedOk = false;
      saveError = ApiService.lastHistoryError ??
          (!ApiService.isSupabaseAuthenticated
              ? 'Sesi login Supabase tidak aktif (auth.currentUser == null). Silakan masuk kembali.'
              : 'Gagal mengunggah foto analisis ke Supabase Storage.');
      debugPrint('[History] ERROR LoadingPage abort saveHistory: $saveError');
    } else {
      savedOk = await ApiService.saveHistory(
        analysisId: analysisId,
        userId: widget.userId,
        email: widget.userEmail,
        photoUrl: remotePhotoUrl,
        photoPath: remotePhotoPath,
        localPhotoPath: localPhotoPath,
        photoBytes: photoBytes,
        createdAt: createdAt,
        skinTone: baseResult.skinTone,
        skinToneHex: baseResult.skinToneHex,
        undertone: baseResult.undertone,
        undertoneHex: baseResult.undertoneHex,
        personalColor: baseResult.personalColor,
        palette: baseResult.palette,
        recommendations: recRefs,
        karakteristik: baseResult.summary,
        confidence: baseResult.confidence,
        metrics: baseResult.metrics,
      );
      if (!savedOk) {
        saveError = ApiService.lastHistoryError ??
            'Gagal menyimpan hasil analisis ke riwayat server.';
      }
    }

    final enrichedResult = baseResult.copyWith(
      isSavedToHistory: savedOk,
      historySaveError: saveError,
      clearHistorySaveError: savedOk,
      recommendations: recRefs,
    );

    if (!mounted) return;
    setState(() {
      _progress = 1.0;
      _isAnalyzing = false;
      _statusText = savedOk
          ? 'Analisis selesai! Membuka hasil warna kulitmu...'
          : 'Analisis selesai, tetapi penyimpanan ke server gagal.';
    });

    if (widget.autoTransitionDelay == Duration.zero) {
      widget.onFinish(enrichedResult);
    } else {
      _transitionTimer?.cancel();
      _transitionTimer = Timer(widget.autoTransitionDelay, () {
        if (mounted) {
          widget.onFinish(enrichedResult);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 8),
        const Text(
          'ANALISIS WARNA KULIT',
          style: TextStyle(
            fontSize: 10.5,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w700,
            color: CocokinColors.primaryMauve,
          ),
        ),
        const SizedBox(height: 16),

        // Kotak Pink Ikon Pemindaian Wajah sesuai identitas visual COCOKIN
        Container(
          width: double.infinity,
          height: 125,
          decoration: BoxDecoration(
            color: CocokinColors.bgSoftPink,
            borderRadius: BorderRadius.circular(18),
          ),
          alignment: Alignment.center,
          child: Icon(
            _isAnalyzing
                ? Icons.tag_faces_outlined
                : Icons.check_circle_outline_rounded,
            size: 52,
            color: CocokinColors.primaryMauve,
          ),
        ),
        const SizedBox(height: 22),

        Text(
          _isAnalyzing ? 'Sedang mengenali warna\nterbaikmu' : 'Analisis Selesai!',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _statusText,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12.5, color: CocokinColors.textBody),
        ),
        const SizedBox(height: 24),

        const Text(
          'Menganalisis warna kulitmu...',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: CocokinColors.textBody,
          ),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: _progress,
            minHeight: 6,
            backgroundColor: CocokinColors.borderLight,
            valueColor: const AlwaysStoppedAnimation<Color>(
              CocokinColors.primaryMauve,
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
