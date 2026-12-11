import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../main.dart';
import '../services/analysis_history_store.dart';
import '../services/api_service.dart';
import '../services/camera_image_helper.dart';

enum CameraPermissionStatus {
  unknown,
  granted,
  denied,
  permanentlyDenied,
  unavailable,
}

/// Menentukan status izin kamera secara deterministik berdasarkan status native Android,
/// flag `shouldShowRequestPermissionRationale`, kode error plugin kamera, serta jumlah penolakan.
CameraPermissionStatus resolveCameraPermissionStatus({
  required bool granted,
  bool? shouldShowRationale,
  String errorCode = '',
  int deniedCount = 0,
}) {
  if (granted) {
    return CameraPermissionStatus.granted;
  }

  final code = errorCode.toLowerCase();
  if (code.contains('withoutprompt') || code.contains('restricted')) {
    return CameraPermissionStatus.permanentlyDenied;
  }

  if (shouldShowRationale != null) {
    if (shouldShowRationale) {
      return CameraPermissionStatus.denied;
    }
    if (deniedCount >= 1) {
      return CameraPermissionStatus.permanentlyDenied;
    }
  }

  return deniedCount >= 2
      ? CameraPermissionStatus.permanentlyDenied
      : CameraPermissionStatus.denied;
}

/// Menentukan indeks kamera tujuan saat pengguna menekan tombol switch (Depan <-> Belakang).
/// Menghindari siklus antar beberapa lensa belakang (wide/ultrawide/telephoto) di HP modern.
int findSwitchedCameraIndex(
  List<CameraDescription> cameras,
  int currentIndex,
) {
  if (cameras.length < 2) return currentIndex;
  final current = cameras[currentIndex.clamp(0, cameras.length - 1)];
  final targetDirection = current.lensDirection == CameraLensDirection.front
      ? CameraLensDirection.back
      : CameraLensDirection.front;

  final oppositeIdx = cameras.indexWhere(
    (c) => c.lensDirection == targetDirection,
  );
  if (oppositeIdx != -1) {
    return oppositeIdx;
  }
  return (currentIndex + 1) % cameras.length;
}

class KameraCapturePayload {
  final String? analysisId;
  final String imagePath;
  final Uint8List? imageBytes;
  final String sampleKey;
  final String label;

  const KameraCapturePayload({
    this.analysisId,
    required this.imagePath,
    this.imageBytes,
    this.sampleKey = 'sample_medium_warm',
    this.label = 'Foto Wajah',
  });
}

class KameraPage extends StatefulWidget {
  final ValueChanged<KameraCapturePayload> onCapture;
  final Uint8List? initialPreviewBytes;
  final String? initialPreviewPath;

  const KameraPage({
    super.key,
    required this.onCapture,
    this.initialPreviewBytes,
    this.initialPreviewPath,
  });

  /// Menghitung area crop pada viewport preview kamera/galeri.
  /// Seluruh bingkai preview persegi panjang merupakan area crop aktual (1:1 WYSIWYG).
  static Rect computeCropRect(Size viewportSize) {
    return Rect.fromLTWH(0, 0, viewportSize.width, viewportSize.height);
  }

  @override
  State<KameraPage> createState() => _KameraPageState();
}

class _KameraPageState extends State<KameraPage> with WidgetsBindingObserver {
  static const MethodChannel _permissionChannel =
      MethodChannel('cocokin/camera_permission');

  CameraController? _cameraController;
  List<CameraDescription> _cameras = [];
  int _selectedCameraIdx = 0;
  bool _isCameraInitialized = false;
  bool _isInitializingCamera = true;
  bool _isTakingPicture = false;
  bool _flashEnabled = false;
  CameraPermissionStatus _permissionStatus = CameraPermissionStatus.unknown;
  int _permissionDeniedCount = 0;
  bool _openedSettings = false;

  bool _isPreviewStep = false;
  bool _isSubmittingAnalysis = false;
  Uint8List? _selectedBytes;
  Size? _selectedImageSize;
  bool _needsInitialCenterTransform = false;
  String _selectedPath = '';
  String _selectedLabel = 'Foto Wajah';
  Size _viewportSize = const Size(320, 360);

  final TransformationController _transformController =
      TransformationController();

  bool get _isCurrentCameraFront =>
      _cameras.isNotEmpty &&
      _selectedCameraIdx < _cameras.length &&
      _cameras[_selectedCameraIdx].lensDirection == CameraLensDirection.front;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.initialPreviewBytes != null &&
        widget.initialPreviewBytes!.isNotEmpty) {
      _selectedBytes = widget.initialPreviewBytes;
      _selectedPath = widget.initialPreviewPath ?? 'preview_foto.png';
      _selectedLabel = 'Foto Galeri';
      _isPreviewStep = true;
      _isInitializingCamera = false;
      _needsInitialCenterTransform = true;
      unawaited(_loadSelectedImageSizeAndCenter(widget.initialPreviewBytes!));
    } else {
      _initLiveCamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cameraController?.dispose();
    _transformController.dispose();
    super.dispose();
  }

  Future<void> _toggleFlash() async {
    final controller = _cameraController;
    if (controller == null ||
        !controller.value.isInitialized ||
        _isCurrentCameraFront) {
      return;
    }
    final next = !_flashEnabled;
    try {
      await controller.setFlashMode(next ? FlashMode.torch : FlashMode.off);
      if (mounted) {
        setState(() => _flashEnabled = next);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: CocokinColors.textDark,
            content: Text(
              'Flash tidak didukung pada kamera ini.',
              style: TextStyle(fontSize: 12),
            ),
          ),
        );
      }
    }
  }

  Size _computePreviewChildSize(Size viewportSize) {
    final imgSize = _selectedImageSize;
    if (imgSize == null || imgSize.width <= 0 || imgSize.height <= 0) {
      return viewportSize;
    }
    final coverScale = CameraImageHelper.computeCoverFitScale(
      srcWidth: imgSize.width,
      srcHeight: imgSize.height,
      viewportSize: viewportSize,
    );
    return Size(imgSize.width * coverScale, imgSize.height * coverScale);
  }

  void _resetPreviewTransform([Size? viewportOverride]) {
    final vp = viewportOverride ?? _viewportSize;
    final childSize = _computePreviewChildSize(vp);
    final storage = CameraImageHelper.computeCenteredTransformStorage(
      childSize: childSize,
      viewportSize: vp,
    );
    _transformController.value = Matrix4.fromFloat64List(storage);
    _needsInitialCenterTransform = false;
  }

  Future<void> _loadSelectedImageSizeAndCenter(Uint8List bytes) async {
    final decodedSize = await CameraImageHelper.decodeImageDimensions(bytes);
    if (!mounted || _selectedBytes != bytes) return;
    setState(() {
      _selectedImageSize = decodedSize;
      _needsInitialCenterTransform = true;
    });
    _resetPreviewTransform();
  }

  void _adjustPreviewZoom(double factor) {
    final current = _transformController.value.clone();
    final currentScale = current.storage[0];
    final nextScale = (currentScale * factor).clamp(1.0, 6.0);
    final appliedFactor = nextScale / (currentScale == 0 ? 1.0 : currentScale);
    final cropCenter = KameraPage.computeCropRect(_viewportSize).center;
    final cx = cropCenter.dx;
    final cy = cropCenter.dy;
    final Matrix4 zoomMat = Matrix4.identity()
      ..translateByDouble(cx, cy, 0.0, 1.0)
      ..scaleByDouble(appliedFactor, appliedFactor, 1.0, 1.0)
      ..translateByDouble(-cx, -cy, 0.0, 1.0);
    _transformController.value = zoomMat * current;
  }

  Future<void> _confirmCropAndAnalyze() async {
    if (_isSubmittingAnalysis || _selectedBytes == null) return;
    setState(() => _isSubmittingAnalysis = true);

    try {
      final cropRect = KameraPage.computeCropRect(_viewportSize);
      final cropped = await CameraImageHelper.cropImageFromViewport(
        imageBytes: _selectedBytes!,
        viewportSize: _viewportSize,
        cropRectInViewport: cropRect,
        matrixStorage: _transformController.value.storage,
        useUnclippedCover: _selectedImageSize != null,
      );

      final croppedPath = await CameraImageHelper.saveCroppedPhotoFile(
        _selectedPath,
        cropped.bytes,
      );

      if (!mounted) return;
      // Samakan preview dengan file hasil crop yang dikirim ke backend
      setState(() {
        _selectedBytes = cropped.bytes;
        _selectedImageSize = Size(
          cropped.width.toDouble(),
          cropped.height.toDouble(),
        );
        _selectedPath = croppedPath;
      });
      _resetPreviewTransform();

      widget.onCapture(
        KameraCapturePayload(
          analysisId: AnalysisHistoryStore.generateAnalysisId(),
          imagePath: croppedPath,
          imageBytes: cropped.bytes,
          label: _selectedLabel,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmittingAnalysis = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF9E3A3A),
          content: Text(
            'Gagal memproses crop foto: $e',
            style: const TextStyle(fontSize: 12),
          ),
        ),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (kIsWeb) return;

    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      if (!_isPreviewStep && _cameraController != null) {
        final oldController = _cameraController;
        _cameraController = null;
        _isCameraInitialized = false;
        oldController?.dispose();
      }
      return;
    }

    if (state == AppLifecycleState.resumed) {
      // Jangan memicu permission request loop otomatis jika izin sebelumnya ditolak.
      // Cek status izin secara diam-diam terlebih dahulu via MethodChannel.
      if (_openedSettings ||
          _permissionStatus == CameraPermissionStatus.permanentlyDenied ||
          _permissionStatus == CameraPermissionStatus.denied) {
        _openedSettings = false;
        _checkPermissionSilentlyAndResume();
      } else if (!_isPreviewStep &&
          _permissionStatus == CameraPermissionStatus.granted &&
          !_isInitializingCamera &&
          (_cameraController == null ||
              !_cameraController!.value.isInitialized)) {
        _initLiveCamera(cameraIndex: _selectedCameraIdx);
      }
    }
  }

  Future<bool?> _checkNativeCameraPermission() async {
    if (kIsWeb) return null;
    try {
      final result = await _permissionChannel
          .invokeMethod<bool>('checkCameraPermission');
      return result;
    } catch (_) {
      return null;
    }
  }

  Future<bool?> _checkNativeCameraRationale() async {
    if (kIsWeb) return null;
    try {
      final result = await _permissionChannel
          .invokeMethod<bool>('shouldShowCameraRationale');
      return result;
    } catch (_) {
      return null;
    }
  }

  Future<void> _openAppSettings() async {
    _openedSettings = true;
    try {
      final opened =
          await _permissionChannel.invokeMethod<bool>('openAppSettings');
      if (opened != true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: CocokinColors.textDark,
            content: Text(
              'Buka Pengaturan HP > Aplikasi > BYOU > Izin untuk mengaktifkan kamera.',
              style: TextStyle(fontSize: 12),
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: CocokinColors.textDark,
            content: Text(
              'Buka Pengaturan HP > Aplikasi > BYOU > Izin untuk mengaktifkan kamera.',
              style: TextStyle(fontSize: 12),
            ),
          ),
        );
      }
    }
  }

  Future<void> _checkPermissionSilentlyAndResume() async {
    final granted = await _checkNativeCameraPermission();
    if (!mounted) return;
    if (granted == true) {
      _permissionDeniedCount = 0;
      await _initLiveCamera(cameraIndex: _selectedCameraIdx);
      return;
    }
    if (granted == false) {
      final rationale = await _checkNativeCameraRationale();
      if (!mounted) return;
      final nextStatus = resolveCameraPermissionStatus(
        granted: false,
        shouldShowRationale: rationale,
        deniedCount: _permissionDeniedCount > 0 ? _permissionDeniedCount : 1,
      );
      setState(() {
        _permissionStatus = nextStatus;
      });
    }
  }

  Future<void> _initLiveCamera({int? cameraIndex}) async {
    if (kIsWeb) {
      setState(() {
        _isInitializingCamera = false;
        _permissionStatus = CameraPermissionStatus.unavailable;
      });
      return;
    }

    if (mounted) {
      setState(() {
        _isInitializingCamera = true;
      });
    }

    try {
      if (_cameras.isEmpty) {
        _cameras = await availableCameras();
      }
      if (_cameras.isEmpty) {
        if (mounted) {
          setState(() {
            _isCameraInitialized = false;
            _isInitializingCamera = false;
            _permissionStatus = CameraPermissionStatus.unavailable;
          });
        }
        return;
      }

      if (cameraIndex != null) {
        _selectedCameraIdx = cameraIndex % _cameras.length;
      } else {
        // Prioritaskan kamera depan (selfie) secara default
        final frontIdx = _cameras.indexWhere(
          (c) => c.lensDirection == CameraLensDirection.front,
        );
        _selectedCameraIdx = frontIdx != -1 ? frontIdx : 0;
      }

      await _cameraController?.dispose();
      _flashEnabled = false;

      final controller = CameraController(
        _cameras[_selectedCameraIdx],
        ResolutionPreset.high,
        enableAudio: false,
      );

      _cameraController = controller;
      await controller.initialize();
      try {
        await controller.lockCaptureOrientation(DeviceOrientation.portraitUp);
      } catch (_) {}
      try {
        await controller.setFlashMode(FlashMode.off);
      } catch (_) {}

      if (mounted) {
        setState(() {
          _isCameraInitialized = true;
          _isInitializingCamera = false;
          _permissionStatus = CameraPermissionStatus.granted;
          _permissionDeniedCount = 0;
        });
      }
    } on CameraException catch (e) {
      if (!mounted) return;
      final code = e.code.toLowerCase();
      final isPermDenied = code.contains('cameraaccessdenied') ||
          code.contains('permission') ||
          code.contains('restricted');

      if (isPermDenied) {
        _permissionDeniedCount++;
        final rationale = await _checkNativeCameraRationale();
        if (!mounted) return;
        final nextStatus = resolveCameraPermissionStatus(
          granted: false,
          shouldShowRationale: rationale,
          errorCode: e.code,
          deniedCount: _permissionDeniedCount,
        );
        setState(() {
          _isCameraInitialized = false;
          _isInitializingCamera = false;
          _permissionStatus = nextStatus;
        });
      } else {
        setState(() {
          _isCameraInitialized = false;
          _isInitializingCamera = false;
          _permissionStatus = CameraPermissionStatus.unavailable;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isCameraInitialized = false;
          _isInitializingCamera = false;
          _permissionStatus = CameraPermissionStatus.unavailable;
        });
      }
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _isInitializingCamera || _isTakingPicture) {
      return;
    }
    final nextIdx = findSwitchedCameraIndex(_cameras, _selectedCameraIdx);
    if (nextIdx == _selectedCameraIdx) return;
    await _initLiveCamera(cameraIndex: nextIdx);
  }

  Future<void> _captureFromLiveCamera() async {
    if (_isTakingPicture) return;

    if (_isCameraInitialized &&
        _cameraController != null &&
        _cameraController!.value.isInitialized) {
      try {
        setState(() => _isTakingPicture = true);
        final bool isFront = _isCurrentCameraFront;
        final XFile file = await _cameraController!.takePicture();
        final rawBytes = await file.readAsBytes();

        // Normalisasi orientasi & pastikan foto kamera depan tidak tersimpan dalam kondisi mirrored
        final normalizedBytes =
            await CameraImageHelper.normalizeCapturedPhotoBytes(
          rawBytes,
          flipHorizontal: isFront,
          maxDimension: 1440,
        );
        final savedPath = await CameraImageHelper.saveNormalizedPhotoFile(
          file.path,
          normalizedBytes,
        );

        final decodedSize =
            await CameraImageHelper.decodeImageDimensions(normalizedBytes);
        if (mounted) {
          setState(() {
            _selectedPath = savedPath;
            _selectedBytes = normalizedBytes;
            _selectedImageSize = decodedSize;
            _needsInitialCenterTransform = true;
            _selectedLabel = isFront ? 'Foto Kamera Depan' : 'Foto Kamera Belakang';
            _isPreviewStep = true;
            _isTakingPicture = false;
          });
          _resetPreviewTransform();
        }
        return;
      } catch (_) {
        if (mounted) {
          setState(() => _isTakingPicture = false);
        }
      }
    }

    // Fallback jika live camera tidak tersedia atau izin ditolak
    if (_permissionStatus == CameraPermissionStatus.denied) {
      await _initLiveCamera(cameraIndex: _selectedCameraIdx);
      return;
    }
    if (_permissionStatus == CameraPermissionStatus.permanentlyDenied) {
      await _openAppSettings();
      return;
    }

    await _pickFromGallery();
  }

  Future<void> _pickFromGallery() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 92,
      );

      if (picked != null) {
        final rawBytes = await picked.readAsBytes();
        // Pertahankan orientasi EXIF yang benar sebelum zoom & crop
        final normalizedBytes =
            await CameraImageHelper.normalizeCapturedPhotoBytes(
          rawBytes,
          flipHorizontal: false,
          maxDimension: 1440,
        );
        final decodedSize =
            await CameraImageHelper.decodeImageDimensions(normalizedBytes);
        if (mounted) {
          setState(() {
            _selectedPath = picked.path;
            _selectedBytes = normalizedBytes;
            _selectedImageSize = decodedSize;
            _needsInitialCenterTransform = true;
            _selectedLabel = 'Foto Galeri';
            _isPreviewStep = true;
          });
          _resetPreviewTransform();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: CocokinColors.textDark,
            content: Text(
              'Tidak dapat membuka galeri: $e',
              style: const TextStyle(fontSize: 12),
            ),
          ),
        );
      }
    }
  }

  void _retakePhoto() {
    _transformController.value = Matrix4.identity();
    setState(() {
      _isPreviewStep = false;
      _isSubmittingAnalysis = false;
      _selectedBytes = null;
      _selectedImageSize = null;
      _needsInitialCenterTransform = false;
      _selectedPath = '';
    });
  }

  Future<void> _showServerIpDialog() async {
    final controller = TextEditingController(text: ApiService.serverHost);
    final chosenHost = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: CocokinColors.bgMain,
          title: const Text(
            'Koneksi Server Analisis',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: CocokinColors.textDark,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Masukkan alamat IP laptop jika server analisis dijalankan melalui jaringan Wi-Fi yang sama:',
                style: TextStyle(fontSize: 12, color: CocokinColors.textBody),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: controller,
                style: const TextStyle(fontSize: 12.5),
                decoration: InputDecoration(
                  hintText: 'localhost atau 192.168.1.x',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              style: ElevatedButton.styleFrom(
                backgroundColor: CocokinColors.primaryMauve,
                foregroundColor: Colors.white,
              ),
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    );

    if (chosenHost != null && chosenHost.isNotEmpty) {
      setState(() {
        ApiService.setServerHost(chosenHost);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onLongPress: _showServerIpDialog,
          child: const Text(
            'BYOU COLOR ANALYSIS',
            style: TextStyle(
              fontSize: 10.5,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
              color: CocokinColors.primaryMauve,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _isPreviewStep ? 'Sesuaikan posisi fotomu' : 'Ambil foto wajahmu',
          style: const TextStyle(
            fontFamily: 'Georgia',
            fontSize: 25,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _isPreviewStep
              ? 'Geser atau perbesar foto untuk memilih area wajah yang ingin dianalisis.'
              : 'Ambil foto wajahmu dengan pencahayaan yang cukup dan merata.',
          style: const TextStyle(
            fontSize: 12.5,
            height: 1.45,
            color: CocokinColors.textBody,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Foto diproses sementara oleh layanan AI (termasuk layanan AI eksternal untuk analisis undertone) dan tidak disimpan permanen tanpa izinmu.',
          style: TextStyle(
            fontSize: 10.5,
            height: 1.35,
            color: CocokinColors.textMuted,
          ),
        ),
        const SizedBox(height: 16),

        // Area Bingkai Kamera dengan Panduan Kepala Oval & Area Crop Jelas
        LayoutBuilder(
          builder: (context, constraints) {
            final double vpW = constraints.maxWidth.isFinite &&
                    constraints.maxWidth > 0
                ? constraints.maxWidth
                : 320.0;
            const double vpH = 360.0;
            final nextVp = Size(vpW, vpH);
            final vpChanged = _viewportSize != nextVp;
            _viewportSize = nextVp;
            if (_isPreviewStep &&
                _selectedImageSize != null &&
                (_needsInitialCenterTransform || vpChanged)) {
              _needsInitialCenterTransform = false;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && _isPreviewStep && _selectedImageSize != null) {
                  _resetPreviewTransform(nextVp);
                }
              });
            }
            final previewChildSize = _computePreviewChildSize(nextVp);

            return Container(
              width: vpW,
              height: vpH,
              decoration: BoxDecoration(
                color: const Color(0xFFDFD3C8),
                borderRadius: BorderRadius.circular(24),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // 1. Tampilan Live Kamera atau Foto Preview Full-Bleed (InteractiveViewer unclipped cover)
                  if (_isPreviewStep && _selectedBytes != null)
                    Positioned.fill(
                      child: InteractiveViewer(
                        transformationController: _transformController,
                        constrained: false,
                        panEnabled: true,
                        scaleEnabled: true,
                        minScale: 1.0,
                        maxScale: 6.0,
                        boundaryMargin: EdgeInsets.zero,
                        child: SizedBox(
                          width: previewChildSize.width,
                          height: previewChildSize.height,
                          child: Image.memory(
                            _selectedBytes!,
                            width: previewChildSize.width,
                            height: previewChildSize.height,
                            fit: BoxFit.fill,
                            gaplessPlayback: true,
                          ),
                        ),
                      ),
                    )
                  else if (_isCameraInitialized &&
                      _cameraController != null &&
                      _cameraController!.value.isInitialized)
                    Positioned.fill(
                      child: FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          width: _cameraController!.value.previewSize?.height ?? 720,
                          height: _cameraController!.value.previewSize?.width ?? 1280,
                          child: CameraPreview(_cameraController!),
                        ),
                      ),
                    )
                  else if (_isInitializingCamera)
                    const Center(
                      child: CircularProgressIndicator(
                        color: CocokinColors.primaryMauve,
                        strokeWidth: 2.5,
                      ),
                    )
                  else if (_permissionStatus == CameraPermissionStatus.denied ||
                      _permissionStatus == CameraPermissionStatus.permanentlyDenied)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.no_photography_outlined,
                              size: 38,
                              color: CocokinColors.primaryMauve,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _permissionStatus ==
                                      CameraPermissionStatus.permanentlyDenied
                                  ? 'Izin kamera ditolak permanen.\nAktifkan izin kamera melalui Pengaturan HP, atau pilih foto dari Galeri.'
                                  : 'Izin kamera diperlukan untuk mengambil foto wajah secara langsung.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12.5,
                                height: 1.4,
                                color: CocokinColors.textDark,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 14),
                            ElevatedButton(
                              onPressed: _permissionStatus ==
                                      CameraPermissionStatus.permanentlyDenied
                                  ? _openAppSettings
                                  : () => _initLiveCamera(
                                        cameraIndex: _selectedCameraIdx,
                                      ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: CocokinColors.primaryMauve,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: Text(
                                _permissionStatus ==
                                        CameraPermissionStatus.permanentlyDenied
                                    ? 'Buka Pengaturan'
                                    : 'Izinkan Kamera',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 32),
                        child: Text(
                          'Kamera belum aktif.\nKetuk tombol Galeri di bawah untuk memilih foto wajah.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: CocokinColors.textBody,
                          ),
                        ),
                      ),
                    ),

                  // 2. Tombol Kecil di Kanan Atas: Zoom/Reset saat Preview, atau Flash opsional saat Live Kamera Belakang
                  if (_isPreviewStep)
                    Positioned(
                      top: 12,
                      right: 12,
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () => _adjustPreviewZoom(0.85),
                            child: _buildSmallCamAction(Icons.zoom_out_rounded),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () => _adjustPreviewZoom(1.20),
                            child: _buildSmallCamAction(Icons.zoom_in_rounded),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: _resetPreviewTransform,
                            child: _buildSmallCamAction(
                              Icons.center_focus_strong_outlined,
                            ),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: _retakePhoto,
                            child: _buildSmallCamAction(Icons.refresh_rounded),
                          ),
                        ],
                      ),
                    )
                  else if (_isCameraInitialized && !_isCurrentCameraFront)
                    Positioned(
                      top: 12,
                      right: 12,
                      child: GestureDetector(
                        onTap: _toggleFlash,
                        child: _buildSmallCamAction(
                          _flashEnabled
                              ? Icons.flash_on_rounded
                              : Icons.flash_off_rounded,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 18),

        // Jika sudah ambil foto -> Tombol Lanjut Analisis (crop aktual) atau Ambil Ulang
        if (_isPreviewStep) ...[
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isSubmittingAnalysis ? null : _confirmCropAndAnalyze,
              style: ElevatedButton.styleFrom(
                backgroundColor: CocokinColors.primaryMauve,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                _isSubmittingAnalysis
                    ? 'Memproses Foto...'
                    : 'Gunakan Foto & Analisis →',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: _retakePhoto,
              style: OutlinedButton.styleFrom(
                foregroundColor: CocokinColors.textDark,
                side: const BorderSide(color: CocokinColors.borderCard),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Ambil Ulang Foto',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ] else ...[
          // 3 Panduan Ikon di Bawah Kamera
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildGuideTip(
                  Icons.wb_sunny_outlined,
                  'Cahaya alami',
                  'Cahaya yang cukup dan merata',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildGuideTip(
                  Icons.center_focus_strong_outlined,
                  'Hadap kamera',
                  'Pastikan wajah terlihat jelas',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildGuideTip(
                  Icons.flash_off_outlined,
                  'Tanpa filter',
                  'Gunakan warna kulit asli',
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),

          // Tombol Shutter Kamera & Pilih Galeri yang Bersih
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Tombol Pilih dari Galeri
              GestureDetector(
                onTap: _pickFromGallery,
                child: Column(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: CocokinColors.borderLight,
                          width: 1.5,
                        ),
                      ),
                      child: const Icon(
                        Icons.photo_library_outlined,
                        color: CocokinColors.primaryMauve,
                        size: 20,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Galeri',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: CocokinColors.textBody,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 28),

              // Tombol Jepret Kamera Utama
              GestureDetector(
                onTap: _captureFromLiveCamera,
                child: Column(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: CocokinColors.primaryMauve,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFFE6D2CE),
                          width: 4,
                        ),
                      ),
                      child: _isTakingPicture
                          ? const Padding(
                              padding: EdgeInsets.all(18),
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(
                              Icons.camera_alt_rounded,
                              color: Colors.white,
                              size: 26,
                            ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Ambil Foto',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: CocokinColors.textDark,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 28),

              // Tombol Putar Kamera (Depan/Belakang)
              GestureDetector(
                onTap: _switchCamera,
                child: Column(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: CocokinColors.borderLight,
                          width: 1.5,
                        ),
                      ),
                      child: const Icon(
                        Icons.flip_camera_android_outlined,
                        color: CocokinColors.primaryMauve,
                        size: 20,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Putar',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: CocokinColors.textBody,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildSmallCamAction(IconData icon) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: const Color(0xFF4A332D).withValues(alpha: 0.65),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 16, color: Colors.white),
    );
  }

  Widget _buildGuideTip(IconData icon, String title, String subtitle) {
    return Column(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: const BoxDecoration(
            color: CocokinColors.bgSoftPink,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 16, color: CocokinColors.primaryMauve),
        ),
        const SizedBox(height: 6),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 10, color: CocokinColors.textMuted),
        ),
      ],
    );
  }
}
