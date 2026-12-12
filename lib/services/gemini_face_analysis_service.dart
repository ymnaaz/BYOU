import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../models/product_model.dart';
import 'api_service.dart';
import 'gemini_config.dart';
import 'lighting_quality_helper.dart';

/// Service analisis foto wajah langsung dari Flutter ke Google Gemini Vision REST API
/// (`POST https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent`).
///
/// Menangani validasi kualitas foto, Skin Tone, Undertone, dan Personal Color dalam satu
/// permintaan terstruktur dengan validasi skema & enum ketat di sisi Dart.
class GeminiFaceAnalysisService {
  static const String _apiBaseUrl =
      'https://generativelanguage.googleapis.com/v1beta/models';

  static const Set<String> _validRejectReasons = {
    'none',
    'no_face',
    'multi_face',
    'quality_failed',
  };

  static const Map<String, String> _validSkinToneLabels = {
    'light': 'Light',
    'medium': 'Medium',
    'deep': 'Deep',
  };

  static const Set<String> _validUndertoneLabels = {
    'warm',
    'cool',
    'neutral',
  };

  static const Map<String, String> _validPersonalColorSeasons = {
    'spring': 'Spring',
    'summer': 'Summer',
    'autumn': 'Autumn',
    'winter': 'Winter',
  };

  static const Set<String> _validConfidences = {'low', 'medium', 'high'};
  static const Set<String> _validValues = {'light', 'medium', 'deep'};
  static const Set<String> _validChromas = {'muted', 'medium', 'clear'};
  static const Set<String> _validContrasts = {'low', 'medium', 'high'};

  static final RegExp _hexColorRegex = RegExp(r'^#?[0-9A-Fa-f]{6}$');

  /// Override factory [HttpClient] khusus pengujian offline (unit test).
  @visibleForTesting
  static HttpClient Function()? httpClientFactoryOverride;

  /// Override evaluator pencahayaan khusus pengujian offline (unit test).
  @visibleForTesting
  static Future<LightingAssessment?> Function(Uint8List bytes)?
      lightingEvaluatorOverride;

  static const Duration defaultPrimaryModelTimeout = Duration(seconds: 30);
  static const Duration defaultPerModelTimeout = Duration(seconds: 20);

  static const Set<int> _fallbackServerStatusCodes = {500, 502, 503, 504};

  static const Set<String> _fallbackEligibleErrorCodes = {
    'rate_limited',
    'service_unavailable',
    'model_not_found',
    'timeout',
    'invalid_response',
  };

  /// Aturan analisis rinci yang dikirim sebagai `systemInstruction` ke Gemini.
  static const String systemInstruction = '''
Kamu adalah asisten analis warna wajah (personal color & skin tone visual estimator) untuk aplikasi kecantikan BYOU.
Tugasmu adalah melakukan validasi kualitas foto wajah serta mengestimasi Skin Tone, Undertone, dan Personal Color berdasarkan SATU foto wajah yang diberikan, lalu mengembalikan JSON ketat sesuai skema.

WAJIB PATUHI SEMUA ATURAN BERIKUT:

1. VALIDASI FOTO WAJAH (`face_validation`):
   - Hitung jumlah wajah jelas di foto (`face_count`).
   - Jika `face_count == 0` -> `reject_reason = "no_face"`, `is_usable = false`.
   - Jika `face_count > 1` -> `reject_reason = "multi_face"`, `is_usable = false`.
   - Gunakan `reject_reason = "quality_failed"` dan `is_usable = false` HANYA jika foto benar-benar tidak bisa dibaca sama sekali (misalnya terlalu buram ekstrem, gelap ekstrem, overexposed ekstrem, wajah tertutup masker/tangan, atau color cast ekstrem sehingga kulit wajah tidak terlihat). Isi `quality_warnings` dalam Bahasa Indonesia yang jelas.
   - Jika foto memiliki tepat 1 wajah yang cukup jelas dan dapat dianalisis -> `face_count = 1`, `is_usable = true`, `reject_reason = "none"`. Jika ada catatan ringan (misalnya sedikit bayangan atau pencahayaan kurang ideal), tetap set `is_usable = true` dengan mengisi `quality_warnings` seperlunya.
   - ATURAN WAJIB JIKA `is_usable == true`: kamu WAJIB memilih tepat satu kategori yang paling condong/mendekati untuk `skin_tone`, `undertone`, dan `personal_color` (jangan pernah mengembalikan nilai ragu/tidak pasti). Jika kondisi foto agak menantang atau hasil berada di perbatasan tipis, tetap pilih kategori yang paling condong, turunkan `confidence` ke `"low"` atau `"medium"`, lalu jelaskan singkat alasannya di `explanation` dan/atau `quality_concern`.

2. ATURAN SKIN TONE (`Light` | `Medium` | `Deep`) & MONK SKIN TONE (`mst_scale` 1–10):
   - Evaluasi HANYA tingkat kecerahan kulit alami wajah dari area dahi tengah atau pipi yang cahayanya paling merata (BUKAN area bayangan rahang/leher). Abaikan rambut, hijab, baju, latar belakang, aksesori, dan makeup tebal.
   - Tentukan nilai `mst_scale` (integer 1 sampai 10) sesuai patokan kulit pengguna Asia/Indonesia:
     - `MST 1–3` (`Light`): `1 = Fair` (sangat cerah/porcelain), `2 = Fair to Light` (ivory/putih cerah), `3 = Light` (putih cerah hingga kuning langsat terang). Kulit terang/kuning langsat cerah Asia masuk `MST 2–3` (`Light`), BUKAN `Medium`.
     - `MST 4–6` (`Medium`): `4 = Light to Medium` (kuning langsat hangat), `5 = Medium` (sawo matang terang–sedang), `6 = Medium to Deep` (sawo matang agak gelap / tan).
     - `MST 7–10` (`Deep`): `7–8 = Deep` (sawo matang gelap / cokelat tua), `9–10 = Rich Deep` (cokelat sangat gelap / deep espresso). JANGAN pernah menggunakan label "Dark".
   - Jika Skin Tone berada di perbatasan, WAJIB pilih satu nilai `mst_scale` yang paling mendekati (`1–3 -> Light`, `4–6 -> Medium`, `7–10 -> Deep`).
   - Kompensasikan pencahayaan indoor yang agak redup agar kulit terang tidak bias ke `Medium`; kulit Deep di cahaya terang tetap Deep, dan kulit Light di cahaya redup tetap Light.
   - Estimasi kode warna `hex` (`#RRGGBB`, tepat 6 digit heksadesimal) yang paling mendekati warna kulit alami pipi/dahi.

3. ATURAN UNDERTONE (`warm` | `cool` | `neutral`):
   - Evaluasi HANYA rona dasar di bawah permukaan kulit wajah alami:
     - `warm`: pilih HANYA jika kecenderungan kekuningan (yellow), keemasan (golden), atau peach terlihat jelas dominan.
     - `cool`: pilih HANYA jika kecenderungan kemerahan lembut (pink/rosy) atau sedikit kebiruan (bluish) terlihat jelas dominan.
     - `neutral`: jika rona hangat (kuning/golden/peach) dan rona sejuk (pink/rosy/kebiruan) tampak seimbang atau tipis/perbatasan sehingga tidak ada yang jelas dominan, WAJIB pilih `neutral`.
   - Undertone INDEPENDEN dari Skin Tone (`Light` / `Medium` / `Deep` berbasis `mst_scale`): semua level dapat memiliki undertone warm, cool, maupun neutral. Jangan menganggap kulit gelap otomatis warm atau kulit terang otomatis cool.
   - Gunakan nilai referensi `CIE-Lab a*` (merah-hijau) dan `CIE-Lab b*` (kuning-biru) yang diberikan pada prompt pengguna sebagai sinyal bantu objektif bersama observasi visual kulit wajah. JANGAN membalikkan rona asli kulit yang terlihat jelas hanya karena spekulasi pencahayaan ruangan (kecuali terdapat color cast ekstrem).
   - Jangan mengarang ciri yang tidak terlihat di foto (misalnya pembuluh darah pergelangan tangan).
   - Jika pencahayaan kurang ideal atau makeup agak tebal namun foto masih lolos `is_usable == true`, tetap pilih kategori yang paling condong, turunkan `confidence` ke `"low"` atau `"medium"`, dan tulis catatannya di `quality_concern`.

4. ATURAN PERSONAL COLOR (`Spring` | `Summer` | `Autumn` | `Winter`):
   - Evaluasi gabungan 4 dimensi visual wajah: `undertone`, `value` (`light`/`medium`/`deep`), `chroma` (`muted`/`medium`/`clear`), dan `contrast` (`low`/`medium`/`high` antara kulit, mata, alis, dan bibir alami).
   - WAJIB SELARAS DENGAN `undertone`:
     - Jika `undertone == "warm"` -> `personal_color.season` HANYA boleh `"Spring"` atau `"Autumn"`.
     - Jika `undertone == "cool"` -> `personal_color.season` HANYA boleh `"Summer"` atau `"Winter"`.
     - Jika `undertone == "neutral"` -> `personal_color.season` boleh salah satu dari `"Spring"`, `"Summer"`, `"Autumn"`, atau `"Winter"` sesuai kombinasi `value`, `chroma`, dan `contrast` yang paling dominan.
   - `Spring`: warm (atau neutral-warm), chroma clear/bright, value light–medium, contrast low–medium.
   - `Summer`: cool (atau neutral-cool), chroma muted/soft, value light–medium, contrast low–medium.
   - `Autumn`: warm (atau neutral-warm), chroma muted/earthy/rich, value medium–deep, contrast low–medium.
   - `Winter`: cool (atau neutral-cool), chroma clear/vivid, value medium–deep (atau light dengan kontras fitur tinggi), contrast medium–high.
   - JANGAN menentukan musim hanya dari warna rambut hitam, warna hijab, pakaian, atau latar belakang. Pengguna Asia/Indonesia berambut gelap atau berhijab tetap bisa masuk Spring, Summer, Autumn, maupun Winter.
   - Skin Tone tetap independen dari `undertone` dan `personal_color`. Jika Personal Color berada di perbatasan dua musim yang masih selaras dengan `undertone`, pilih satu musim yang paling dominan lalu turunkan `confidence` ke `"low"` atau `"medium"`.

5. ATURAN UMUM:
   - Jangan klaim diagnosis medis/ilmiah mutlak; ini adalah estimasi visual dari satu foto.
   - Tulis seluruh `explanation`, `recommendation`, `quality_warnings`, dan `quality_concern` dalam Bahasa Indonesia yang ringkas, sopan, dan mudah dipahami.
''';

  /// Skema JSON ketat (`responseSchema`) untuk Gemini `generateContent`.
  static Map<String, dynamic> get responseSchema => <String, dynamic>{
        'type': 'OBJECT',
        'properties': <String, dynamic>{
          'face_validation': <String, dynamic>{
            'type': 'OBJECT',
            'properties': <String, dynamic>{
              'face_count': <String, dynamic>{'type': 'INTEGER'},
              'is_usable': <String, dynamic>{'type': 'BOOLEAN'},
              'reject_reason': <String, dynamic>{
                'type': 'STRING',
                'enum': ['none', 'no_face', 'multi_face', 'quality_failed'],
              },
              'quality_warnings': <String, dynamic>{
                'type': 'ARRAY',
                'items': <String, dynamic>{'type': 'STRING'},
              },
            },
            'required': [
              'face_count',
              'is_usable',
              'reject_reason',
              'quality_warnings',
            ],
          },
          'skin_tone': <String, dynamic>{
            'type': 'OBJECT',
            'properties': <String, dynamic>{
              'label': <String, dynamic>{
                'type': 'STRING',
                'enum': ['Light', 'Medium', 'Deep'],
              },
              'mst_scale': <String, dynamic>{'type': 'INTEGER'},
              'hex': <String, dynamic>{'type': 'STRING'},
              'confidence': <String, dynamic>{
                'type': 'STRING',
                'enum': ['low', 'medium', 'high'],
              },
              'explanation': <String, dynamic>{'type': 'STRING'},
              'recommendation': <String, dynamic>{'type': 'STRING'},
            },
            'required': [
              'label',
              'mst_scale',
              'hex',
              'confidence',
              'explanation',
              'recommendation',
            ],
          },
          'undertone': <String, dynamic>{
            'type': 'OBJECT',
            'properties': <String, dynamic>{
              'label': <String, dynamic>{
                'type': 'STRING',
                'enum': ['warm', 'cool', 'neutral'],
              },
              'confidence': <String, dynamic>{
                'type': 'STRING',
                'enum': ['low', 'medium', 'high'],
              },
              'explanation': <String, dynamic>{'type': 'STRING'},
              'quality_concern': <String, dynamic>{
                'type': 'ARRAY',
                'items': <String, dynamic>{'type': 'STRING'},
              },
              'recommendation': <String, dynamic>{'type': 'STRING'},
            },
            'required': [
              'label',
              'confidence',
              'explanation',
              'quality_concern',
              'recommendation',
            ],
          },
          'personal_color': <String, dynamic>{
            'type': 'OBJECT',
            'properties': <String, dynamic>{
              'season': <String, dynamic>{
                'type': 'STRING',
                'enum': ['Spring', 'Summer', 'Autumn', 'Winter'],
              },
              'confidence': <String, dynamic>{
                'type': 'STRING',
                'enum': ['low', 'medium', 'high'],
              },
              'value': <String, dynamic>{
                'type': 'STRING',
                'enum': ['light', 'medium', 'deep'],
              },
              'chroma': <String, dynamic>{
                'type': 'STRING',
                'enum': ['muted', 'medium', 'clear'],
              },
              'contrast': <String, dynamic>{
                'type': 'STRING',
                'enum': ['low', 'medium', 'high'],
              },
              'explanation': <String, dynamic>{'type': 'STRING'},
              'recommendation': <String, dynamic>{'type': 'STRING'},
            },
            'required': [
              'season',
              'confidence',
              'value',
              'chroma',
              'contrast',
              'explanation',
              'recommendation',
            ],
          },
        },
        'required': [
          'face_validation',
          'skin_tone',
          'undertone',
          'personal_color',
        ],
      };

  /// Mendeteksi MIME type gambar dari magic bytes (mendukung JPEG, PNG, WEBP).
  static String detectMimeType(Uint8List bytes) {
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return 'image/jpeg';
    }
    return 'image/jpeg';
  }

  /// Menganalisis byte gambar wajah secara langsung melalui Google Gemini Vision REST API
  /// dengan mekanisme automatic model fallback mengikuti `GeminiConfig.modelPriorityList`.
  ///
  /// Maksimal 1 percobaan per model (tanpa infinite retry loop).
  /// Melempar [AiAnalysisException] jika API key belum dikonfigurasi (`api_key_missing`),
  /// autentikasi gagal (`auth_error`), foto ditolak (`no_face`, `multi_face`, `quality_failed`),
  /// atau seluruh model pada daftar prioritas gagal.
  static Future<AnalysisResultModel> analyzeFaceBytes(
    Uint8List imageBytes, {
    String? analysisId,
    Duration requestTimeout = const Duration(seconds: 60),
    Duration? perModelTimeout,
    HttpClient Function()? httpClientFactory,
  }) async {
    if (imageBytes.isEmpty) {
      throw const AiAnalysisException(
        errorCode: 'invalid_image',
        message:
            'Foto wajah tidak ditemukan atau kosong. Silakan ambil foto ulang.',
      );
    }

    final apiKey = GeminiConfig.apiKey;
    if (apiKey.isEmpty) {
      throw const AiAnalysisException(
        errorCode: 'api_key_missing',
        message:
            'Layanan analisis belum dikonfigurasi (GEMINI_API_KEY belum tersedia). '
            'Jalankan aplikasi dengan --dart-define-from-file=.env.json.',
      );
    }

    final modelsToTry = GeminiConfig.modelPriorityList;
    final mimeType = detectMimeType(imageBytes);
    final base64Image = base64Encode(imageBytes);
    final lightingAssessment = await _evaluateLightingSafely(imageBytes);
    final userPrompt = _buildUserPrompt(lightingAssessment);
    final deadline = DateTime.now().add(requestTimeout);
    final attemptedModels = <String>[];
    AiAnalysisException? lastFallbackError;

    for (int modelIdx = 0; modelIdx < modelsToTry.length; modelIdx++) {
      final activeModel = modelsToTry[modelIdx];
      final remaining = deadline.difference(DateTime.now());
      if (remaining <= Duration.zero) {
        throw lastFallbackError ??
            AiAnalysisException(
              errorCode: 'timeout',
              message:
                  'Layanan analisis AI tidak merespons dalam batas waktu (${requestTimeout.inSeconds} detik). Periksa koneksi internet dan coba lagi.',
            );
      }

      final modelTimeoutCap = perModelTimeout ??
          (modelIdx == 0
              ? defaultPrimaryModelTimeout
              : defaultPerModelTimeout);
      final effectiveTimeout =
          remaining < modelTimeoutCap ? remaining : modelTimeoutCap;
      attemptedModels.add(activeModel);

      try {
        return await _callGenerateContent(
          apiKey: apiKey,
          model: activeModel,
          mimeType: mimeType,
          base64Image: base64Image,
          userPrompt: userPrompt,
          analysisId: analysisId,
          requestTimeout: effectiveTimeout,
          usedFallback: modelIdx > 0,
          attemptedModels: List<String>.from(attemptedModels),
          httpClientFactory: httpClientFactory,
        );
      } on AiAnalysisException catch (e) {
        final bool shouldFallback =
            _fallbackEligibleErrorCodes.contains(e.errorCode);
        final bool hasNextModel = modelIdx + 1 < modelsToTry.length;

        if (!shouldFallback) {
          rethrow;
        }

        lastFallbackError = e;
        if (hasNextModel) {
          debugPrint(
            '[GeminiFaceAnalysis] Model "$activeModel" gagal (${e.errorCode}'
            '${e.statusCode != null ? ', HTTP ${e.statusCode}' : ''}); '
            'beralih ke model cadangan "${modelsToTry[modelIdx + 1]}" '
            '(${modelIdx + 2}/${modelsToTry.length}).',
          );
          continue;
        }

        debugPrint(
          '[GeminiFaceAnalysis] Seluruh ${modelsToTry.length} model gagal '
          '(terakhir "$activeModel": ${e.errorCode}'
          '${e.statusCode != null ? ', HTTP ${e.statusCode}' : ''}).',
        );
        rethrow;
      }
    }

    throw lastFallbackError ??
        const AiAnalysisException(
          errorCode: 'service_unavailable',
          message:
              'Layanan analisis AI sedang sibuk. Silakan coba lagi beberapa saat lagi.',
        );
  }

  static Future<LightingAssessment?> _evaluateLightingSafely(
    Uint8List imageBytes,
  ) async {
    try {
      if (lightingEvaluatorOverride != null) {
        return await lightingEvaluatorOverride!(imageBytes);
      }
      return await LightingQualityHelper.evaluateImageBytes(imageBytes);
    } catch (_) {
      return null;
    }
  }

  static String _buildUserPrompt(LightingAssessment? lighting) {
    const basePrompt =
        'Analisis foto wajah berikut untuk validasi kualitas foto, Skin Tone, Undertone, dan Personal Color sesuai instruksi sistem. Kembalikan hanya JSON valid sesuai skema.';
    if (lighting == null) return basePrompt;
    return '$basePrompt '
        'Referensi pengukuran piksel wajah: '
        'meanLuma=${lighting.meanLuma.toStringAsFixed(1)}, '
        'CIE-Lab a*=${lighting.labA.toStringAsFixed(1)} (merah-hijau), '
        'CIE-Lab b*=${lighting.labB.toStringAsFixed(1)} (kuning-biru), '
        'selisih cahaya kiri-kanan=${lighting.leftRightLumaDiff.toStringAsFixed(1)}.';
  }

  static Map<String, dynamic>? _buildThinkingConfig(String model) {
    final lower = model.trim().toLowerCase();
    final isLite = lower.contains('flash-lite') || lower.contains('-lite');
    if (lower.startsWith('gemini-3')) {
      if (isLite) return null;
      return <String, dynamic>{'thinkingLevel': 'LOW'};
    }
    if (lower.startsWith('gemini-2.5')) {
      return <String, dynamic>{'thinkingBudget': isLite ? 0 : 128};
    }
    return null;
  }

  static Future<AnalysisResultModel> _callGenerateContent({
    required String apiKey,
    required String model,
    required String mimeType,
    required String base64Image,
    required String userPrompt,
    required String? analysisId,
    required Duration requestTimeout,
    required bool usedFallback,
    required List<String> attemptedModels,
    required HttpClient Function()? httpClientFactory,
  }) async {
    final thinkingConfig = _buildThinkingConfig(model);
    final generationConfig = <String, dynamic>{
      'temperature': 0.0,
      'seed': 42,
      'responseMimeType': 'application/json',
      'responseSchema': responseSchema,
      if (thinkingConfig != null) 'thinkingConfig': thinkingConfig,
    };

    final requestPayload = <String, dynamic>{
      'systemInstruction': <String, dynamic>{
        'parts': <Map<String, dynamic>>[
          <String, dynamic>{'text': systemInstruction},
        ],
      },
      'contents': <Map<String, dynamic>>[
        <String, dynamic>{
          'role': 'user',
          'parts': <Map<String, dynamic>>[
            <String, dynamic>{'text': userPrompt},
            <String, dynamic>{
              'inline_data': <String, dynamic>{
                'mime_type': mimeType,
                'data': base64Image,
              },
            },
          ],
        },
      ],
      'generationConfig': generationConfig,
    };

    final uri = Uri.parse('$_apiBaseUrl/$model:generateContent');
    final encodedBody = utf8.encode(jsonEncode(requestPayload));
    final factory = httpClientFactory ?? httpClientFactoryOverride;
    final client = factory != null ? factory() : HttpClient();
    client.connectionTimeout = requestTimeout < const Duration(seconds: 15)
        ? requestTimeout
        : const Duration(seconds: 15);

    try {
      final req = await client.postUrl(uri).timeout(requestTimeout);
      req.headers.set('x-goog-api-key', apiKey);
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      req.contentLength = encodedBody.length;
      req.add(encodedBody);

      final res = await req.close().timeout(requestTimeout);
      final rawBody =
          await res.transform(utf8.decoder).join().timeout(requestTimeout);

      if (res.statusCode == 401 || res.statusCode == 403) {
        debugPrint(
          '[GeminiFaceAnalysis] Autentikasi ditolak (HTTP ${res.statusCode}) pada model="$model".',
        );
        throw AiAnalysisException(
          errorCode: 'auth_error',
          message:
              'Akses ke layanan analisis AI ditolak. Periksa konfigurasi API key dan coba lagi.',
          statusCode: res.statusCode,
        );
      }

      if (res.statusCode == 404) {
        debugPrint(
          '[GeminiFaceAnalysis] Model tidak ditemukan (HTTP 404) pada model="$model".',
        );
        throw const AiAnalysisException(
          errorCode: 'model_not_found',
          message:
              'Model layanan analisis AI tidak tersedia saat ini. Silakan coba lagi beberapa saat lagi.',
          statusCode: 404,
        );
      }

      if (res.statusCode == 429) {
        debugPrint(
          '[GeminiFaceAnalysis] Batas kuota/rate limit tercapai (HTTP 429) pada model="$model".',
        );
        throw const AiAnalysisException(
          errorCode: 'rate_limited',
          message:
              'Layanan analisis sedang menerima terlalu banyak permintaan. Tunggu beberapa saat lalu coba lagi.',
          statusCode: 429,
        );
      }

      if (_fallbackServerStatusCodes.contains(res.statusCode)) {
        debugPrint(
          '[GeminiFaceAnalysis] Gangguan server (HTTP ${res.statusCode}) pada model="$model".',
        );
        throw AiAnalysisException(
          errorCode: 'service_unavailable',
          message:
              'Layanan analisis AI sedang mengalami gangguan (HTTP ${res.statusCode}). Silakan coba lagi beberapa saat lagi.',
          statusCode: res.statusCode,
        );
      }

      if (res.statusCode < 200 || res.statusCode >= 300) {
        String apiErrDetail = '';
        try {
          final errJson = jsonDecode(rawBody);
          if (errJson is Map && errJson['error'] is Map) {
            apiErrDetail =
                (errJson['error']['message'] ?? '').toString().trim();
          }
        } catch (_) {}
        debugPrint(
          '[GeminiFaceAnalysis] HTTP ${res.statusCode} pada model="$model"'
          '${apiErrDetail.isNotEmpty ? ' | $apiErrDetail' : ''}',
        );
        throw AiAnalysisException(
          errorCode: 'gemini_unavailable',
          message:
              'Layanan analisis AI sedang mengalami gangguan (HTTP ${res.statusCode}). Silakan coba lagi beberapa saat lagi.',
          statusCode: res.statusCode,
        );
      }

      final parsedGeminiJson = _extractStructuredJsonFromEnvelope(rawBody);
      return parseAndValidateGeminiResponse(
        parsedGeminiJson,
        model: model,
        analysisId: analysisId,
        usedFallback: usedFallback,
        attemptedModels: attemptedModels,
      );
    } on AiAnalysisException {
      rethrow;
    } on TimeoutException {
      throw AiAnalysisException(
        errorCode: 'timeout',
        message:
            'Layanan analisis AI tidak merespons dalam batas waktu (${requestTimeout.inSeconds} detik). Periksa koneksi internet dan coba lagi.',
      );
    } on SocketException {
      throw const AiAnalysisException(
        errorCode: 'network_error',
        message:
            'Tidak dapat terhubung ke layanan analisis AI. Periksa koneksi internet kamu lalu coba lagi.',
      );
    } on HandshakeException {
      throw const AiAnalysisException(
        errorCode: 'network_error',
        message:
            'Koneksi aman ke layanan analisis AI gagal. Periksa koneksi internet kamu lalu coba lagi.',
      );
    } on HttpException {
      throw const AiAnalysisException(
        errorCode: 'network_error',
        message:
            'Terjadi gangguan jaringan saat menghubungi layanan analisis AI. Silakan coba lagi.',
      );
    } catch (_) {
      throw const AiAnalysisException(
        errorCode: 'gemini_unavailable',
        message:
            'Terjadi kendala saat memproses respons analisis AI. Silakan coba lagi.',
      );
    } finally {
      client.close(force: true);
    }
  }

  /// Mengekstrak objek JSON terstruktur dari envelope respons REST Gemini `generateContent`.
  static Map<String, dynamic> _extractStructuredJsonFromEnvelope(
    String rawBody,
  ) {
    if (rawBody.trim().isEmpty) {
      throw const AiAnalysisException(
        errorCode: 'invalid_response',
        message: 'Respons layanan analisis kosong. Silakan coba lagi.',
        statusCode: 200,
      );
    }

    dynamic envelope;
    try {
      envelope = jsonDecode(rawBody);
    } catch (_) {
      throw const AiAnalysisException(
        errorCode: 'invalid_response',
        message: 'Format respons layanan analisis tidak valid. Silakan coba lagi.',
        statusCode: 200,
      );
    }

    if (envelope is! Map) {
      throw const AiAnalysisException(
        errorCode: 'invalid_response',
        message: 'Struktur respons layanan analisis tidak valid.',
        statusCode: 200,
      );
    }

    final candidates = envelope['candidates'];
    if (candidates is! List || candidates.isEmpty) {
      throw const AiAnalysisException(
        errorCode: 'invalid_response',
        message:
            'Layanan analisis tidak mengembalikan hasil untuk foto ini. Silakan ambil foto ulang dengan pencahayaan jelas.',
        statusCode: 200,
      );
    }

    final firstCandidate = candidates.first;
    if (firstCandidate is! Map) {
      throw const AiAnalysisException(
        errorCode: 'invalid_response',
        message: 'Format kandidat respons analisis tidak valid.',
        statusCode: 200,
      );
    }

    final content = firstCandidate['content'];
    if (content is! Map) {
      throw const AiAnalysisException(
        errorCode: 'invalid_response',
        message: 'Konten respons analisis tidak ditemukan.',
        statusCode: 200,
      );
    }

    final parts = content['parts'];
    if (parts is! List || parts.isEmpty) {
      throw const AiAnalysisException(
        errorCode: 'invalid_response',
        message: 'Bagian teks respons analisis tidak ditemukan.',
        statusCode: 200,
      );
    }

    final textBuffer = StringBuffer();
    for (final part in parts) {
      if (part is Map && part['text'] is String) {
        textBuffer.write(part['text'] as String);
      }
    }

    final cleanedText = _stripMarkdownCodeFence(textBuffer.toString().trim());
    if (cleanedText.isEmpty) {
      throw const AiAnalysisException(
        errorCode: 'invalid_response',
        message: 'Teks JSON hasil analisis kosong. Silakan coba lagi.',
        statusCode: 200,
      );
    }

    dynamic structured;
    try {
      structured = jsonDecode(cleanedText);
    } catch (_) {
      throw const AiAnalysisException(
        errorCode: 'invalid_response',
        message: 'Hasil JSON dari layanan analisis tidak valid. Silakan coba lagi.',
        statusCode: 200,
      );
    }

    if (structured is! Map) {
      throw const AiAnalysisException(
        errorCode: 'invalid_response',
        message: 'Hasil analisis bukan objek JSON yang valid.',
        statusCode: 200,
      );
    }

    return Map<String, dynamic>.from(structured);
  }

  static String _stripMarkdownCodeFence(String raw) {
    var text = raw.trim();
    if (text.startsWith('```')) {
      final firstNewline = text.indexOf('\n');
      if (firstNewline != -1) {
        text = text.substring(firstNewline + 1);
      }
      if (text.endsWith('```')) {
        text = text.substring(0, text.length - 3);
      }
    }
    return text.trim();
  }

  /// Validasi ketat struktur JSON & seluruh enum Gemini, lalu memetakan ke [AnalysisResultModel].
  @visibleForTesting
  static AnalysisResultModel parseAndValidateGeminiResponse(
    Map<String, dynamic> data, {
    required String model,
    String? analysisId,
    bool usedFallback = false,
    List<String>? attemptedModels,
  }) {
    final faceValRaw = data['face_validation'];
    final skinToneRaw = data['skin_tone'];
    final undertoneRaw = data['undertone'];
    final personalColorRaw = data['personal_color'];

    if (faceValRaw is! Map ||
        skinToneRaw is! Map ||
        undertoneRaw is! Map ||
        personalColorRaw is! Map) {
      throw const AiAnalysisException(
        errorCode: 'invalid_response',
        message: 'Respons analisis tidak lengkap. Silakan coba lagi.',
        statusCode: 200,
      );
    }

    final faceVal = Map<String, dynamic>.from(faceValRaw);
    final skinTone = Map<String, dynamic>.from(skinToneRaw);
    final undertone = Map<String, dynamic>.from(undertoneRaw);
    final personalColor = Map<String, dynamic>.from(personalColorRaw);

    // 1. Validasi face_validation
    final faceCountRaw = faceVal['face_count'];
    final isUsableRaw = faceVal['is_usable'];
    final rejectReasonRaw = faceVal['reject_reason']?.toString().trim().toLowerCase();

    if (faceCountRaw is! int ||
        faceCountRaw < 0 ||
        isUsableRaw is! bool ||
        rejectReasonRaw == null ||
        !_validRejectReasons.contains(rejectReasonRaw)) {
      throw const AiAnalysisException(
        errorCode: 'invalid_response',
        message: 'Data validasi wajah pada respons analisis tidak valid.',
        statusCode: 200,
      );
    }

    final qualityWarnings = _parseStringList(faceVal['quality_warnings']);

    if (faceCountRaw == 0 || rejectReasonRaw == 'no_face') {
      throw AiAnalysisException(
        errorCode: 'no_face',
        message:
            'Wajah tidak terdeteksi pada foto. Pastikan wajah menghadap kamera dengan pencahayaan cukup.',
        statusCode: 422,
        qualityWarnings: qualityWarnings,
      );
    }

    if (faceCountRaw > 1 || rejectReasonRaw == 'multi_face') {
      throw AiAnalysisException(
        errorCode: 'multi_face',
        message:
            'Terdeteksi lebih dari satu wajah. Gunakan foto dengan hanya satu wajah saja.',
        statusCode: 422,
        qualityWarnings: qualityWarnings,
      );
    }

    if (!isUsableRaw || rejectReasonRaw == 'quality_failed') {
      throw AiAnalysisException(
        errorCode: 'quality_failed',
        message: qualityWarnings.isNotEmpty
            ? 'Kualitas foto belum memenuhi syarat untuk dianalisis. Silakan ambil foto ulang dengan pencahayaan merata dan wajah terlihat jelas.'
            : 'Kualitas foto belum memenuhi syarat (terlalu buram, gelap, terlalu terang, atau warna pencahayaan terlalu ekstrem). Silakan ambil foto ulang di tempat terang.',
        statusCode: 422,
        qualityWarnings: qualityWarnings,
      );
    }

    // 2. Validasi ketat skin_tone & mst_scale (1..10)
    final rawSkinLabelKey =
        skinTone['label']?.toString().trim().toLowerCase() ?? '';
    final normalizedSkinLabel = _validSkinToneLabels[rawSkinLabelKey];
    final skinConfidence =
        skinTone['confidence']?.toString().trim().toLowerCase() ?? '';
    final mstScaleRaw = skinTone['mst_scale'];
    if (normalizedSkinLabel == null ||
        !_validConfidences.contains(skinConfidence) ||
        mstScaleRaw is! int ||
        mstScaleRaw < 1 ||
        mstScaleRaw > 10) {
      throw const AiAnalysisException(
        errorCode: 'invalid_response',
        message: 'Nilai Skin Tone atau mst_scale pada respons analisis tidak valid.',
        statusCode: 200,
      );
    }

    final mstMapped = mapMstScale(mstScaleRaw);
    final resolvedSkinLabel = mstMapped.category;
    final resolvedSkinSubLabel = mstMapped.subLabel;

    final rawSkinHex = skinTone['hex']?.toString().trim() ?? '';
    final validSkinHex = _hexColorRegex.hasMatch(rawSkinHex)
        ? (rawSkinHex.startsWith('#')
            ? rawSkinHex.toUpperCase()
            : '#${rawSkinHex.toUpperCase()}')
        : null;
    if (validSkinHex == null) {
      throw const AiAnalysisException(
        errorCode: 'invalid_response',
        message: 'Kode warna kulit (hex) pada respons analisis tidak valid.',
        statusCode: 200,
      );
    }

    // 3. Validasi ketat undertone
    final rawUtLabel =
        undertone['label']?.toString().trim().toLowerCase() ?? '';
    final utConfidence =
        undertone['confidence']?.toString().trim().toLowerCase() ?? '';
    if (!_validUndertoneLabels.contains(rawUtLabel) ||
        !_validConfidences.contains(utConfidence)) {
      throw const AiAnalysisException(
        errorCode: 'invalid_response',
        message: 'Nilai Undertone pada respons analisis tidak valid.',
        statusCode: 200,
      );
    }
    final utExplanation = undertone['explanation']?.toString().trim() ?? '';
    final utRecommendation =
        undertone['recommendation']?.toString().trim() ?? '';
    final utQualityConcerns = _parseStringList(undertone['quality_concern']);

    // 4. Validasi ketat personal_color
    final rawPcSeasonKey =
        personalColor['season']?.toString().trim().toLowerCase() ?? '';
    final normalizedPcSeason = _validPersonalColorSeasons[rawPcSeasonKey];
    final pcConfidence =
        personalColor['confidence']?.toString().trim().toLowerCase() ?? '';
    final pcValue =
        personalColor['value']?.toString().trim().toLowerCase() ?? '';
    final pcChroma =
        personalColor['chroma']?.toString().trim().toLowerCase() ?? '';
    final pcContrast =
        personalColor['contrast']?.toString().trim().toLowerCase() ?? '';

    if (normalizedPcSeason == null ||
        !_validConfidences.contains(pcConfidence) ||
        !_validValues.contains(pcValue) ||
        !_validChromas.contains(pcChroma) ||
        !_validContrasts.contains(pcContrast)) {
      throw const AiAnalysisException(
        errorCode: 'invalid_response',
        message: 'Nilai Personal Color pada respons analisis tidak valid.',
        statusCode: 200,
      );
    }
    final alignedPcSeason = alignSeasonWithUndertone(
      undertone: rawUtLabel,
      season: normalizedPcSeason,
      value: pcValue,
      chroma: pcChroma,
      contrast: pcContrast,
    );
    final pcExplanation = personalColor['explanation']?.toString().trim() ?? '';
    final pcRecommendation =
        personalColor['recommendation']?.toString().trim() ?? '';

    // 5. Petakan ke payload kompatibel `AnalysisResultModel.fromAnalyzeApiJson`
    final normalizedPayload = <String, dynamic>{
      'success': true,
      'status': 'completed',
      'quality_status': qualityWarnings.isEmpty ? 'pass' : 'pass_with_warnings',
      'quality_warnings': qualityWarnings,
      'model_status': 'gemini:$model',
      'skin_tone': <String, dynamic>{
        'status': 'completed',
        'label': resolvedSkinLabel,
        'sub_label': resolvedSkinSubLabel,
        'mst_scale': mstScaleRaw,
        'hex': validSkinHex,
        'confidence': null,
        'confidence_level': skinConfidence,
        'explanation': skinTone['explanation']?.toString().trim() ?? '',
        'recommendation': skinTone['recommendation']?.toString().trim() ?? '',
      },
      'undertone': <String, dynamic>{
        'status': 'completed',
        'label': rawUtLabel,
        'confidence': utConfidence,
        'explanation': utExplanation,
        'recommendation': utRecommendation,
        'quality_concern': utQualityConcerns,
      },
      'personal_color': <String, dynamic>{
        'status': 'completed',
        'label': alignedPcSeason,
        'confidence': null,
        'confidence_level': pcConfidence,
        'explanation': pcExplanation,
        'recommendation': pcRecommendation,
      },
      'metrics': <String, dynamic>{
        'mst_scale': mstScaleRaw,
        'skin_tone_sub_label': resolvedSkinSubLabel,
        'value': pcValue,
        'chroma': pcChroma,
        'contrast': pcContrast,
        'provider': 'gemini',
        'model': model,
        'used_fallback': usedFallback,
        'attempted_models': attemptedModels ?? <String>[model],
      },
    };

    return AnalysisResultModel.fromAnalyzeApiJson(normalizedPayload)
        .copyWith(analysisId: analysisId);
  }

  /// Penjaga konsistensi deterministik antara `undertone` dan `personal_color.season`.
  static String alignSeasonWithUndertone({
    required String undertone,
    required String season,
    required String value,
    required String chroma,
    required String contrast,
  }) {
    final ut = undertone.trim().toLowerCase();
    if (ut == 'warm') {
      if (season == 'Summer') {
        return (chroma == 'clear' || value == 'light') ? 'Spring' : 'Autumn';
      }
      if (season == 'Winter') {
        return (chroma == 'clear' && value != 'deep') ? 'Spring' : 'Autumn';
      }
      return season;
    }
    if (ut == 'cool') {
      if (season == 'Spring') {
        return (contrast == 'high' || chroma == 'clear') ? 'Winter' : 'Summer';
      }
      if (season == 'Autumn') {
        return (value == 'deep' || contrast == 'high') ? 'Winter' : 'Summer';
      }
      return season;
    }
    return season;
  }

  /// Pemetaan deterministik skala Monk Skin Tone (`mst_scale` 1–10)
  /// ke kategori utama (`Light` / `Medium` / `Deep`) dan sub-label rinci.
  static ({String category, String subLabel}) mapMstScale(int mstScale) {
    switch (mstScale) {
      case 1:
        return (category: 'Light', subLabel: 'Fair');
      case 2:
        return (category: 'Light', subLabel: 'Fair to Light');
      case 3:
        return (category: 'Light', subLabel: 'Light');
      case 4:
        return (category: 'Medium', subLabel: 'Light to Medium');
      case 5:
        return (category: 'Medium', subLabel: 'Medium');
      case 6:
        return (category: 'Medium', subLabel: 'Medium to Deep');
      case 7:
      case 8:
        return (category: 'Deep', subLabel: 'Deep');
      case 9:
      case 10:
        return (category: 'Deep', subLabel: 'Rich Deep');
      default:
        throw RangeError.range(mstScale, 1, 10, 'mstScale');
    }
  }

  static List<String> _parseStringList(dynamic raw) {
    if (raw is! List) return const <String>[];
    return raw
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }
}
