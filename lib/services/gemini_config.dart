import 'package:flutter/foundation.dart';

/// Konfigurasi Google Gemini Vision API berbasis compile-time environment (`--dart-define`).
///
/// Tidak menyimpan API key secara hardcoded di source code dan tidak pernah melakukan log `apiKey`.
/// Jalankan aplikasi dengan:
/// `flutter run --dart-define=GEMINI_API_KEY=<api_key> --dart-define=GEMINI_MODEL=gemini-3.8-flash --dart-define=GEMINI_FALLBACK_MODELS=gemini-3.6-flash,gemini-3.5-flash-lite,gemini-flash-lite-latest`
/// atau `--dart-define-from-file=.env.json`.
class GeminiConfig {
  static const String defaultModel = 'gemini-3.8-flash';
  static const String defaultFallbackModels =
      'gemini-3.6-flash,gemini-3.5-flash-lite,gemini-flash-lite-latest';

  static const String _envApiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: '',
  );
  static const String _envModel = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: defaultModel,
  );
  static const String _envFallbackModels = String.fromEnvironment(
    'GEMINI_FALLBACK_MODELS',
    defaultValue: defaultFallbackModels,
  );

  static String? _testApiKeyOverride;
  static String? _testModelOverride;
  static String? _testFallbackModelsOverride;

  static String get apiKey => (_testApiKeyOverride ?? _envApiKey).trim();

  static String get model {
    final resolved = (_testModelOverride ?? _envModel).trim();
    return resolved.isNotEmpty ? resolved : defaultModel;
  }

  /// Daftar model cadangan yang dipisahkan koma dari `GEMINI_FALLBACK_MODELS`.
  static List<String> get fallbackModels {
    final raw = (_testFallbackModelsOverride ?? _envFallbackModels).trim();
    if (raw.isEmpty) return const <String>[];
    final seen = <String>{};
    final result = <String>[];
    for (final part in raw.split(',')) {
      final candidate = part.trim();
      if (candidate.isNotEmpty && seen.add(candidate)) {
        result.add(candidate);
      }
    }
    return result;
  }

  /// Daftar model prioritas berurutan: `GEMINI_MODEL` diikuti `GEMINI_FALLBACK_MODELS`,
  /// tanpa entri kosong maupun duplikat sambil mempertahankan urutan.
  static List<String> get modelPriorityList {
    final seen = <String>{};
    final result = <String>[];
    final primary = model;
    if (primary.isNotEmpty && seen.add(primary)) {
      result.add(primary);
    }
    for (final fb in fallbackModels) {
      if (fb.isNotEmpty && seen.add(fb)) {
        result.add(fb);
      }
    }
    return result;
  }

  static bool get isConfigured => apiKey.isNotEmpty;

  @visibleForTesting
  static void setTestOverrides({
    String? apiKey,
    String? model,
    String? fallbackModels,
  }) {
    _testApiKeyOverride = apiKey;
    _testModelOverride = model;
    _testFallbackModelsOverride = fallbackModels;
  }

  @visibleForTesting
  static void resetTestOverrides() {
    _testApiKeyOverride = null;
    _testModelOverride = null;
    _testFallbackModelsOverride = null;
  }
}
