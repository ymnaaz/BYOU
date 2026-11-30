import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Konfigurasi Supabase Cloud berbasis compile-time environment (`--dart-define`).
///
/// Tidak menyimpan kredensial/API key secara hardcoded di source code.
/// Jalankan aplikasi dengan:
/// `flutter run --dart-define=SUPABASE_URL=https://<project>.supabase.co --dart-define=SUPABASE_ANON_KEY=<anon_key>`
/// atau `--dart-define-from-file=.env.json`.
class SupabaseConfig {
  static const String _envUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );
  static const String _envAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );
  static const String _envRedirectUrl = String.fromEnvironment(
    'SUPABASE_REDIRECT_URL',
    defaultValue: 'io.cocokin.app://reset-callback',
  );

  static String? _testUrlOverride;
  static String? _testAnonKeyOverride;
  static bool _initialized = false;
  static String? _lastInitError;

  static String get url => (_testUrlOverride ?? _envUrl).trim();
  static String get anonKey => (_testAnonKeyOverride ?? _envAnonKey).trim();
  static String get redirectUrl => _envRedirectUrl.trim().isNotEmpty
      ? _envRedirectUrl.trim()
      : 'io.cocokin.app://reset-callback';

  static bool get isConfigured => url.isNotEmpty && anonKey.isNotEmpty;
  static bool get isInitialized => _initialized;
  static String? get lastInitError => _lastInitError;

  static String get restBaseUrl => isConfigured ? '$url/rest/v1' : '';

  /// Menginisialisasi `Supabase.initialize` jika `SUPABASE_URL` dan `SUPABASE_ANON_KEY`
  /// sudah diberikan via `--dart-define`. Aman dipanggil berulang kali maupun di widget test.
  static Future<bool> initializeIfConfigured() async {
    if (_initialized) return true;
    if (!isConfigured) {
      _lastInitError =
          'SUPABASE_URL atau SUPABASE_ANON_KEY kosong (jalankan dengan --dart-define-from-file=.env.json).';
      debugPrint('[SupabaseConfig] $_lastInitError');
      return false;
    }
    try {
      _lastInitError = null;
      await Supabase.initialize(
        url: url,
        publishableKey: anonKey,
        authOptions: const FlutterAuthClientOptions(
          authFlowType: AuthFlowType.pkce,
        ),
      );
      _initialized = true;
      debugPrint(
        '[SupabaseConfig] Supabase berhasil diinisialisasi (clientOrNull != null).',
      );
      return true;
    } catch (e, st) {
      _lastInitError = '${e.runtimeType}: $e';
      debugPrint('[SupabaseConfig] Supabase.initialize gagal: $_lastInitError\n$st');
      return false;
    }
  }

  /// Mengembalikan `SupabaseClient` aktif bila sudah terinisialisasi, atau `null`
  /// saat berjalan tanpa konfigurasi Supabase (misalnya di widget test).
  static SupabaseClient? get clientOrNull {
    if (!_initialized) return null;
    try {
      return Supabase.instance.client;
    } catch (e) {
      _lastInitError ??= '${e.runtimeType}: $e';
      return null;
    }
  }

  @visibleForTesting
  static void setTestOverrides({String? url, String? anonKey}) {
    _testUrlOverride = url;
    _testAnonKeyOverride = anonKey;
  }

  @visibleForTesting
  static void resetTestOverrides() {
    _testUrlOverride = null;
    _testAnonKeyOverride = null;
    _lastInitError = null;
  }
}
