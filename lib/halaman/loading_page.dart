import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../main.dart';
import '../models/product_model.dart';
import '../services/analysis_history_store.dart';
import '../services/api_service.dart';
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

    // Persiapkan foto analisis (simpan salinan lokal persisten + coba upload ke Supabase Storage)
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
    if (photoBytes != null && photoBytes.isNotEmpty) {
      final userKey = widget.userId ?? widget.userEmail;
      localPhotoPath = await AnalysisHistoryStore.saveLocalAnalysisPhoto(
        userKey: widget.userEmail,
        analysisId: analysisId,
        bytes: photoBytes,
      );
      if (widget.analyzerOverride == null) {
        final uploaded = await ApiService.uploadAnalysisPhotoWithPath(
          userKey: userKey,
          analysisId: analysisId,
          bytes: photoBytes,
        );
        remotePhotoPath = uploaded?.storagePath;
        remotePhotoUrl = uploaded?.signedUrl;
      }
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
    final enrichedResult = rawResult.copyWith(
      analysisId: analysisId,
      photoUrl: remotePhotoUrl,
      photoPath: remotePhotoPath,
      localPhotoPath: localPhotoPath,
      createdAt: createdAt,
    );
    final recRefs = AnalysisHistoryStore.buildRecommendationRefs(
      catalog: catalog,
      analysis: enrichedResult,
    );

    // Auto-save tepat 1 kali dengan idempotensi `1 analysisId = 1 history record`
    if (widget.analyzerOverride != null) {
      AnalysisHistoryStore.upsertSession(
        AnalysisHistorySession(
          analysisId: analysisId,
          userEmail: widget.userEmail,
          userId: widget.userId,
          photoUrl: remotePhotoUrl,
          photoPath: remotePhotoPath,
          localPhotoPath: localPhotoPath,
          skinTone: enrichedResult.skinTone,
          skinToneHex: enrichedResult.skinToneHex,
          undertone: enrichedResult.undertone,
          undertoneHex: enrichedResult.undertoneHex,
          personalColor: enrichedResult.personalColor,
          summary: enrichedResult.summary,
          palette: enrichedResult.palette,
          createdAt: createdAt,
          recommendations: recRefs,
        ),
      );
    } else {
      await ApiService.saveHistory(
        analysisId: analysisId,
        userId: widget.userId,
        email: widget.userEmail,
        photoUrl: remotePhotoUrl,
        photoPath: remotePhotoPath,
        localPhotoPath: localPhotoPath,
        createdAt: createdAt,
        skinTone: enrichedResult.skinTone,
        skinToneHex: enrichedResult.skinToneHex,
        undertone: enrichedResult.undertone,
        undertoneHex: enrichedResult.undertoneHex,
        personalColor: enrichedResult.personalColor,
        palette: enrichedResult.palette,
        recommendations: recRefs,
        karakteristik: enrichedResult.summary,
      );
    }

    if (!mounted) return;
    setState(() {
      _progress = 1.0;
      _isAnalyzing = false;
      _statusText = 'Analisis selesai! Membuka hasil warna kulitmu...';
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
