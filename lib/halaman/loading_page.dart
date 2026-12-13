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
  final VoidCallback? onRetakePhoto;
  final Duration autoTransitionDelay;
  final Future<AnalysisResultModel> Function()? analyzerOverride;

  const LoadingPage({
    super.key,
    this.capturePayload,
    this.userEmail = 'yumna@gmail.com',
    this.userId,
    required this.onFinish,
    this.onRetakePhoto,
    this.autoTransitionDelay = const Duration(milliseconds: 250),
    this.analyzerOverride,
  });

  @override
  State<LoadingPage> createState() => _LoadingPageState();
}

class _LoadingPageState extends State<LoadingPage> {
  static const int _aiStageCeiling = 72;
  static const int _saveStageCeiling = 96;

  int _displayPercent = 0;
  int _stageCeiling = _aiStageCeiling;
  bool _isCompletingTo100 = false;
  String _statusText = 'Memeriksa pencahayaan dan area wajah...';
  bool _isAnalyzing = true;
  bool _hasStartedAnalysis = false;
  String? _errorCode;
  String? _errorMessage;
  List<String> _errorWarnings = const [];
  Timer? _progressTimer;
  Timer? _transitionTimer;
  Completer<void>? _completionRampCompleter;

  @override
  void initState() {
    super.initState();
    _startProgressTicker();
    _runAnalysis();
  }

  @override
  void dispose() {
    _progressTimer?.cancel();
    _transitionTimer?.cancel();
    if (_completionRampCompleter != null &&
        !_completionRampCompleter!.isCompleted) {
      _completionRampCompleter!.complete();
    }
    super.dispose();
  }

  Duration _nextTickDelay() {
    if (_isCompletingTo100) {
      if (widget.autoTransitionDelay == Duration.zero) {
        return Duration.zero;
      }
      if (widget.autoTransitionDelay <= const Duration(milliseconds: 150)) {
        return const Duration(microseconds: 400);
      }
      return const Duration(milliseconds: 20);
    }

    if (_stageCeiling <= _aiStageCeiling) {
      if (_displayPercent < 25) return const Duration(milliseconds: 55);
      if (_displayPercent < 50) return const Duration(milliseconds: 95);
      if (_displayPercent < 65) return const Duration(milliseconds: 170);
      return const Duration(milliseconds: 320);
    }

    if (_displayPercent < 85) return const Duration(milliseconds: 45);
    if (_displayPercent < 93) return const Duration(milliseconds: 110);
    return const Duration(milliseconds: 260);
  }

  void _startProgressTicker() {
    _progressTimer?.cancel();
    _scheduleNextProgressTick();
  }

  void _scheduleNextProgressTick() {
    if (!mounted || !_isAnalyzing) return;
    if (_displayPercent >= _stageCeiling) {
      if (_isCompletingTo100 &&
          _displayPercent >= 100 &&
          _completionRampCompleter != null &&
          !_completionRampCompleter!.isCompleted) {
        _completionRampCompleter!.complete();
      }
      return;
    }

    _progressTimer?.cancel();
    _progressTimer = Timer(_nextTickDelay(), () {
      if (!mounted || !_isAnalyzing) return;
      if (_displayPercent < _stageCeiling) {
        setState(() {
          _displayPercent += 1;
        });
      }
      _scheduleNextProgressTick();
    });
  }

  void _advanceStageCeiling(int newCeiling) {
    if (newCeiling <= _stageCeiling) return;
    _stageCeiling = newCeiling.clamp(0, 100);
    if (_progressTimer == null || !_progressTimer!.isActive) {
      _scheduleNextProgressTick();
    }
  }

  Future<void> _animateProgressTo100() async {
    _isCompletingTo100 = true;
    _stageCeiling = 100;
    if (_displayPercent >= 100) return;

    if (widget.autoTransitionDelay == Duration.zero) {
      _progressTimer?.cancel();
      while (mounted && _isAnalyzing && _displayPercent < 100) {
        setState(() {
          _displayPercent += 1;
        });
        await Future<void>.delayed(Duration.zero);
      }
      return;
    }

    _completionRampCompleter = Completer<void>();
    _progressTimer?.cancel();
    _scheduleNextProgressTick();
    await _completionRampCompleter!.future;
  }

  void _stopProgressOnError() {
    _progressTimer?.cancel();
    _isCompletingTo100 = false;
    if (_completionRampCompleter != null &&
        !_completionRampCompleter!.isCompleted) {
      _completionRampCompleter!.complete();
    }
  }

  void _retryAnalysis() {
    _progressTimer?.cancel();
    _transitionTimer?.cancel();
    setState(() {
      _hasStartedAnalysis = false;
      _isAnalyzing = true;
      _displayPercent = 0;
      _stageCeiling = _aiStageCeiling;
      _isCompletingTo100 = false;
      _statusText = 'Memeriksa pencahayaan dan area wajah...';
      _errorCode = null;
      _errorMessage = null;
      _errorWarnings = const [];
    });
    _startProgressTicker();
    _runAnalysis();
  }

  String _errorTitleForCode(String? code) {
    switch (code) {
      case 'no_face':
        return 'Wajah Tidak Terdeteksi';
      case 'multi_face':
        return 'Terdeteksi Lebih dari Satu Wajah';
      case 'quality_failed':
        return 'Kualitas Foto Belum Memenuhi Syarat';
      case 'orientation_uncertain':
        return 'Orientasi Wajah Tidak Pasti';
      case 'skin_roi_invalid':
        return 'Area Kulit Wajah Tidak Terbaca';
      case 'file_too_large':
        return 'Ukuran Foto Terlalu Besar';
      case 'invalid_image':
        return 'Foto Tidak Valid';
      case 'server_unreachable':
      case 'timeout':
      case 'network_error':
        return 'Server Analisis Tidak Terjangkau';
      case 'gemini_unavailable':
      case 'service_unavailable':
      case 'model_not_found':
      case 'rate_limited':
      case 'api_key_missing':
      case 'auth_error':
        return 'Layanan Analisis Sementara Tidak Tersedia';
      default:
        return 'Analisis Tidak Dapat Diselesaikan';
    }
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
      _statusText = 'Menganalisis skin tone, undertone dan personal color...';
    });

    late final AnalysisResultModel rawResult;
    try {
      rawResult = widget.analyzerOverride != null
          ? await widget.analyzerOverride!()
          : await ApiService.analyzeFacePhoto(
              payload?.imagePath ?? 'kamera_wajah.png',
              imageBytes: payload?.imageBytes,
              sampleKey: payload?.sampleKey ?? 'sample_medium_warm',
              analysisId: analysisId,
              email: widget.userEmail,
            );
    } on AiAnalysisException catch (e) {
      if (!mounted) return;
      _stopProgressOnError();
      final displayMessage = e.errorCode == 'multi_face'
          ? '${e.message}\nPerbesar (zoom) atau atur ulang posisi area crop agar hanya satu wajah yang berada di dalam bingkai.'
          : e.message;
      setState(() {
        _isAnalyzing = false;
        _errorCode = e.errorCode;
        _errorMessage = displayMessage;
        _errorWarnings = e.qualityWarnings;
        _statusText = displayMessage;
      });
      return;
    } catch (e) {
      if (!mounted) return;
      _stopProgressOnError();
      final msg =
          'Terjadi kendala saat menganalisis foto. Silakan coba lagi atau ambil foto ulang. ($e)';
      setState(() {
        _isAnalyzing = false;
        _errorCode = 'unexpected_error';
        _errorMessage = msg;
        _errorWarnings = const [];
        _statusText = msg;
      });
      return;
    }

    if (!mounted) return;
    setState(() {
      _statusText = 'Menyimpan hasil dan menyiapkan rekomendasi...';
    });
    _advanceStageCeiling(_saveStageCeiling);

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
    await _animateProgressTo100();

    if (!mounted) return;
    setState(() {
      _displayPercent = 100;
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
    final bool hasError = _errorMessage != null && _errorMessage!.isNotEmpty;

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

        // Kotak Ikon Status Analisis
        Container(
          width: double.infinity,
          height: 125,
          decoration: BoxDecoration(
            color: hasError
                ? const Color(0xFFFBEAEA)
                : CocokinColors.bgSoftPink,
            borderRadius: BorderRadius.circular(18),
            border: hasError
                ? Border.all(color: const Color(0xFFE2B3B3))
                : null,
          ),
          alignment: Alignment.center,
          child: Icon(
            hasError
                ? Icons.error_outline_rounded
                : (_isAnalyzing
                    ? Icons.tag_faces_outlined
                    : Icons.check_circle_outline_rounded),
            size: 52,
            color: hasError
                ? const Color(0xFF9E3A3A)
                : CocokinColors.primaryMauve,
          ),
        ),
        const SizedBox(height: 22),

        Text(
          hasError
              ? _errorTitleForCode(_errorCode)
              : (_isAnalyzing
                  ? 'Sedang mengenali warna\nterbaikmu'
                  : 'Analisis Selesai!'),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: hasError
                ? const Color(0xFF8C2D2D)
                : CocokinColors.textDark,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          hasError ? _errorMessage! : _statusText,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12.5, color: CocokinColors.textBody),
        ),

        if (hasError && _errorWarnings.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8EE),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE7D3B3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: _errorWarnings
                  .map(
                    (w) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        '• $w',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: CocokinColors.textBody,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],

        const SizedBox(height: 24),

        if (hasError) ...[
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                if (widget.onRetakePhoto != null) {
                  widget.onRetakePhoto!();
                } else {
                  Navigator.maybePop(context);
                }
              },
              icon: const Icon(Icons.camera_alt_outlined, size: 17),
              label: const Text(
                'Ambil Foto Ulang',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: CocokinColors.primaryMauve,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _retryAnalysis,
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: const Text(
                'Coba Lagi',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: CocokinColors.textDark,
                side: const BorderSide(color: CocokinColors.borderCard),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ] else ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Menganalisis warna kulitmu...',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: CocokinColors.textBody,
                ),
              ),
              Text(
                '$_displayPercent%',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: CocokinColors.primaryMauve,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: _displayPercent / 100.0,
              minHeight: 6,
              backgroundColor: CocokinColors.borderLight,
              valueColor: const AlwaysStoppedAnimation<Color>(
                CocokinColors.primaryMauve,
              ),
            ),
          ),
        ],
        const SizedBox(height: 24),
      ],
    );
  }
}
