import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/product_model.dart';
import '../halaman/rekomendasi_page.dart';
import 'analysis_history_store.dart';
import 'midtrans_payment_config.dart';
import 'supabase_config.dart';

/// Hasil upload foto ke bucket privat Supabase Storage.
/// Menyimpan `storagePath` permanen (untuk DB) dan `signedUrl` sementara (untuk tampilan UI).
class UploadedPhotoResult {
  final String storagePath;
  final String? signedUrl;

  const UploadedPhotoResult({
    required this.storagePath,
    this.signedUrl,
  });
}

/// Service penghubung aplikasi Flutter dengan:
/// 1. Supabase Cloud SDK (Auth, PostgreSQL, Storage Privat, Edge Functions) via `--dart-define`
/// 2. Python AI Service (`http://<serverHost>:8000/predict`) untuk deteksi Skin Tone & Undertone
/// 3. Local Dart Backend (`http://<serverHost>:5000/api`) sebagai fallback transisi hingga Fase 10
class ApiService {
  /// Host server laptop/PC. Default: `localhost` (atau gunakan IP Wi-Fi laptop seperti `192.168.1.x` saat jalan di HP fisik via Wi-Fi).
  static String serverHost = 'localhost';

  static String get localBackendUrl => 'http://$serverHost:5000/api';
  static String get localAiUrl => 'http://$serverHost:8000/predict';

  static void setServerHost(String host) {
    final cleaned = host
        .trim()
        .replaceAll('http://', '')
        .replaceAll('https://', '')
        .split(':')
        .first
        .trim();
    if (cleaned.isNotEmpty) {
      serverHost = cleaned;
    }
  }

  static String get supabaseUrl => SupabaseConfig.url;
  static String get supabaseAnonKey => SupabaseConfig.anonKey;
  static String get restBaseUrl => SupabaseConfig.restBaseUrl;

  static String? _lastHistoryError;
  static String? get lastHistoryError => _lastHistoryError;

  /// Bernilai `true` apabila Supabase SDK aktif dan terdapat pengguna yang sedang login.
  static bool get isSupabaseAuthenticated =>
      SupabaseConfig.clientOrNull?.auth.currentUser != null;

  static final RegExp _uuidRegex = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  /// Mengecek apakah [value] adalah UUID standar (digunakan untuk FK `products.id` & `shades.id`).
  static bool isValidUuid(String value) => _uuidRegex.hasMatch(value.trim());

  /// Memastikan path objek Storage valid dan diawali folder `{userId}/` milik user yang login
  /// (menolak path lokal seperti `C:\...` atau `/data/user/...` maupun folder milik user lain).
  static bool isValidUserStoragePath(String? path, String userId) {
    if (path == null) return false;
    final clean = path.trim();
    final uid = userId.trim().toLowerCase();
    if (clean.isEmpty || uid.isEmpty) return false;
    if (clean.contains(r'\') ||
        clean.contains(':') ||
        clean.contains('..') ||
        clean.startsWith('/')) {
      return false;
    }
    return clean.toLowerCase().startsWith('$uid/');
  }

  /// Mendeteksi MIME type dan ekstensi gambar dari magic bytes (mendukung JPEG, PNG, WEBP).
  static ({String contentType, String extension}) _detectImageMimeAndExt(
    Uint8List bytes,
  ) {
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return (contentType: 'image/png', extension: 'png');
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
      return (contentType: 'image/webp', extension: 'webp');
    }
    return (contentType: 'image/jpeg', extension: 'jpg');
  }

  /// Membangun path objek privat pada bucket `analysis-images`: `{userId}/{analysisId}.{ext}`.
  static String buildAnalysisPhotoPath({
    required String userId,
    required String analysisId,
    String extension = 'jpg',
  }) {
    final safeAnalysis = AnalysisHistoryStore.sanitizePathSegment(analysisId);
    final cleanExt = extension.trim().toLowerCase().replaceAll('.', '');
    final resolvedExt =
        (cleanExt == 'png' || cleanExt == 'webp' || cleanExt == 'jpg')
            ? cleanExt
            : 'jpg';
    return '${userId.trim().toLowerCase()}/$safeAnalysis.$resolvedExt';
  }

  /// Membangun path objek privat pada bucket `profile-photos`: `{userId}/avatar.jpg`.
  static String buildProfilePhotoPath({required String userId}) {
    return '${userId.trim().toLowerCase()}/avatar.jpg';
  }

  /// Pemetaan pesan error Supabase Auth ke Bahasa Indonesia yang ramah pengguna.
  static String mapAuthErrorMessage(String rawMessage) {
    final lower = rawMessage.toLowerCase();
    if (lower.contains('invalid login credentials') ||
        lower.contains('invalid_credentials')) {
      return 'Email atau password yang kamu masukkan salah. Silakan periksa kembali.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Email belum dikonfirmasi. Silakan cek kotak masuk email kamu terlebih dahulu.';
    }
    if (lower.contains('user already registered') ||
        lower.contains('already been registered')) {
      return 'Email sudah terdaftar. Silakan gunakan email lain.';
    }
    if (lower.contains('password should be at least') ||
        lower.contains('weak_password')) {
      return 'Password minimal 8 karakter.';
    }
    if (lower.contains('rate limit') || lower.contains('too many requests')) {
      return 'Terlalu banyak percobaan. Silakan tunggu beberapa saat lalu coba lagi.';
    }
    if (lower.contains('invalid email') || lower.contains('unable to validate email')) {
      return 'Format email tidak valid (contoh: nama@gmail.com).';
    }
    if (lower.contains('same_password') ||
        lower.contains('different from the old password')) {
      return 'Password baru tidak boleh sama dengan password lama.';
    }
    return rawMessage.trim().isNotEmpty
        ? rawMessage.trim()
        : 'Gagal memproses autentikasi. Silakan coba lagi.';
  }

  /// Mengambil profil pengguna yang sedang login dari Supabase Auth + tabel `profiles`.
  static Future<Map<String, dynamic>?> getCurrentSupabaseUserProfile() async {
    final client = SupabaseConfig.clientOrNull;
    if (client == null) return null;
    final user = client.auth.currentUser;
    if (user == null) return null;

    final fallbackEmail = (user.email ?? '').trim().toLowerCase();
    final metadataName =
        (user.userMetadata?['full_name'] as String? ?? '').trim();
    final fallbackName = metadataName.isNotEmpty
        ? metadataName
        : (fallbackEmail.isNotEmpty ? fallbackEmail.split('@').first : 'Pengguna');

    try {
      final profile = await client
          .from('profiles')
          .select('id, full_name, email, role, is_premium, avatar_path')
          .eq('id', user.id)
          .maybeSingle();

      if (profile != null) {
        final profileName = (profile['full_name'] as String? ?? '').trim();
        final profileEmail =
            (profile['email'] as String? ?? fallbackEmail).trim().toLowerCase();
        return {
          'id': user.id,
          'name': profileName.isNotEmpty ? profileName : fallbackName,
          'email': profileEmail,
          'role': profile['role'] as String? ?? 'user',
          'isPremium': profile['is_premium'] == true,
          'avatarPath': profile['avatar_path'] as String?,
        };
      }
    } catch (_) {}

    return {
      'id': user.id,
      'name': fallbackName,
      'email': fallbackEmail,
      'role': 'user',
      'isPremium': false,
      'avatarPath': null,
    };
  }

  /// Logout dari Supabase Auth (aman dipanggil walau Supabase belum dikonfigurasi).
  static Future<void> logoutUser() async {
    final client = SupabaseConfig.clientOrNull;
    if (client == null) return;
    try {
      await client.auth.signOut();
    } catch (_) {}
  }

  /// 1. Login Pengguna (Supabase Auth utama; fallback Local Dart Backend hanya jika Supabase belum dikonfigurasi)
  static Future<Map<String, dynamic>> loginUser({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();

    // A. Supabase Auth (Utama)
    final client = SupabaseConfig.clientOrNull;
    if (client != null) {
      try {
        final authRes = await client.auth.signInWithPassword(
          email: cleanEmail,
          password: password,
        );
        if (authRes.user == null) {
          return {
            'success': false,
            'message': 'Gagal masuk. Silakan coba lagi.',
          };
        }
        final userProfile = await getCurrentSupabaseUserProfile();
        return {
          'success': true,
          'user': userProfile ??
              {
                'id': authRes.user!.id,
                'name': cleanEmail.split('@').first,
                'email': cleanEmail,
                'role': 'user',
                'isPremium': false,
              },
        };
      } on AuthException catch (e) {
        return {
          'success': false,
          'message': mapAuthErrorMessage(e.message),
        };
      } catch (_) {
        return {
          'success': false,
          'message':
              'Gagal terhubung ke layanan autentikasi. Periksa koneksi internet kamu.',
        };
      }
    }

    // B. Fallback transisi ke Local Dart Backend (hanya saat Supabase belum dikonfigurasi)
    try {
      final httpClient = HttpClient();
      httpClient.connectionTimeout = const Duration(seconds: 2);
      final req = await httpClient.postUrl(Uri.parse('$localBackendUrl/login'));
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      req.add(utf8.encode(jsonEncode({'email': cleanEmail, 'password': password})));
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      if (res.statusCode == 200 || res.statusCode == 401) {
        return decoded;
      }
    } catch (_) {}

    return {
      'success': false,
      'message':
          'Gagal terhubung ke server. Periksa koneksi atau konfigurasi Supabase.',
    };
  }

  /// 2. Pendaftaran Akun Baru (Supabase Auth langsung; tanpa silent fallback ke localhost)
  static Future<Map<String, dynamic>> registerUser({
    required String name,
    required String email,
    required String password,
  }) async {
    final cleanName = name.trim();
    final cleanEmail = email.trim().toLowerCase();

    final client = SupabaseConfig.clientOrNull;
    if (client == null) {
      final String configReason;
      if (!SupabaseConfig.isConfigured) {
        configReason =
            'Konfigurasi Supabase belum aktif (.env.json tidak terbaca). '
            'Detail: ${SupabaseConfig.lastInitError ?? 'SUPABASE_URL / SUPABASE_ANON_KEY kosong'}';
      } else {
        configReason =
            'Supabase gagal diinisialisasi: ${SupabaseConfig.lastInitError ?? 'clientOrNull bernilai null'}';
      }
      debugPrint('[ApiService.registerUser] $configReason');
      return {
        'success': false,
        'message': configReason,
      };
    }

    try {
      debugPrint(
        '[ApiService.registerUser] Memanggil Supabase.instance.client.auth.signUp untuk email=$cleanEmail',
      );
      final authRes = await Supabase.instance.client.auth.signUp(
        email: cleanEmail,
        password: password,
        data: {'full_name': cleanName},
        emailRedirectTo: SupabaseConfig.redirectUrl,
      );

      final createdUser = authRes.user;
      if (createdUser == null) {
        debugPrint(
          '[ApiService.registerUser] signUp selesai tetapi authRes.user == null',
        );
        return {
          'success': false,
          'message': 'Supabase signUp mengembalikan user kosong (authRes.user == null).',
        };
      }

      // Ketika konfirmasi email aktif di Supabase, email duplikat mengembalikan identities kosong
      if (createdUser.identities != null && createdUser.identities!.isEmpty) {
        debugPrint(
          '[ApiService.registerUser] Email duplikat terdeteksi (identities kosong) untuk $cleanEmail',
        );
        return {
          'success': false,
          'message': 'Email sudah terdaftar. Silakan gunakan email lain.',
        };
      }

      final bool needsEmailConfirmation = authRes.session == null;
      debugPrint(
        '[ApiService.registerUser] signUp BERHASIL: userId=${createdUser.id}, '
        'needsEmailConfirmation=$needsEmailConfirmation',
      );
      if (authRes.session != null) {
        // Pertahankan alur UI: setelah Daftar, pengguna masuk manual melalui tab Masuk
        try {
          await client.auth.signOut();
        } catch (signOutErr) {
          debugPrint(
            '[ApiService.registerUser] signOut pasca-register gagal: $signOutErr',
          );
        }
      }

      return {
        'success': true,
        'message': needsEmailConfirmation
            ? 'Akun berhasil dibuat! Silakan cek kotak masuk email kamu untuk verifikasi, lalu masuk.'
            : 'Akun berhasil dibuat! Silakan masuk menggunakan akunmu.',
        'user': {
          'id': createdUser.id,
          'name': cleanName,
          'email': cleanEmail,
          'role': 'user',
          'isPremium': false,
        },
      };
    } on AuthException catch (e) {
      debugPrint(
        '[ApiService.registerUser] AuthException -> '
        'message: ${e.message} | code: ${e.code} | statusCode: ${e.statusCode}',
      );
      final mapped = mapAuthErrorMessage(e.message);
      final rawDetail =
          '[code=${e.code ?? '-'}, status=${e.statusCode ?? '-'}] ${e.message}';
      return {
        'success': false,
        'message': '$mapped ($rawDetail)',
        'errorMessage': e.message,
        'errorCode': e.code,
        'statusCode': e.statusCode,
      };
    } catch (e, st) {
      debugPrint('[ApiService.registerUser] Exception umum -> $e\n$st');
      return {
        'success': false,
        'message': 'Error register (${e.runtimeType}): $e',
      };
    }
  }

  /// Validasi format email standar: local-part@domain.extension
  static bool isValidEmail(String email) {
    final trimmed = email.trim();
    if (trimmed.isEmpty || trimmed.contains(' ')) return false;
    final regex = RegExp(
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]+)*\.[a-zA-Z]{2,}$',
    );
    if (!regex.hasMatch(trimmed)) return false;
    final localPart = trimmed.split('@').first;
    if (localPart.startsWith('.') ||
        localPart.endsWith('.') ||
        localPart.contains('..')) {
      return false;
    }
    return true;
  }

  /// 2b. Permintaan Reset Password (Lupa Password) via Supabase Auth
  static Future<Map<String, dynamic>> requestPasswordReset({
    required String email,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (!isValidEmail(cleanEmail)) {
      return {
        'success': false,
        'message': 'Format email tidak valid (contoh: nama@gmail.com).',
      };
    }

    // A. Supabase Auth (Utama)
    final client = SupabaseConfig.clientOrNull;
    if (client != null) {
      try {
        await client.auth.resetPasswordForEmail(
          cleanEmail,
          redirectTo: SupabaseConfig.redirectUrl,
        );
        return {
          'success': true,
          'message':
              'Jika email $cleanEmail terdaftar, tautan reset password telah dikirim. Silakan cek kotak masuk atau folder spam email kamu.',
        };
      } on AuthException catch (e) {
        return {
          'success': false,
          'message': mapAuthErrorMessage(e.message),
        };
      } catch (_) {
        return {
          'success': false,
          'message':
              'Gagal mengirim permintaan reset password. Periksa koneksi internet dan coba lagi.',
        };
      }
    }

    // B. Fallback transisi ke Local Dart Backend (hanya saat Supabase belum dikonfigurasi)
    try {
      final httpClient = HttpClient();
      httpClient.connectionTimeout = const Duration(seconds: 2);
      final req = await httpClient.postUrl(
        Uri.parse('$localBackendUrl/forgot-password'),
      );
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      req.add(utf8.encode(jsonEncode({'email': cleanEmail})));
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode == 200 || res.statusCode == 400) {
        return jsonDecode(body) as Map<String, dynamic>;
      }
    } catch (_) {}

    return {
      'success': false,
      'message':
          'Gagal mengirim permintaan reset password. Periksa koneksi internet dan coba lagi.',
    };
  }

  /// 2c. Ubah Password Akun (Verifikasi Password Lama -> updateUser di Supabase Auth)
  static Future<Map<String, dynamic>> changePassword({
    required String email,
    required String oldPassword,
    required String newPassword,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (oldPassword.isEmpty || newPassword.isEmpty) {
      return {
        'success': false,
        'message': 'Password lama dan password baru wajib diisi.',
      };
    }
    if (newPassword.length < 8) {
      return {
        'success': false,
        'message': 'Password baru minimal 8 karakter.',
      };
    }
    if (newPassword == oldPassword) {
      return {
        'success': false,
        'message': 'Password baru tidak boleh sama dengan password lama.',
      };
    }

    // A. Supabase Auth (Utama)
    final client = SupabaseConfig.clientOrNull;
    if (client != null) {
      final activeEmail =
          (client.auth.currentUser?.email ?? cleanEmail).trim().toLowerCase();
      if (activeEmail.isEmpty) {
        return {
          'success': false,
          'message': 'Sesi login tidak ditemukan. Silakan masuk ulang.',
        };
      }

      try {
        // Re-autentikasi dengan password lama sebelum memperbarui password
        await client.auth.signInWithPassword(
          email: activeEmail,
          password: oldPassword,
        );
      } on AuthException {
        return {
          'success': false,
          'message': 'Password lama yang kamu masukkan tidak sesuai.',
        };
      } catch (_) {
        return {
          'success': false,
          'message':
              'Gagal memverifikasi password lama. Periksa koneksi internet dan coba lagi.',
        };
      }

      try {
        await client.auth.updateUser(UserAttributes(password: newPassword));
        return {
          'success': true,
          'message': 'Password berhasil diperbarui.',
        };
      } on AuthException catch (e) {
        return {
          'success': false,
          'message': mapAuthErrorMessage(e.message),
        };
      } catch (_) {
        return {
          'success': false,
          'message':
              'Gagal memperbarui password. Periksa koneksi internet dan coba lagi.',
        };
      }
    }

    // B. Fallback transisi ke Local Dart Backend (hanya saat Supabase belum dikonfigurasi)
    try {
      final httpClient = HttpClient();
      httpClient.connectionTimeout = const Duration(seconds: 2);
      final req = await httpClient.postUrl(
        Uri.parse('$localBackendUrl/change-password'),
      );
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      req.add(
        utf8.encode(
          jsonEncode({
            'email': cleanEmail,
            'oldPassword': oldPassword,
            'newPassword': newPassword,
          }),
        ),
      );
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode == 200 ||
          res.statusCode == 400 ||
          res.statusCode == 401 ||
          res.statusCode == 404) {
        return jsonDecode(body) as Map<String, dynamic>;
      }
    } catch (_) {}

    return {
      'success': false,
      'message':
          'Gagal memperbarui password. Periksa koneksi internet dan coba lagi.',
    };
  }

  /// 2d. Hapus Akun Permanen via Supabase Edge Function `delete-account`
  static Future<Map<String, dynamic>> deleteAccount({
    required String email,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty) {
      return {
        'success': false,
        'deletedOnServer': false,
        'message': 'Email akun tidak valid.',
      };
    }

    // A. Supabase Edge Function `delete-account` (Utama)
    final client = SupabaseConfig.clientOrNull;
    if (client != null) {
      final session = client.auth.currentSession;
      if (session == null) {
        return {
          'success': false,
          'deletedOnServer': false,
          'message': 'Sesi login tidak ditemukan. Silakan masuk ulang lalu coba lagi.',
        };
      }

      try {
        final fnRes = await client.functions.invoke('delete-account');
        final dynamic data = fnRes.data;
        final Map<String, dynamic> decoded = data is Map
            ? Map<String, dynamic>.from(data)
            : (data is String && data.trim().isNotEmpty
                ? Map<String, dynamic>.from(jsonDecode(data) as Map)
                : <String, dynamic>{});

        if (fnRes.status == 200 && decoded['success'] == true) {
          try {
            await client.auth.signOut();
          } catch (_) {}
          return {
            'success': true,
            'deletedOnServer': true,
            'message': decoded['message'] as String? ??
                'Akun kamu telah dihapus secara permanen.',
          };
        }

        return {
          'success': false,
          'deletedOnServer': false,
          'message': decoded['message'] as String? ??
              'Gagal menghapus akun di server. Silakan coba lagi.',
        };
      } catch (_) {
        return {
          'success': false,
          'deletedOnServer': false,
          'message':
              'Gagal menghapus akun di server. Periksa koneksi internet dan coba lagi.',
        };
      }
    }

    // B. Fallback transisi ke Local Dart Backend (hanya saat Supabase belum dikonfigurasi)
    try {
      final httpClient = HttpClient();
      httpClient.connectionTimeout = const Duration(seconds: 2);
      final req = await httpClient.deleteUrl(
        Uri.parse(
          '$localBackendUrl/account?email=${Uri.encodeComponent(cleanEmail)}',
        ),
      );
      final res = await req.close();
      if (res.statusCode == 200) {
        return {
          'success': true,
          'deletedOnServer': true,
          'message': 'Akun kamu telah dihapus secara permanen.',
        };
      }
    } catch (_) {}

    return {
      'success': false,
      'deletedOnServer': false,
      'message':
          'Gagal menghapus akun di server. Periksa koneksi internet dan coba lagi.',
    };
  }

  /// 2d-b. Fase 3: Perbarui Nama, Email, & Avatar Profil Pengguna (`public.profiles` + Supabase Auth)
  /// Tetap mempertahankan fallback Local Dart Backend saat Supabase belum dikonfigurasi.
  static Future<Map<String, dynamic>> updateUserProfile({
    required String currentEmail,
    required String newName,
    required String newEmail,
    String? avatarPath,
  }) async {
    final cleanCurrent = currentEmail.trim().toLowerCase();
    final cleanName = newName.trim();
    final cleanNew = newEmail.trim().toLowerCase();

    if (cleanName.isEmpty || cleanNew.isEmpty) {
      return {
        'success': false,
        'message': 'Nama dan email wajib diisi.',
      };
    }
    if (!isValidEmail(cleanNew)) {
      return {
        'success': false,
        'message': 'Format email tidak valid (contoh: nama@gmail.com).',
      };
    }

    // A. Supabase Cloud (`public.profiles` + `auth.updateUser`) — Utama
    final sbClient = SupabaseConfig.clientOrNull;
    if (sbClient != null && sbClient.auth.currentUser != null) {
      final user = sbClient.auth.currentUser!;
      bool emailChangePending = false;
      String effectiveEmail = (user.email ?? cleanCurrent).trim().toLowerCase();

      try {
        if (cleanNew != effectiveEmail) {
          final authRes = await sbClient.auth.updateUser(
            UserAttributes(email: cleanNew, data: {'full_name': cleanName}),
          );
          final updatedAuthEmail =
              (authRes.user?.email ?? '').trim().toLowerCase();
          if (updatedAuthEmail == cleanNew) {
            effectiveEmail = cleanNew;
          } else {
            emailChangePending = true;
          }
        } else {
          await sbClient.auth.updateUser(
            UserAttributes(data: {'full_name': cleanName}),
          );
        }

        final updatePayload = <String, dynamic>{
          'full_name': cleanName,
          if (!emailChangePending) 'email': effectiveEmail,
          if (avatarPath != null && avatarPath.trim().isNotEmpty)
            'avatar_path': avatarPath.trim(),
        };

        await sbClient.from('profiles').update(updatePayload).eq('id', user.id);

        return {
          'success': true,
          'updatedOnServer': true,
          'emailChangePending': emailChangePending,
          'message': emailChangePending
              ? 'Nama diperbarui. Cek kotak masuk $cleanNew untuk konfirmasi perubahan email.'
              : 'Profil berhasil diperbarui.',
          'user': {
            'id': user.id,
            'name': cleanName,
            'email': effectiveEmail,
            if (avatarPath != null) 'avatarPath': avatarPath,
          },
        };
      } on AuthException catch (e) {
        return {
          'success': false,
          'updatedOnServer': false,
          'message': mapAuthErrorMessage(e.message),
        };
      } on PostgrestException catch (e) {
        final msg = e.message.toLowerCase().contains('unique')
            ? 'Email baru sudah digunakan akun lain.'
            : 'Gagal memperbarui profil di server.';
        return {
          'success': false,
          'updatedOnServer': false,
          'message': msg,
        };
      } catch (_) {
        return {
          'success': false,
          'updatedOnServer': false,
          'message':
              'Gagal memperbarui profil. Periksa koneksi internet dan coba lagi.',
        };
      }
    }

    // B. Fallback transisi ke Local Dart Backend (saat Supabase belum dikonfigurasi)
    bool updatedOnServer = false;
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 2);
      final req = await client.patchUrl(Uri.parse('$localBackendUrl/profile'));
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      req.add(
        utf8.encode(
          jsonEncode({
            'currentEmail': cleanCurrent,
            'name': cleanName,
            'email': cleanNew,
          }),
        ),
      );
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode == 200) {
        updatedOnServer = true;
      } else if (res.statusCode == 400 || res.statusCode == 409) {
        return jsonDecode(body) as Map<String, dynamic>;
      }
    } catch (_) {}

    return {
      'success': true,
      'updatedOnServer': updatedOnServer,
      'message': 'Profil berhasil diperbarui.',
      'user': {
        'name': cleanName,
        'email': cleanNew,
      },
    };
  }

  /// 2e. Fase 3 & 8: Sinkronisasi Status Membership dari `public.profiles` (Supabase Cloud)
  /// Mengembalikan `true` (Premium aktif), `false` (Free/expired), atau `null` jika tidak dapat dijangkau.
  static Future<bool?> fetchMembershipStatus(String email) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty) return null;

    final sbClient = SupabaseConfig.clientOrNull;
    if (sbClient != null && sbClient.auth.currentUser != null) {
      try {
        final row = await sbClient
            .from('profiles')
            .select('is_premium, premium_expires_at')
            .eq('id', sbClient.auth.currentUser!.id)
            .maybeSingle();
        if (row != null) {
          if (row['is_premium'] != true) return false;
          final rawExpiry = (row['premium_expires_at'] as String?)?.trim();
          if (rawExpiry != null && rawExpiry.isNotEmpty) {
            final expiry = DateTime.tryParse(rawExpiry);
            if (expiry != null && DateTime.now().isAfter(expiry)) {
              return false;
            }
          }
          return true;
        }
      } catch (_) {
        // Fallback kompatibel bila migrasi 005 (`premium_expires_at`) belum dijalankan
        try {
          final row = await sbClient
              .from('profiles')
              .select('is_premium')
              .eq('id', sbClient.auth.currentUser!.id)
              .maybeSingle();
          if (row != null) {
            return row['is_premium'] == true;
          }
        } catch (_) {}
      }
    }
    return null;
  }

  /// 3. Analisis Foto Wajah — Terhubung ke Python AI Service & Dart Backend
  static Future<AnalysisResultModel> analyzeFacePhoto(
    String imagePath, {
    Uint8List? imageBytes,
    String? sampleKey,
    String? analysisId,
    String email = 'yumna@gmail.com',
    String preset = 'Warm Autumn',
  }) async {
    final effectiveAnalysisId =
        (analysisId != null && analysisId.trim().isNotEmpty)
            ? analysisId.trim()
            : AnalysisHistoryStore.generateAnalysisId();

    String? base64Img;
    if (imageBytes != null && imageBytes.isNotEmpty) {
      base64Img = base64Encode(imageBytes);
    } else if (imagePath.isNotEmpty &&
        imagePath != 'kamera_wajah.png' &&
        File(imagePath).existsSync()) {
      try {
        base64Img = base64Encode(await File(imagePath).readAsBytes());
      } catch (_) {}
    }

    final payload = {
      'analysisId': effectiveAnalysisId,
      'image': imagePath.isNotEmpty ? imagePath : 'kamera_wajah.png',
      'imagePath': imagePath,
      'imageBase64': base64Img,
      'sampleKey': sampleKey,
      'email': email,
      'preset': preset,
    };

    // 1. Coba panggil melalui Dart Backend (http://localhost:5000/api/analyze)
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 4);
      final req = await client.postUrl(Uri.parse('$localBackendUrl/analyze'));
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      req.add(utf8.encode(jsonEncode(payload)));
      final res = await req.close();
      if (res.statusCode == 200) {
        final body = await res.transform(utf8.decoder).join();
        final decoded = jsonDecode(body) as Map<String, dynamic>;
        if (decoded['success'] == true && decoded['result'] != null) {
          return AnalysisResultModel.fromJson(
            Map<String, dynamic>.from(decoded['result'] as Map),
          ).copyWith(analysisId: effectiveAnalysisId);
        }
      }
    } catch (_) {}

    // 2. Jika Dart Backend belum dinyalakan, panggil langsung Python AI Service (http://localhost:8000/predict)
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 4);
      final req = await client.postUrl(Uri.parse(localAiUrl));
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      req.add(utf8.encode(jsonEncode(payload)));
      final res = await req.close();
      if (res.statusCode == 200) {
        final body = await res.transform(utf8.decoder).join();
        final decoded = jsonDecode(body) as Map<String, dynamic>;
        if (decoded['success'] == true || decoded['status'] == 'success') {
          return AnalysisResultModel.fromJson(decoded)
              .copyWith(analysisId: effectiveAnalysisId);
        }
      }
    } catch (_) {}

    // 3. Fallback ke analisis RGB lokal langsung di Dart jika foto bytes tersedia
    if (imageBytes != null && imageBytes.isNotEmpty) {
      return _localFallbackFromBytes(imageBytes)
          .copyWith(analysisId: effectiveAnalysisId);
    }

    return AnalysisResultModel(
      analysisId: effectiveAnalysisId,
      skinTone: 'Medium',
      skinToneHex: 0xFF8C6258,
      undertone: 'Warm',
      undertoneHex: 0xFFDEC4A1,
      personalColor: 'Warm Autumn',
      isPremiumLocked: true,
    );
  }

  /// 3b. Fase 7: Membuat Signed URL sementara untuk file pada bucket privat Supabase Storage.
  static Future<String?> createSignedPhotoUrl({
    required String bucket,
    required String path,
    int expiresInSeconds = 3600,
  }) async {
    final cleanPath = path.trim();
    if (cleanPath.isEmpty) return null;
    if (cleanPath.startsWith('http://') || cleanPath.startsWith('https://')) {
      return cleanPath;
    }

    final sbClient = SupabaseConfig.clientOrNull;
    if (sbClient == null || sbClient.auth.currentSession == null) return null;

    try {
      return await sbClient.storage
          .from(bucket)
          .createSignedUrl(cleanPath, expiresInSeconds);
    } catch (e) {
      debugPrint(
        '[ApiService.createSignedPhotoUrl] Gagal membuat signed URL ($bucket/$cleanPath): $e',
      );
      return null;
    }
  }

  /// 3c. Fase 7: Upload Foto Analisis ke bucket privat `analysis-images/{auth.uid()}/{analysisId}.{ext}`.
  /// Mengembalikan `UploadedPhotoResult` berisi `storagePath` permanen & `signedUrl` sementara.
  static Future<UploadedPhotoResult?> uploadAnalysisPhotoWithPath({
    required String userKey,
    required String analysisId,
    required Uint8List bytes,
  }) async {
    if (bytes.isEmpty) {
      _lastHistoryError = 'Data byte foto analisis kosong.';
      debugPrint('[History] ERROR upload photo: $_lastHistoryError');
      return null;
    }
    final sbClient = SupabaseConfig.clientOrNull;
    if (sbClient == null) return null;

    final currentUser = sbClient.auth.currentUser;
    debugPrint('[History] currentUser: ${currentUser?.id ?? 'null'}');
    if (currentUser == null) {
      _lastHistoryError =
          'Sesi login Supabase tidak ditemukan (auth.currentUser == null). Silakan masuk kembali.';
      debugPrint('[History] ERROR upload photo: $_lastHistoryError');
      return null;
    }

    final detected = _detectImageMimeAndExt(bytes);
    final objectPath = buildAnalysisPhotoPath(
      userId: currentUser.id,
      analysisId: analysisId,
      extension: detected.extension,
    );

    try {
      debugPrint(
        '[History] uploading photo... bucket=analysis-images, path=$objectPath, '
        'size=${bytes.length} bytes, contentType=${detected.contentType}',
      );
      await sbClient.storage.from('analysis-images').uploadBinary(
            objectPath,
            bytes,
            fileOptions: FileOptions(
              contentType: detected.contentType,
              upsert: true,
            ),
          );
      final signedUrl = await createSignedPhotoUrl(
        bucket: 'analysis-images',
        path: objectPath,
      );
      debugPrint(
        '[History] photo uploaded: $objectPath (signedUrl=${signedUrl != null ? 'ok' : 'null'})',
      );
      return UploadedPhotoResult(
        storagePath: objectPath,
        signedUrl: signedUrl,
      );
    } on StorageException catch (e) {
      _lastHistoryError =
          'Gagal mengunggah foto analisis ke Supabase Storage [${e.statusCode ?? '-'}]: ${e.message}';
      debugPrint('[History] StorageException upload photo -> $_lastHistoryError');
      return null;
    } catch (e, st) {
      _lastHistoryError =
          'Gagal mengunggah foto analisis ke Supabase Storage: $e';
      debugPrint('[History] Exception upload photo -> $_lastHistoryError\n$st');
      return null;
    }
  }

  /// Wrapper kompatibilitas untuk upload foto analisis yang mengembalikan URL tampilan (Signed URL).
  static Future<String?> uploadAnalysisPhoto({
    required String userKey,
    required String analysisId,
    required Uint8List bytes,
  }) async {
    final uploaded = await uploadAnalysisPhotoWithPath(
      userKey: userKey,
      analysisId: analysisId,
      bytes: bytes,
    );
    return uploaded?.signedUrl;
  }

  /// 3d. Fase 3 & 7: Upload Foto Profil ke bucket privat `profile-photos/{auth.uid()}/avatar.jpg`
  /// sekaligus memperbarui `public.profiles.avatar_path`.
  static Future<UploadedPhotoResult?> uploadProfilePhoto({
    required Uint8List bytes,
  }) async {
    if (bytes.isEmpty) return null;
    final sbClient = SupabaseConfig.clientOrNull;
    final currentUser = sbClient?.auth.currentUser;
    if (sbClient == null || currentUser == null) return null;

    final detected = _detectImageMimeAndExt(bytes);
    final objectPath = buildProfilePhotoPath(userId: currentUser.id);

    try {
      await sbClient.storage.from('profile-photos').uploadBinary(
            objectPath,
            bytes,
            fileOptions: FileOptions(
              contentType: detected.contentType,
              upsert: true,
            ),
          );
      await sbClient
          .from('profiles')
          .update({'avatar_path': objectPath}).eq('id', currentUser.id);
      final signedUrl = await createSignedPhotoUrl(
        bucket: 'profile-photos',
        path: objectPath,
      );
      return UploadedPhotoResult(
        storagePath: objectPath,
        signedUrl: signedUrl,
      );
    } catch (e) {
      debugPrint('[ApiService.uploadProfilePhoto] Gagal upload avatar: $e');
      return null;
    }
  }

  /// 3e. Fase 7: Ambil Signed URL foto profil aktif pengguna dari bucket privat `profile-photos`.
  static Future<String?> fetchProfilePhotoSignedUrl({String? avatarPath}) async {
    final sbClient = SupabaseConfig.clientOrNull;
    final currentUser = sbClient?.auth.currentUser;
    if (sbClient == null || currentUser == null) return null;

    String? targetPath = avatarPath?.trim();
    if (targetPath == null || targetPath.isEmpty) {
      try {
        final row = await sbClient
            .from('profiles')
            .select('avatar_path')
            .eq('id', currentUser.id)
            .maybeSingle();
        targetPath = (row?['avatar_path'] as String?)?.trim();
      } catch (e) {
        debugPrint(
          '[ApiService.fetchProfilePhotoSignedUrl] Gagal membaca avatar_path: $e',
        );
      }
    }
    if (targetPath == null || targetPath.isEmpty) return null;

    return createSignedPhotoUrl(
      bucket: 'profile-photos',
      path: targetPath,
    );
  }

  static AnalysisResultModel _localFallbackFromBytes(Uint8List bytes) {
    int sum = 0;
    for (int i = 0; i < bytes.length; i += 17) {
      sum += bytes[i];
    }
    final avg = (sum % 255);
    final skinTone = avg > 170
        ? 'Light'
        : avg > 95
            ? 'Medium'
            : 'Deep';
    final isWarm = (sum % 2) == 0;
    return AnalysisResultModel(
      skinTone: skinTone,
      skinToneHex: skinTone == 'Light'
          ? 0xFFD9AE94
          : skinTone == 'Medium'
              ? 0xFF8C6258
              : 0xFF54382E,
      undertone: isWarm ? 'Warm' : 'Cool',
      undertoneHex: isWarm ? 0xFFDEC4A1 : 0xFFE8C7C8,
      personalColor: isWarm ? 'Warm Autumn' : 'Cool Summer',
      isPremiumLocked: true,
    );
  }

  /// Mapper baris `public.analysis_history` + nested `analysis_recommendations` ke `AnalysisHistorySession`.
  static AnalysisHistorySession mapSupabaseHistoryRow(
    Map<String, dynamic> row, {
    required String userEmail,
    String? signedPhotoUrl,
  }) {
    final rawMap = Map<String, dynamic>.from(row);
    rawMap['userEmail'] = userEmail.trim().toLowerCase();
    if (signedPhotoUrl != null && signedPhotoUrl.isNotEmpty) {
      rawMap['photoUrl'] = signedPhotoUrl;
    } else {
      rawMap.remove('photoUrl');
      rawMap.remove('photo_url');
    }
    return AnalysisHistorySession.fromJson(rawMap);
  }

  /// 4. Fase 5 & 6: Simpan Sesi Hasil Analisis & Rekomendasi secara Idempoten (`1 analysisId = 1 sesi`).
  ///
  /// Ketika Supabase tersedia dan pengguna terautentikasi:
  /// - Supabase menjadi **source of truth** (tidak menyembunyikan kegagalan dengan fallback lokal diam-diam).
  /// - Urutan: Validasi/Upload Storage `analysis-images/{auth.uid()}/...` -> Upsert `analysis_history`
  ///   -> Upsert `analysis_recommendations` -> Sinkronisasi cache lokal.
  static Future<bool> saveHistory({
    String? analysisId,
    dynamic userId,
    String email = 'yumna@gmail.com',
    String? photoUrl,
    String? photoPath,
    String? localPhotoPath,
    Uint8List? photoBytes,
    String? createdAt,
    String skinTone = 'Medium',
    int? skinToneHex,
    String undertone = 'Warm',
    int? undertoneHex,
    String personalColor = 'Warm Autumn',
    List<Map<String, dynamic>>? palette,
    List<AnalysisRecommendationRef>? recommendations,
    String karakteristik =
        'Palet warna hangat dengan nuansa earthy yang serasi dengan kulitmu.',
    String confidence = '85.0%',
    Map<String, dynamic>? metrics,
    String source = 'ai_model',
  }) async {
    _lastHistoryError = null;
    final cleanEmail = email.trim().toLowerCase();
    final effectiveAnalysisId =
        (analysisId != null && analysisId.trim().isNotEmpty)
            ? analysisId.trim()
            : AnalysisHistoryStore.generateAnalysisId();
    final effectiveDate = (createdAt != null && createdAt.trim().isNotEmpty)
        ? createdAt.trim()
        : AnalysisHistoryStore.formatTimestamp(DateTime.now());
    final effectiveSkinHex =
        AnalysisResultModel.normalizeOpaqueColorHex(skinToneHex ?? 0xFF8C6258);
    final effectiveUndertoneHex = AnalysisResultModel.normalizeOpaqueColorHex(
      undertoneHex ?? 0xFFDEC4A1,
    );
    final effectivePalette = palette ??
        const [
          {'name': 'Deep Espresso', 'hex': 0xFF6B381B},
          {'name': 'Warm Caramel', 'hex': 0xFFC6946E},
          {'name': 'Soft Sand Peach', 'hex': 0xFFE1BBA0},
          {'name': 'Muted Sage Olive', 'hex': 0xFF8EAE86},
        ];

    // A. Supabase Cloud (`analysis-images` + `public.analysis_history` + `public.analysis_recommendations`) — Utama
    final sbClient = SupabaseConfig.clientOrNull;
    if (sbClient != null) {
      final currentUser = sbClient.auth.currentUser;
      debugPrint('[History] currentUser: ${currentUser?.id ?? 'null'}');
      if (currentUser == null) {
        _lastHistoryError =
            'Sesi login Supabase tidak ditemukan (auth.currentUser == null). Silakan masuk kembali sebelum menyimpan analisis.';
        debugPrint('[History] ERROR saveHistory: $_lastHistoryError');
        return false;
      }

      final String authUserId = currentUser.id;
      final String effectiveUserEmail = cleanEmail.isNotEmpty
          ? cleanEmail
          : (currentUser.email ?? '').trim().toLowerCase();

      String? resolvedStoragePath =
          isValidUserStoragePath(photoPath, authUserId)
              ? photoPath!.trim()
              : null;
      String? resolvedSignedUrl = photoUrl;

      // 1. Jika path Storage belum ada tetapi ada bytes/file lokal, upload terlebih dahulu.
      //    Jika upload gagal, HENTIKAN dan jangan simpan history seolah foto berhasil disimpan.
      if (resolvedStoragePath == null) {
        Uint8List? bytesToUpload = photoBytes;
        if ((bytesToUpload == null || bytesToUpload.isEmpty) &&
            localPhotoPath != null &&
            localPhotoPath.trim().isNotEmpty) {
          try {
            final localFile = File(localPhotoPath.trim());
            if (localFile.existsSync()) {
              bytesToUpload = await localFile.readAsBytes();
            }
          } catch (e) {
            debugPrint(
              '[History] Gagal membaca file foto lokal ($localPhotoPath): $e',
            );
          }
        }

        if (bytesToUpload != null && bytesToUpload.isNotEmpty) {
          final uploaded = await uploadAnalysisPhotoWithPath(
            userKey: authUserId,
            analysisId: effectiveAnalysisId,
            bytes: bytesToUpload,
          );
          if (uploaded == null) {
            _lastHistoryError ??=
                'Gagal mengunggah foto analisis ke Supabase Storage.';
            debugPrint('[History] ERROR saveHistory: $_lastHistoryError');
            return false;
          }
          resolvedStoragePath = uploaded.storagePath;
          resolvedSignedUrl = uploaded.signedUrl ?? resolvedSignedUrl;
        } else if (photoPath != null && photoPath.trim().isNotEmpty) {
          // Menolak path lokal (C:\... atau /data/...) masuk ke kolom photo_path
          _lastHistoryError =
              'Path foto tidak valid untuk Supabase Storage (harus diawali UUID pengguna).';
          debugPrint('[History] ERROR saveHistory: $_lastHistoryError');
          return false;
        }
      }

      try {
        // 2. Pastikan daftar referensi rekomendasi produk menggunakan UUID dari public.products
        List<AnalysisRecommendationRef> resolvedRefs =
            (recommendations ?? const <AnalysisRecommendationRef>[])
                .where((r) => isValidUuid(r.productId))
                .toList();

        if (resolvedRefs.isEmpty) {
          final supCatalog = await _fetchSupabaseCatalogStrict(sbClient);
          final analysisSnapshot = AnalysisResultModel(
            analysisId: effectiveAnalysisId,
            skinTone: skinTone,
            skinToneHex: effectiveSkinHex,
            undertone: undertone,
            undertoneHex: effectiveUndertoneHex,
            personalColor: personalColor,
            summary: karakteristik,
            palette: effectivePalette,
          );
          resolvedRefs = AnalysisHistoryStore.buildRecommendationRefs(
            catalog: supCatalog,
            analysis: analysisSnapshot,
          ).where((r) => isValidUuid(r.productId)).toList();
        }

        if (resolvedRefs.isEmpty) {
          _lastHistoryError =
              'Gagal memuat referensi UUID katalog produk dari Supabase untuk rekomendasi analisis.';
          debugPrint('[History] ERROR saveHistory: $_lastHistoryError');
          return false;
        }

        // 3. Upsert ke `public.analysis_history` menggunakan RGB 24-bit int agar aman di PostgreSQL int4
        final historyPayload = <String, dynamic>{
          'analysis_id': effectiveAnalysisId,
          'user_id': authUserId,
          if (resolvedStoragePath != null && resolvedStoragePath.isNotEmpty)
            'photo_path': resolvedStoragePath,
          'skin_tone': skinTone,
          'skin_tone_hex': AnalysisResultModel.toDbRgbInt(effectiveSkinHex),
          'undertone': undertone,
          'undertone_hex':
              AnalysisResultModel.toDbRgbInt(effectiveUndertoneHex),
          'personal_color': personalColor,
          'summary': karakteristik,
          'confidence':
              confidence.trim().isNotEmpty ? confidence.trim() : '85.0%',
          'palette': effectivePalette,
          if (metrics != null) 'metrics': metrics,
          'source': source.trim().isNotEmpty ? source.trim() : 'ai_model',
        };

        debugPrint(
          '[History] inserting analysis_history... analysis_id=$effectiveAnalysisId, '
          'user_id=$authUserId, photo_path=${resolvedStoragePath ?? 'null'}',
        );
        final savedRow = await sbClient
            .from('analysis_history')
            .upsert(
              historyPayload,
              onConflict: 'user_id,analysis_id',
            )
            .select('id')
            .single();

        final historyUuid = savedRow['id']?.toString().trim() ?? '';
        if (historyUuid.isEmpty || !isValidUuid(historyUuid)) {
          _lastHistoryError =
              'Supabase mengembalikan history_id kosong atau tidak valid.';
          debugPrint('[History] ERROR saveHistory: $_lastHistoryError');
          return false;
        }
        debugPrint('[History] history inserted: $historyUuid');

        // 4. Upsert referensi rekomendasi historis ke `public.analysis_recommendations`
        final recRows = <Map<String, dynamic>>[];
        final seenProductIds = <String>{};
        for (final ref in resolvedRefs) {
          final pid = ref.productId.trim();
          if (!isValidUuid(pid) || !seenProductIds.add(pid)) continue;
          final sid = ref.shadeId?.trim();
          recRows.add({
            'history_id': historyUuid,
            'user_id': authUserId,
            'product_id': pid,
            if (sid != null && isValidUuid(sid)) 'shade_id': sid,
            'shade_name':
                ref.shadeName.isNotEmpty ? ref.shadeName : 'Universal',
            'shade_hex': AnalysisResultModel.toDbRgbInt(ref.shadeHex),
            'ranking': ref.ranking < 1 ? 1 : ref.ranking,
            'score': ref.score.clamp(0, 7),
          });
        }

        debugPrint(
          '[History] inserting recommendations... count=${recRows.length}, history_id=$historyUuid',
        );
        if (recRows.isNotEmpty) {
          await sbClient.from('analysis_recommendations').upsert(
                recRows,
                onConflict: 'history_id,product_id',
              );
        }
        debugPrint(
          '[History] recommendations inserted: ${recRows.length} rows (history_id=$historyUuid)',
        );

        // 5. Hanya setelah Supabase berhasil penuh, perbarui cache lokal
        final syncedSession = AnalysisHistorySession(
          analysisId: effectiveAnalysisId,
          userEmail: effectiveUserEmail,
          userId: authUserId,
          photoUrl: resolvedSignedUrl,
          photoPath: resolvedStoragePath,
          localPhotoPath: localPhotoPath,
          skinTone: skinTone,
          skinToneHex: effectiveSkinHex,
          undertone: undertone,
          undertoneHex: effectiveUndertoneHex,
          personalColor: personalColor,
          summary: karakteristik,
          palette: effectivePalette,
          createdAt: effectiveDate,
          recommendations: resolvedRefs,
        );
        AnalysisHistoryStore.upsertSession(syncedSession);
        return true;
      } on PostgrestException catch (e) {
        _lastHistoryError =
            'Gagal menyimpan riwayat ke Supabase [${e.code ?? '-'}]: ${e.message}';
        debugPrint(
          '[History] PostgrestException saveHistory -> $_lastHistoryError (details: ${e.details})',
        );
        return false;
      } catch (e, st) {
        _lastHistoryError = 'Gagal menyimpan riwayat ke Supabase: $e';
        debugPrint('[History] Exception saveHistory -> $e\n$st');
        return false;
      }
    }

    // B. Fallback transisi ke Local Storage + Local Dart Backend (hanya saat Supabase belum aktif / offline test)
    final session = AnalysisHistorySession(
      analysisId: effectiveAnalysisId,
      userEmail: cleanEmail,
      userId: userId?.toString(),
      photoUrl: photoUrl,
      photoPath: photoPath,
      localPhotoPath: localPhotoPath,
      skinTone: skinTone,
      skinToneHex: effectiveSkinHex,
      undertone: undertone,
      undertoneHex: effectiveUndertoneHex,
      personalColor: personalColor,
      summary: karakteristik,
      palette: effectivePalette,
      createdAt: effectiveDate,
      recommendations: recommendations ?? const [],
    );
    AnalysisHistoryStore.upsertSession(session);

    bool syncedRemote = false;
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 2);
      final req = await client.postUrl(Uri.parse('$localBackendUrl/history'));
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      req.add(
        utf8.encode(
          jsonEncode({
            'analysisId': effectiveAnalysisId,
            'email': cleanEmail,
            'photoUrl': photoUrl,
            'createdAt': effectiveDate,
            'skinTone': skinTone,
            'skinToneHex': effectiveSkinHex,
            'undertone': undertone,
            'undertoneHex': effectiveUndertoneHex,
            'personalColor': personalColor,
            'palette': effectivePalette,
            'summary': karakteristik,
            if (recommendations != null)
              'recommendations':
                  recommendations.map((r) => r.toJson()).toList(),
          }),
        ),
      );
      final res = await req.close();
      await res.drain<void>();
      if (res.statusCode == 201 || res.statusCode == 200) {
        syncedRemote = true;
      }
    } catch (_) {}

    return syncedRemote ||
        AnalysisHistoryStore.hasSession(cleanEmail, effectiveAnalysisId);
  }

  /// 5. Fase 5, 6, & 7: Ambil Daftar Sesi Riwayat Analisis + Rekomendasi + Signed URL Foto.
  ///
  /// Ketika Supabase tersedia dan user terautentikasi, `public.analysis_history`
  /// menjadi **source of truth** utama (cache lokal hanya dipakai untuk memperkaya
  /// `localPhotoPath` pada sesi yang memang ada di Supabase, bukan memunculkan data lokal semu).
  static Future<List<AnalysisHistorySession>> fetchHistorySessions({
    dynamic userId,
    String? email,
  }) async {
    final cleanEmail = (email ?? '').trim().toLowerCase();
    final remoteSessions = <AnalysisHistorySession>[];

    // A. Supabase Cloud (`analysis_history` + `analysis_recommendations`) — Source of Truth Utama
    final sbClient = SupabaseConfig.clientOrNull;
    if (sbClient != null) {
      _lastHistoryError = null;
      final currentUser = sbClient.auth.currentUser;
      debugPrint('[History] currentUser (fetchHistorySessions): ${currentUser?.id ?? 'null'}');
      if (currentUser == null) {
        _lastHistoryError =
            'Sesi login Supabase tidak ditemukan (auth.currentUser == null). Silakan masuk kembali.';
        debugPrint('[History] WARN fetchHistorySessions: $_lastHistoryError');
        return const <AnalysisHistorySession>[];
      }

      final effectiveEmail = cleanEmail.isNotEmpty
          ? cleanEmail
          : (currentUser.email ?? '').trim().toLowerCase();
      final localById = <String, AnalysisHistorySession>{
        if (effectiveEmail.isNotEmpty)
          for (final s in AnalysisHistoryStore.getSessionsForUser(effectiveEmail))
            s.analysisId: s,
      };

      try {
        final rows = await sbClient
            .from('analysis_history')
            .select(
              'id, analysis_id, user_id, photo_path, skin_tone, skin_tone_hex, '
              'undertone, undertone_hex, personal_color, summary, palette, created_at, '
              'analysis_recommendations(product_id, shade_id, shade_name, shade_hex, ranking, score)',
            )
            .eq('user_id', currentUser.id)
            .order('created_at', ascending: false);

        for (final item in (rows as List).whereType<Map>()) {
          final map = Map<String, dynamic>.from(item);
          final photoPath = (map['photo_path'] as String?)?.trim();
          String? signedUrl;
          if (photoPath != null && photoPath.isNotEmpty) {
            signedUrl = await createSignedPhotoUrl(
              bucket: 'analysis-images',
              path: photoPath,
            );
          }
          final mappedSession = mapSupabaseHistoryRow(
            map,
            userEmail: effectiveEmail,
            signedPhotoUrl: signedUrl,
          );
          final cachedLocal = localById[mappedSession.analysisId];
          remoteSessions.add(
            cachedLocal?.localPhotoPath != null
                ? AnalysisHistorySession(
                    analysisId: mappedSession.analysisId,
                    userEmail: mappedSession.userEmail,
                    userId: mappedSession.userId,
                    photoUrl: mappedSession.photoUrl,
                    photoPath: mappedSession.photoPath,
                    localPhotoPath: cachedLocal!.localPhotoPath,
                    skinTone: mappedSession.skinTone,
                    skinToneHex: mappedSession.skinToneHex,
                    undertone: mappedSession.undertone,
                    undertoneHex: mappedSession.undertoneHex,
                    personalColor: mappedSession.personalColor,
                    summary: mappedSession.summary,
                    palette: mappedSession.palette,
                    createdAt: mappedSession.createdAt,
                    recommendations: mappedSession.recommendations,
                  )
                : mappedSession,
          );
        }
        debugPrint(
          '[History] fetched ${remoteSessions.length} sessions from Supabase for user=${currentUser.id}',
        );
        return remoteSessions;
      } on PostgrestException catch (e) {
        _lastHistoryError =
            'Gagal memuat riwayat dari Supabase [${e.code ?? '-'}]: ${e.message}';
        debugPrint('[History] PostgrestException fetchHistorySessions -> $_lastHistoryError');
        return const <AnalysisHistorySession>[];
      } catch (e, st) {
        _lastHistoryError = 'Gagal memuat riwayat dari Supabase: $e';
        debugPrint('[History] Exception fetchHistorySessions -> $e\n$st');
        return const <AnalysisHistorySession>[];
      }
    }

    // B. Fallback transisi ke Local Dart Backend + penyimpanan lokal (saat Supabase belum dikonfigurasi)
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 2);
      final emailQuery = cleanEmail.isNotEmpty
          ? '?email=${Uri.encodeComponent(cleanEmail)}'
          : '';
      final req = await client.getUrl(
        Uri.parse('$localBackendUrl/history$emailQuery'),
      );
      final res = await req.close();
      if (res.statusCode == 200) {
        final body = await res.transform(utf8.decoder).join();
        final decoded = jsonDecode(body) as Map<String, dynamic>;
        final hist = decoded['history'] as List?;
        if (hist != null) {
          for (final item in hist.whereType<Map>()) {
            remoteSessions.add(
              AnalysisHistorySession.fromJson(
                Map<String, dynamic>.from(item),
              ),
            );
          }
        }
      }
    } catch (_) {}

    final localSessions = cleanEmail.isNotEmpty
        ? AnalysisHistoryStore.getSessionsForUser(cleanEmail)
        : const <AnalysisHistorySession>[];

    return AnalysisHistoryStore.mergeAndDeduplicate(
      remoteSessions: remoteSessions,
      localSessions: localSessions,
    );
  }

  /// 5b. Wrapper kompatibilitas untuk mengambil riwayat dalam bentuk `List<Map<String, dynamic>>`
  static Future<List<Map<String, dynamic>>> fetchHistory({
    dynamic userId,
    String? email,
  }) async {
    final sessions = await fetchHistorySessions(userId: userId, email: email);
    return sessions.map((s) => s.toJson()).toList();
  }

  /// 5b-2. Ambil Detail Satu Sesi Riwayat langsung dari Supabase (`analysis_history` + `analysis_recommendations` + Signed URL baru).
  static Future<AnalysisHistorySession?> fetchHistoryDetail({
    required String analysisId,
    String? email,
    String? localPhotoPath,
  }) async {
    final cleanId = analysisId.trim();
    if (cleanId.isEmpty) return null;
    final cleanEmail = (email ?? '').trim().toLowerCase();

    final sbClient = SupabaseConfig.clientOrNull;
    if (sbClient != null) {
      final currentUser = sbClient.auth.currentUser;
      debugPrint(
        '[History] currentUser (fetchHistoryDetail): ${currentUser?.id ?? 'null'}',
      );
      if (currentUser == null) {
        _lastHistoryError =
            'Sesi login Supabase tidak ditemukan (auth.currentUser == null).';
        debugPrint('[History] WARN fetchHistoryDetail: $_lastHistoryError');
        return null;
      }

      final effectiveEmail = cleanEmail.isNotEmpty
          ? cleanEmail
          : (currentUser.email ?? '').trim().toLowerCase();

      try {
        final row = await sbClient
            .from('analysis_history')
            .select(
              'id, analysis_id, user_id, photo_path, skin_tone, skin_tone_hex, '
              'undertone, undertone_hex, personal_color, summary, palette, created_at, '
              'analysis_recommendations(product_id, shade_id, shade_name, shade_hex, ranking, score)',
            )
            .eq('user_id', currentUser.id)
            .eq('analysis_id', cleanId)
            .maybeSingle();

        if (row == null) return null;
        final map = Map<String, dynamic>.from(row);
        final photoPath = (map['photo_path'] as String?)?.trim();
        String? signedUrl;
        if (photoPath != null && photoPath.isNotEmpty) {
          signedUrl = await createSignedPhotoUrl(
            bucket: 'analysis-images',
            path: photoPath,
          );
        }
        final mapped = mapSupabaseHistoryRow(
          map,
          userEmail: effectiveEmail,
          signedPhotoUrl: signedUrl,
        );
        return localPhotoPath != null && localPhotoPath.isNotEmpty
            ? AnalysisHistorySession(
                analysisId: mapped.analysisId,
                userEmail: mapped.userEmail,
                userId: mapped.userId,
                photoUrl: mapped.photoUrl,
                photoPath: mapped.photoPath,
                localPhotoPath: localPhotoPath,
                skinTone: mapped.skinTone,
                skinToneHex: mapped.skinToneHex,
                undertone: mapped.undertone,
                undertoneHex: mapped.undertoneHex,
                personalColor: mapped.personalColor,
                summary: mapped.summary,
                palette: mapped.palette,
                createdAt: mapped.createdAt,
                recommendations: mapped.recommendations,
              )
            : mapped;
      } catch (e, st) {
        debugPrint('[History] Exception fetchHistoryDetail -> $e\n$st');
        return null;
      }
    }

    if (cleanEmail.isNotEmpty) {
      for (final s in AnalysisHistoryStore.getSessionsForUser(cleanEmail)) {
        if (s.analysisId == cleanId) return s;
      }
    }
    return null;
  }

  /// 5c. Fase 5 & 7: Hapus Satu Sesi Riwayat Analisis + Rekomendasi + Foto Storage Privat (`analysis-images`)
  static Future<bool> deleteHistory({
    required String analysisId,
    dynamic userId,
    String? email,
  }) async {
    _lastHistoryError = null;
    final cleanId = analysisId.trim();
    if (cleanId.isEmpty) return false;
    final cleanEmail = (email ?? '').trim().toLowerCase();

    // 1. Supabase Cloud (`analysis_recommendations` + `analysis_history` + `analysis-images`) — Utama
    final sbClient = SupabaseConfig.clientOrNull;
    if (sbClient != null) {
      final currentUser = sbClient.auth.currentUser;
      debugPrint('[History] currentUser (deleteHistory): ${currentUser?.id ?? 'null'}');
      if (currentUser == null) {
        _lastHistoryError =
            'Sesi login Supabase tidak ditemukan (auth.currentUser == null). Silakan masuk kembali.';
        debugPrint('[History] ERROR deleteHistory: $_lastHistoryError');
        return false;
      }

      final String authUserId = currentUser.id;
      final String effectiveEmail = cleanEmail.isNotEmpty
          ? cleanEmail
          : (currentUser.email ?? '').trim().toLowerCase();

      try {
        final existing = await sbClient
            .from('analysis_history')
            .select('id, photo_path')
            .eq('user_id', authUserId)
            .eq('analysis_id', cleanId)
            .maybeSingle();

        if (existing == null) {
          // Bersihkan sisa cache lokal bila ada, namun laporkan sesuai keberadaan di server
          if (effectiveEmail.isNotEmpty) {
            AnalysisHistoryStore.deleteSession(effectiveEmail, cleanId);
          }
          _lastHistoryError =
              'Sesi riwayat tidak ditemukan di Supabase untuk pengguna aktif.';
          debugPrint('[History] WARN deleteHistory: $_lastHistoryError');
          return false;
        }

        final String historyUuid = existing['id']?.toString().trim() ?? '';
        final String? photoPath = (existing['photo_path'] as String?)?.trim();

        // Hapus rekomendasi terkait terlebih dahulu (selain ON DELETE CASCADE) agar bebas orphan
        if (historyUuid.isNotEmpty && isValidUuid(historyUuid)) {
          debugPrint('[History] deleting analysis_recommendations for history_id=$historyUuid...');
          await sbClient
              .from('analysis_recommendations')
              .delete()
              .eq('history_id', historyUuid)
              .eq('user_id', authUserId);
        }

        // Hapus baris induk analysis_history milik user aktif
        debugPrint('[History] deleting analysis_history id=$historyUuid (analysis_id=$cleanId)...');
        await sbClient
            .from('analysis_history')
            .delete()
            .eq('id', historyUuid)
            .eq('user_id', authUserId);

        // Hapus file foto hanya jika berada di dalam folder {auth.uid()}/ milik user aktif
        if (isValidUserStoragePath(photoPath, authUserId)) {
          try {
            debugPrint('[History] deleting storage photo: analysis-images/$photoPath...');
            await sbClient.storage.from('analysis-images').remove([photoPath!]);
            debugPrint('[History] storage photo deleted: analysis-images/$photoPath');
          } catch (storageErr) {
            debugPrint(
              '[History] Peringatan gagal hapus objek Storage ($photoPath): $storageErr',
            );
          }
        }

        if (effectiveEmail.isNotEmpty) {
          AnalysisHistoryStore.deleteSession(effectiveEmail, cleanId);
        }
        debugPrint(
          '[History] history deleted: historyId=$historyUuid, analysisId=$cleanId',
        );
        return true;
      } on PostgrestException catch (e) {
        _lastHistoryError =
            'Gagal menghapus riwayat di Supabase [${e.code ?? '-'}]: ${e.message}';
        debugPrint('[History] PostgrestException deleteHistory -> $_lastHistoryError');
        return false;
      } catch (e, st) {
        _lastHistoryError = 'Gagal menghapus riwayat di Supabase: $e';
        debugPrint('[History] Exception deleteHistory -> $e\n$st');
        return false;
      }
    }

    // 2. Fallback transisi ke penyimpanan lokal + Local Dart Backend (saat Supabase belum dikonfigurasi)
    bool deletedLocally = false;
    if (cleanEmail.isNotEmpty) {
      deletedLocally = AnalysisHistoryStore.deleteSession(cleanEmail, cleanId);
    }

    bool deletedRemote = false;
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 2);
      final req = await client.deleteUrl(
        Uri.parse('$localBackendUrl/history?id=${Uri.encodeComponent(cleanId)}'),
      );
      final res = await req.close();
      await res.drain<void>();
      if (res.statusCode == 200) {
        deletedRemote = true;
      }
    } catch (_) {}

    return deletedLocally || deletedRemote;
  }

  /// 6A. Midtrans Sandbox: Buat Tagihan Pembayaran Premium melalui Edge Function `create-payment`
  /// Mendukung paket `bulanan` (Rp19.000) / `lifetime` (Rp49.000) dan 6 metode pembayaran Midtrans.
  static Future<Map<String, dynamic>> createMidtransSandboxPayment({
    required String planCode,
    required String paymentMethod,
  }) async {
    final cleanPlan = planCode.trim().toLowerCase();
    final cleanMethod = paymentMethod.trim().toLowerCase();

    if (!MidtransPaymentCatalog.isSupportedPlanCode(cleanPlan)) {
      return {
        'success': false,
        'message': 'Paket langganan tidak valid.',
      };
    }
    if (!MidtransPaymentCatalog.isSupportedMethodCode(cleanMethod)) {
      return {
        'success': false,
        'message': 'Metode pembayaran tidak didukung.',
      };
    }

    final sbClient = SupabaseConfig.clientOrNull;
    if (sbClient == null || sbClient.auth.currentSession == null) {
      return {
        'success': false,
        'message':
            'Sesi login Supabase tidak aktif. Masuk kembali dengan akun Supabase untuk membuat tagihan Midtrans Sandbox.',
      };
    }

    try {
      final fnRes = await sbClient.functions.invoke(
        'create-payment',
        body: {
          'plan_code': cleanPlan,
          'payment_method': cleanMethod,
        },
      );
      final dynamic data = fnRes.data;
      final Map<String, dynamic> decoded = data is Map
          ? Map<String, dynamic>.from(data)
          : (data is String && data.trim().isNotEmpty
              ? Map<String, dynamic>.from(jsonDecode(data) as Map)
              : <String, dynamic>{});

      if (fnRes.status == 200 && decoded['success'] == true) {
        return {
          'success': true,
          'mode': decoded['mode'] ?? 'sandbox',
          'orderId': decoded['order_id']?.toString() ?? '',
          'planCode': decoded['plan_code']?.toString() ?? cleanPlan,
          'planName': decoded['plan_name']?.toString() ?? '',
          'paymentMethod': decoded['payment_method']?.toString() ?? cleanMethod,
          'paymentMethodLabel': decoded['payment_method_label']?.toString() ??
              MidtransPaymentCatalog.findMethod(cleanMethod).label,
          'amount': (decoded['amount'] as num?)?.toInt() ??
              MidtransPaymentCatalog.findPlan(cleanPlan).amount,
          'snapToken': decoded['snap_token']?.toString() ?? '',
          'redirectUrl': decoded['redirect_url']?.toString() ?? '',
        };
      }

      return {
        'success': false,
        'message': decoded['message']?.toString() ??
            'Gagal membuat tagihan Midtrans Sandbox (HTTP ${fnRes.status}).',
      };
    } catch (e) {
      debugPrint('[ApiService.createMidtransSandboxPayment] Error: $e');
      return {
        'success': false,
        'message':
            'Gagal menghubungi server pembayaran Midtrans. Pastikan Edge Function create-payment sudah di-deploy.',
      };
    }
  }

  /// 6B. Midtrans Sandbox: Cek Status Tagihan Pembayaran via Edge Function `check-payment`
  static Future<Map<String, dynamic>> checkMidtransPaymentStatus({
    required String orderId,
  }) async {
    final cleanOrderId = orderId.trim();
    if (cleanOrderId.isEmpty) {
      return {
        'success': false,
        'status': 'pending',
        'isPremium': false,
        'message': 'Order ID tidak valid.',
      };
    }

    final sbClient = SupabaseConfig.clientOrNull;
    if (sbClient == null || sbClient.auth.currentSession == null) {
      return {
        'success': false,
        'status': 'pending',
        'isPremium': false,
        'message': 'Sesi login Supabase tidak aktif.',
      };
    }

    try {
      final fnRes = await sbClient.functions.invoke(
        'check-payment',
        body: {'order_id': cleanOrderId},
      );
      final dynamic data = fnRes.data;
      final Map<String, dynamic> decoded = data is Map
          ? Map<String, dynamic>.from(data)
          : (data is String && data.trim().isNotEmpty
              ? Map<String, dynamic>.from(jsonDecode(data) as Map)
              : <String, dynamic>{});

      if (fnRes.status == 200 && decoded['success'] == true) {
        return {
          'success': true,
          'orderId': decoded['order_id']?.toString() ?? cleanOrderId,
          'status': decoded['status']?.toString() ?? 'pending',
          'isPremium': decoded['is_premium'] == true,
          'premiumExpiresAt': decoded['premium_expires_at']?.toString(),
          'paymentMethod': decoded['payment_method']?.toString(),
        };
      }

      return {
        'success': false,
        'status': 'pending',
        'isPremium': false,
        'message': decoded['message']?.toString() ??
            'Gagal mengecek status pembayaran (HTTP ${fnRes.status}).',
      };
    } catch (e) {
      debugPrint('[ApiService.checkMidtransPaymentStatus] Error: $e');
      return {
        'success': false,
        'status': 'pending',
        'isPremium': false,
        'message':
            'Gagal mengecek status ke Midtrans. Periksa koneksi internet dan coba lagi.',
      };
    }
  }

  /// 6C. Fase 8: Aktivasi Premium Tervalidasi Server via Edge Function `activate-premium`
  /// (Client tidak pernah boleh mengubah `profiles.is_premium` secara langsung).
  static Future<bool> unlockPremium(dynamic userIdentifier) async {
    final email = userIdentifier is String ? userIdentifier : 'yumna@gmail.com';

    // A. Supabase Edge Function `activate-premium` (Utama)
    final sbClient = SupabaseConfig.clientOrNull;
    if (sbClient != null && sbClient.auth.currentSession != null) {
      try {
        final fnRes = await sbClient.functions.invoke('activate-premium');
        final dynamic data = fnRes.data;
        final Map<String, dynamic> decoded = data is Map
            ? Map<String, dynamic>.from(data)
            : (data is String && data.trim().isNotEmpty
                ? Map<String, dynamic>.from(jsonDecode(data) as Map)
                : <String, dynamic>{});
        return fnRes.status == 200 && decoded['success'] == true;
      } catch (_) {
        return false;
      }
    }

    // B. Fallback transisi ke Local Dart Backend (saat Supabase belum dikonfigurasi)
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 2);
      final req = await client.postUrl(
        Uri.parse('$localBackendUrl/premium/unlock'),
      );
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      req.add(utf8.encode(jsonEncode({'email': email})));
      final res = await req.close();
      if (res.statusCode == 200) {
        return true;
      }
    } catch (_) {}

    return false;
  }

  /// Helper pemetaan baris `public.products` + nested `public.shades` ke format katalog aplikasi.
  static Map<String, dynamic> mapSupabaseProductRow(Map<String, dynamic> row) {
    final rawShades = (row['shades'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    rawShades.sort((a, b) {
      final aOrder = (a['sort_order'] as num?)?.toInt() ?? 0;
      final bOrder = (b['sort_order'] as num?)?.toInt() ?? 0;
      return aOrder.compareTo(bOrder);
    });

    final mappedShades = rawShades.map((s) {
      final hStr = (s['color_hex'] as String? ?? '#B6634B')
          .trim()
          .replaceAll('#', '');
      final cHex = 0xFF000000 | (int.tryParse(hStr, radix: 16) ?? 0xB6634B);
      return <String, dynamic>{
        if (s['id'] != null) 'id': s['id'].toString(),
        'name': (s['name'] as String? ?? '').trim(),
        'hex': cHex,
        'skinTone': (s['skin_tone'] as String? ?? '').trim(),
        'undertone': (s['undertone'] as String? ?? '').trim(),
        'personalColor': (s['personal_color'] as String? ?? '').trim(),
      };
    }).toList();

    final firstShade = mappedShades.isNotEmpty ? mappedShades.first : null;
    final shadeName =
        (firstShade?['name'] as String?)?.isNotEmpty == true
            ? firstShade!['name'] as String
            : 'Universal';
    final colorHex = (firstShade?['hex'] as num?)?.toInt() ?? 0xFFB6634B;
    final priceNum = (row['price'] as num?)?.toInt() ?? 50000;
    final cat = (row['category'] as String? ?? 'Complexion').trim();
    final prodType = (row['product_type'] as String? ?? '').trim();
    final resolvedType = prodType.isNotEmpty
        ? prodType
        : (cat == 'Blush'
            ? 'blush'
            : cat == 'Eye Makeup'
                ? 'eyeshadow'
                : cat == 'Complexion'
                    ? 'cushion'
                    : 'lip');

    final name = (row['name'] as String? ?? '').trim();
    final brand = (row['brand'] as String? ?? '').trim();
    final rawShopee = (row['shopee_url'] as String? ?? '').trim();
    final rawTokopedia = (row['tokopedia_url'] as String? ?? '').trim();
    final searchQuery = Uri.encodeComponent('$brand $name'.trim());

    return <String, dynamic>{
      'id': (row['id'] ?? 'prod-${row['legacy_id'] ?? 0}').toString(),
      if (row['legacy_id'] != null) 'legacyId': (row['legacy_id'] as num).toInt(),
      'name': name,
      'brand': brand,
      'shade': shadeName,
      if (firstShade?['id'] != null) 'shadeId': firstShade!['id'].toString(),
      'shadeHex': colorHex,
      'price': priceNum,
      'priceLabel': 'Rp${_formatThousand(priceNum)}',
      'category': cat,
      'type': resolvedType,
      'description': (row['description'] as String? ?? '').trim().isNotEmpty
          ? (row['description'] as String).trim()
          : 'Produk kecantikan pilihan.',
      'whyMatch': '',
      'imageName': (row['image_url'] as String? ?? '').trim(),
      'allShades': mappedShades,
      'shopeeUrl': rawShopee.isNotEmpty
          ? rawShopee
          : 'https://shopee.co.id/search?keyword=$searchQuery',
      'tokopediaUrl': rawTokopedia.isNotEmpty
          ? rawTokopedia
          : 'https://www.tokopedia.com/search?st=product&q=$searchQuery',
    };
  }

  /// Mengambil katalog produk aktif langsung dari Supabase tanpa menelan exception,
  /// digunakan oleh `saveHistory` untuk menjamin `product_id` & `shade_id` berupa UUID asli.
  static Future<List<Map<String, dynamic>>> _fetchSupabaseCatalogStrict(
    SupabaseClient sbClient,
  ) async {
    final rows = await sbClient
        .from('products')
        .select(
          'id, legacy_id, name, brand, category, product_type, description, '
          'price, shopee_url, tokopedia_url, image_url, '
          'shades(id, name, color_hex, skin_tone, undertone, personal_color, sort_order)',
        )
        .eq('is_active', true)
        .order('legacy_id', ascending: true);

    return (rows as List)
        .whereType<Map>()
        .map((item) => mapSupabaseProductRow(Map<String, dynamic>.from(item)))
        .toList();
  }

  /// 7. Fase 4: Ambil Katalog Produk (`public.products` + `public.shades` -> Local Dart Backend -> `kCatalogProducts`)
  static Future<List<Map<String, dynamic>>> fetchProducts({
    String? category,
    String? undertone,
    int? maxBudget,
  }) async {
    // A. Supabase Cloud (`public.products` + `public.shades`) — Utama
    final sbClient = SupabaseConfig.clientOrNull;
    if (sbClient != null) {
      try {
        var query = sbClient
            .from('products')
            .select(
              'id, legacy_id, name, brand, category, product_type, description, '
              'price, shopee_url, tokopedia_url, image_url, '
              'shades(id, name, color_hex, skin_tone, undertone, personal_color, sort_order)',
            )
            .eq('is_active', true);

        if (category != null && category.isNotEmpty && category != 'Semua') {
          query = query.eq('category', category);
        }
        if (maxBudget != null) {
          query = query.lte('price', maxBudget);
        }

        final rows = await query.order('legacy_id', ascending: true);
        final mapped = <Map<String, dynamic>>[];

        for (final item in (rows as List).whereType<Map>()) {
          final product = mapSupabaseProductRow(Map<String, dynamic>.from(item));
          if (undertone != null && undertone.isNotEmpty) {
            final shades = (product['allShades'] as List? ?? const []);
            final match = shades.any((s) {
              final u = (s['undertone'] as String? ?? '').toLowerCase();
              final st = (s['skinTone'] as String? ?? '').toLowerCase();
              return u.contains(undertone.toLowerCase()) ||
                  st.contains(undertone.toLowerCase());
            });
            if (!match && shades.isNotEmpty) continue;
          }
          mapped.add(product);
        }

        if (mapped.isNotEmpty) {
          return mapped;
        }
      } catch (e, st) {
        debugPrint('[Catalog] Gagal memuat products dari Supabase: $e\n$st');
      }
    }

    // B. Fallback transisi ke Local Dart Backend (db.json)
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 2);
      final queryParams = <String, String>{};
      if (category != null && category.isNotEmpty && category != 'Semua') {
        queryParams['category'] = category;
      }
      if (undertone != null && undertone.isNotEmpty) {
        queryParams['undertone'] = undertone;
      }
      if (maxBudget != null) {
        queryParams['maxPrice'] = maxBudget.toString();
      }
      final uri = Uri.parse('$localBackendUrl/products')
          .replace(queryParameters: queryParams.isEmpty ? null : queryParams);
      final req = await client.getUrl(uri);
      final res = await req.close();
      if (res.statusCode == 200) {
        final body = await res.transform(utf8.decoder).join();
        final decoded = jsonDecode(body) as Map<String, dynamic>;
        final prods = decoded['products'] as List?;
        if (prods != null && prods.isNotEmpty) {
          return prods.cast<Map<String, dynamic>>();
        }
      }
    } catch (_) {}

    // C. Fallback ke Katalog Lengkap Lokal
    return kCatalogProducts;
  }

  /// 8. Fase 9: Cek status Admin langsung dari `public.profiles` di server (tidak pernah dari email client).
  static Future<bool> isCurrentUserAdmin() async {
    final sbClient = SupabaseConfig.clientOrNull;
    final currentUser = sbClient?.auth.currentUser;
    if (sbClient == null || currentUser == null) return false;

    try {
      final row = await sbClient
          .from('profiles')
          .select('role')
          .eq('id', currentUser.id)
          .maybeSingle();
      return row != null && row['role'] == 'admin';
    } catch (_) {
      return false;
    }
  }

  /// 8b. Fase 9: Operasi Admin — Tambah Produk (Divalidasi server-side oleh RLS `public.is_admin()`).
  static Future<Map<String, dynamic>> adminCreateProduct(
    Map<String, dynamic> payload,
  ) async {
    final sbClient = SupabaseConfig.clientOrNull;
    if (sbClient == null || sbClient.auth.currentSession == null) {
      return {
        'success': false,
        'message': 'Operasi admin memerlukan sesi Supabase yang aktif.',
      };
    }
    try {
      final inserted =
          await sbClient.from('products').insert(payload).select().single();
      return {
        'success': true,
        'product': mapSupabaseProductRow(Map<String, dynamic>.from(inserted)),
      };
    } on PostgrestException catch (e) {
      return {
        'success': false,
        'message': e.code == '42501'
            ? 'Akses ditolak: hanya akun admin yang dapat menambah produk.'
            : e.message,
      };
    } catch (_) {
      return {
        'success': false,
        'message': 'Gagal menambah produk ke server.',
      };
    }
  }

  /// 8c. Fase 9: Operasi Admin — Perbarui Produk (Divalidasi server-side oleh RLS `public.is_admin()`).
  static Future<Map<String, dynamic>> adminUpdateProduct(
    String productId,
    Map<String, dynamic> updates,
  ) async {
    final sbClient = SupabaseConfig.clientOrNull;
    if (sbClient == null || sbClient.auth.currentSession == null) {
      return {
        'success': false,
        'message': 'Operasi admin memerlukan sesi Supabase yang aktif.',
      };
    }
    try {
      final updated = await sbClient
          .from('products')
          .update(updates)
          .eq('id', productId)
          .select()
          .single();
      return {
        'success': true,
        'product': mapSupabaseProductRow(Map<String, dynamic>.from(updated)),
      };
    } on PostgrestException catch (e) {
      return {
        'success': false,
        'message': e.code == '42501'
            ? 'Akses ditolak: hanya akun admin yang dapat mengubah produk.'
            : e.message,
      };
    } catch (_) {
      return {
        'success': false,
        'message': 'Gagal memperbarui produk di server.',
      };
    }
  }

  /// 8d. Fase 9: Operasi Admin — Hapus Produk (Divalidasi server-side oleh RLS `public.is_admin()`).
  static Future<Map<String, dynamic>> adminDeleteProduct(
    String productId,
  ) async {
    final sbClient = SupabaseConfig.clientOrNull;
    if (sbClient == null || sbClient.auth.currentSession == null) {
      return {
        'success': false,
        'message': 'Operasi admin memerlukan sesi Supabase yang aktif.',
      };
    }
    try {
      await sbClient.from('products').delete().eq('id', productId);
      return {'success': true};
    } on PostgrestException catch (e) {
      return {
        'success': false,
        'message': e.code == '42501'
            ? 'Akses ditolak: hanya akun admin yang dapat menghapus produk.'
            : e.message,
      };
    } catch (_) {
      return {
        'success': false,
        'message': 'Gagal menghapus produk di server.',
      };
    }
  }

  static String _formatThousand(int number) {
    final str = number.toString();
    final buffer = StringBuffer();
    int count = 0;
    for (int i = str.length - 1; i >= 0; i--) {
      buffer.write(str[i]);
      count++;
      if (count % 3 == 0 && i > 0) {
        buffer.write('.');
      }
    }
    return buffer.toString().split('').reversed.join('');
  }
}
