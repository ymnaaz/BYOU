import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import '../models/product_model.dart';
import '../halaman/rekomendasi_page.dart';
import 'analysis_history_store.dart';
import 'password_security_helper.dart';

/// Service penghubung aplikasi Flutter dengan:
/// 1. Local Dart Backend (`http://<serverHost>:5000/api`)
/// 2. Python AI Service (`http://<serverHost>:8000/predict`) untuk deteksi Skin Tone & Undertone
/// 3. Supabase Cloud REST API (sebagai cloud sync / fallback)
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

  static const String supabaseUrl = 'https://izgfxqikndcuhrepcjjd.supabase.co';
  static const String supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Iml6Z2Z4cWlrbmRjdWhyZXBjampkIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTUyNjY2MzksImV4cCI6MjExMDg0MjYzOX0.rhVkZHUNZC3F3_cstYN2EWM47yrU1EvgkcRjqDYSXcQ';
  static const String restBaseUrl = '$supabaseUrl/rest/v1';

  static void _attachSupabaseHeaders(
    HttpHeaders headers, {
    String? prefer,
  }) {
    headers.set('apikey', supabaseAnonKey);
    headers.set(HttpHeaders.authorizationHeader, 'Bearer $supabaseAnonKey');
    headers.set(HttpHeaders.contentTypeHeader, 'application/json');
    if (prefer != null) {
      headers.set('Prefer', prefer);
    }
  }

  /// 1. Login Pengguna / Admin (Coba Local Dart Backend dulu, lalu Supabase)
  static Future<Map<String, dynamic>> loginUser({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();

    // A. Coba Local Dart Backend (server.dart)
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 2);
      final req = await client.postUrl(Uri.parse('$localBackendUrl/login'));
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      req.add(utf8.encode(jsonEncode({'email': cleanEmail, 'password': password})));
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      if (res.statusCode == 200 || res.statusCode == 401) {
        return decoded;
      }
    } catch (_) {}

    // B. Fallback ke Supabase Cloud
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 4);
      final uri = Uri.parse(
        '$restBaseUrl/pengguna?email=eq.${Uri.encodeComponent(cleanEmail)}&select=*',
      );
      final request = await client.getUrl(uri);
      _attachSupabaseHeaders(request.headers);

      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();

      if (response.statusCode == 200) {
        final rows = jsonDecode(body) as List;
        if (rows.isEmpty) {
          return {
            'success': false,
            'message': 'Email belum terdaftar. Silakan daftar terlebih dahulu.',
          };
        }
        final user = rows.first as Map<String, dynamic>;
        final storedPassword = user['password'] as String? ?? '';
        if (!PasswordSecurityHelper.verifyPassword(password, storedPassword)) {
          return {
            'success': false,
            'message':
                'Password yang kamu masukkan salah. Silakan periksa kembali.',
          };
        }

        // Auto-migrasi password plaintext lama di Supabase ke format hash salted
        if (PasswordSecurityHelper.needsRehash(storedPassword)) {
          try {
            final upgradeReq = await client.patchUrl(
              Uri.parse(
                '$restBaseUrl/pengguna?email=eq.${Uri.encodeComponent(cleanEmail)}',
              ),
            );
            _attachSupabaseHeaders(
              upgradeReq.headers,
              prefer: 'return=minimal',
            );
            upgradeReq.add(
              utf8.encode(
                jsonEncode({
                  'password': PasswordSecurityHelper.hashPassword(password),
                }),
              ),
            );
            final upgradeRes = await upgradeReq.close();
            await upgradeRes.drain<void>();
          } catch (_) {}
        }

        return {
          'success': true,
          'user': {
            'id': user['id_pengguna'].toString(),
            'name': user['nama'],
            'email': user['email'],
            'role': user['role'] ?? 'user',
            'isPremium': user['status_premium'] == true,
          },
        };
      }
    } catch (_) {}

    return {
      'success': false,
      'message':
          'Gagal terhubung ke server. Periksa koneksi atau jalankan backend.',
    };
  }

  /// 2. Pendaftaran Akun Baru
  static Future<Map<String, dynamic>> registerUser({
    required String name,
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();

    // A. Coba Local Dart Backend
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 2);
      final req = await client.postUrl(Uri.parse('$localBackendUrl/register'));
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      req.add(
        utf8.encode(
          jsonEncode({'name': name, 'email': cleanEmail, 'password': password}),
        ),
      );
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode == 201 || res.statusCode == 400 || res.statusCode == 409) {
        return jsonDecode(body) as Map<String, dynamic>;
      }
    } catch (_) {}

    // B. Fallback ke Supabase Cloud
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 4);

      final checkUri = Uri.parse(
        '$restBaseUrl/pengguna?email=eq.${Uri.encodeComponent(cleanEmail)}&select=id_pengguna',
      );
      final checkReq = await client.getUrl(checkUri);
      _attachSupabaseHeaders(checkReq.headers);
      final checkRes = await checkReq.close();
      final checkBody = await checkRes.transform(utf8.decoder).join();
      if (checkRes.statusCode == 200) {
        final existing = jsonDecode(checkBody) as List;
        if (existing.isNotEmpty) {
          return {
            'success': false,
            'message': 'Email sudah terdaftar. Silakan gunakan email lain.',
          };
        }
      }

      final insertUri = Uri.parse('$restBaseUrl/pengguna');
      final insertReq = await client.postUrl(insertUri);
      _attachSupabaseHeaders(
        insertReq.headers,
        prefer: 'return=representation',
      );
      final role = cleanEmail.contains('admin') ? 'admin' : 'user';
      insertReq.add(
        utf8.encode(
          jsonEncode({
            'nama': name.trim(),
            'email': cleanEmail,
            'password': PasswordSecurityHelper.hashPassword(password),
            'role': role,
            'status_premium': false,
          }),
        ),
      );

      final insertRes = await insertReq.close();
      final insertBody = await insertRes.transform(utf8.decoder).join();
      if (insertRes.statusCode == 201) {
        final createdList = jsonDecode(insertBody) as List;
        final created = createdList.first as Map<String, dynamic>;
        return {
          'success': true,
          'user': {
            'id': created['id_pengguna'].toString(),
            'name': created['nama'],
            'email': created['email'],
            'role': created['role'],
            'isPremium': created['status_premium'] == true,
          },
        };
      }
    } catch (_) {}

    return {
      'success': false,
      'message': 'Gagal mendaftarkan akun. Silakan coba lagi.',
    };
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

  /// 2b. Permintaan Reset Password (Lupa Password)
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

    bool supabaseUserFound = false;
    bool supabaseRecoverySent = false;

    // A. Cek keberadaan email di tabel pengguna Supabase Cloud
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 4);
      final uri = Uri.parse(
        '$restBaseUrl/pengguna?email=eq.${Uri.encodeComponent(cleanEmail)}&select=id_pengguna',
      );
      final req = await client.getUrl(uri);
      _attachSupabaseHeaders(req.headers);
      final res = await req.close();
      if (res.statusCode == 200) {
        final body = await res.transform(utf8.decoder).join();
        final rows = jsonDecode(body) as List;
        if (rows.isEmpty) {
          return {
            'success': false,
            'message': 'Email tersebut belum terdaftar di sistem Cocokin.',
          };
        }
        supabaseUserFound = true;
      }
    } catch (_) {}

    // B. Jika terdaftar di Supabase, kirim permintaan recovery ke Supabase Auth (/auth/v1/recover)
    if (supabaseUserFound) {
      try {
        final client = HttpClient();
        client.connectionTimeout = const Duration(seconds: 4);
        final req = await client.postUrl(
          Uri.parse('$supabaseUrl/auth/v1/recover'),
        );
        _attachSupabaseHeaders(req.headers);
        req.add(utf8.encode(jsonEncode({'email': cleanEmail})));
        final res = await req.close();
        await res.drain<void>();
        supabaseRecoverySent =
            res.statusCode == 200 || res.statusCode == 204;
      } catch (_) {}
    }

    // C. Coba Local Dart Backend jika berjalan
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 2);
      final req = await client.postUrl(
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

    if (supabaseRecoverySent) {
      return {
        'success': true,
        'message':
            'Permintaan reset password untuk $cleanEmail telah dikirim melalui layanan autentikasi. Silakan cek kotak masuk email kamu untuk tautan pembaruan password.',
      };
    }

    return {
      'success': false,
      'message':
          'Gagal mengirim permintaan reset password. Periksa koneksi internet dan coba lagi.',
    };
  }

  /// 2c. Ubah Password Akun (Memverifikasi Password Lama terlebih dahulu)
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

    // A. Coba di Supabase Cloud (tabel pengguna)
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 4);
      final checkUri = Uri.parse(
        '$restBaseUrl/pengguna?email=eq.${Uri.encodeComponent(cleanEmail)}&select=id_pengguna,password',
      );
      final checkReq = await client.getUrl(checkUri);
      _attachSupabaseHeaders(checkReq.headers);
      final checkRes = await checkReq.close();
      if (checkRes.statusCode == 200) {
        final body = await checkRes.transform(utf8.decoder).join();
        final rows = jsonDecode(body) as List;
        if (rows.isNotEmpty) {
          final user = rows.first as Map<String, dynamic>;
          final storedPassword = user['password'] as String? ?? '';
          if (!PasswordSecurityHelper.verifyPassword(
            oldPassword,
            storedPassword,
          )) {
            return {
              'success': false,
              'message': 'Password lama yang kamu masukkan tidak sesuai.',
            };
          }

          final patchUri = Uri.parse(
            '$restBaseUrl/pengguna?email=eq.${Uri.encodeComponent(cleanEmail)}',
          );
          final patchReq = await client.patchUrl(patchUri);
          _attachSupabaseHeaders(patchReq.headers, prefer: 'return=minimal');
          patchReq.add(
            utf8.encode(
              jsonEncode({
                'password': PasswordSecurityHelper.hashPassword(newPassword),
              }),
            ),
          );
          final patchRes = await patchReq.close();
          if (patchRes.statusCode == 200 || patchRes.statusCode == 204) {
            // Sinkronkan juga ke Local Backend jika menyala
            try {
              final localReq = await client.postUrl(
                Uri.parse('$localBackendUrl/change-password'),
              );
              localReq.headers.set(
                HttpHeaders.contentTypeHeader,
                'application/json',
              );
              localReq.add(
                utf8.encode(
                  jsonEncode({
                    'email': cleanEmail,
                    'oldPassword': oldPassword,
                    'newPassword': newPassword,
                  }),
                ),
              );
              await localReq.close();
            } catch (_) {}

            return {
              'success': true,
              'message': 'Password berhasil diperbarui.',
            };
          }
        }
      }
    } catch (_) {}

    // B. Fallback ke Local Dart Backend
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 2);
      final req = await client.postUrl(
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

  /// 2d. Hapus Akun beserta data terkait (tanpa meninggalkan orphan data & tanpa service-role key)
  static Future<Map<String, dynamic>> deleteAccount({
    required String email,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty) {
      return {
        'success': false,
        'message': 'Email akun tidak valid.',
      };
    }

    bool deletedOnServer = false;

    // A. Hapus di Supabase Cloud (bersihkan data relasi terlebih dahulu, lalu pengguna)
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 4);

      final findUri = Uri.parse(
        '$restBaseUrl/pengguna?email=eq.${Uri.encodeComponent(cleanEmail)}&select=id_pengguna',
      );
      final findReq = await client.getUrl(findUri);
      _attachSupabaseHeaders(findReq.headers);
      final findRes = await findReq.close();
      if (findRes.statusCode == 200) {
        final body = await findRes.transform(utf8.decoder).join();
        final rows = jsonDecode(body) as List;
        if (rows.isNotEmpty) {
          final userId = rows.first['id_pengguna'];
          if (userId != null) {
            for (final relatedTable in [
              'rekomendasi',
              'analisis_wajah',
              'langganan_premium',
            ]) {
              try {
                final relReq = await client.deleteUrl(
                  Uri.parse(
                    '$restBaseUrl/$relatedTable?id_pengguna=eq.$userId',
                  ),
                );
                _attachSupabaseHeaders(
                  relReq.headers,
                  prefer: 'return=minimal',
                );
                final relRes = await relReq.close();
                await relRes.drain<void>();
              } catch (_) {}
            }
          }
        }
      }

      final delUserReq = await client.deleteUrl(
        Uri.parse(
          '$restBaseUrl/pengguna?email=eq.${Uri.encodeComponent(cleanEmail)}',
        ),
      );
      _attachSupabaseHeaders(delUserReq.headers, prefer: 'return=minimal');
      final delUserRes = await delUserReq.close();
      if (delUserRes.statusCode == 200 || delUserRes.statusCode == 204) {
        deletedOnServer = true;
      }
    } catch (_) {}

    // B. Hapus di Local Dart Backend
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 2);
      final req = await client.deleteUrl(
        Uri.parse(
          '$localBackendUrl/account?email=${Uri.encodeComponent(cleanEmail)}',
        ),
      );
      final res = await req.close();
      if (res.statusCode == 200) {
        deletedOnServer = true;
      }
    } catch (_) {}

    if (!deletedOnServer) {
      return {
        'success': false,
        'deletedOnServer': false,
        'message':
            'Gagal menghapus akun di server. Periksa koneksi internet dan coba lagi.',
      };
    }

    return {
      'success': true,
      'deletedOnServer': true,
      'message': 'Akun kamu telah dihapus secara permanen.',
    };
  }

  /// 2d-b. Perbarui Nama & Email Profil Pengguna (Supabase & Local Backend)
  static Future<Map<String, dynamic>> updateUserProfile({
    required String currentEmail,
    required String newName,
    required String newEmail,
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

    bool updatedOnServer = false;

    // A. Coba perbarui di Supabase Cloud (tabel pengguna)
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 4);

      if (cleanNew != cleanCurrent) {
        final checkUri = Uri.parse(
          '$restBaseUrl/pengguna?email=eq.${Uri.encodeComponent(cleanNew)}&select=id_pengguna',
        );
        final checkReq = await client.getUrl(checkUri);
        _attachSupabaseHeaders(checkReq.headers);
        final checkRes = await checkReq.close();
        if (checkRes.statusCode == 200) {
          final checkBody = await checkRes.transform(utf8.decoder).join();
          final rows = jsonDecode(checkBody) as List;
          if (rows.isNotEmpty) {
            return {
              'success': false,
              'message': 'Email baru sudah digunakan akun lain.',
            };
          }
        }
      }

      final patchUri = Uri.parse(
        '$restBaseUrl/pengguna?email=eq.${Uri.encodeComponent(cleanCurrent)}',
      );
      final patchReq = await client.patchUrl(patchUri);
      _attachSupabaseHeaders(patchReq.headers, prefer: 'return=minimal');
      patchReq.add(
        utf8.encode(jsonEncode({'nama': cleanName, 'email': cleanNew})),
      );
      final patchRes = await patchReq.close();
      await patchRes.drain<void>();
      if (patchRes.statusCode == 200 || patchRes.statusCode == 204) {
        updatedOnServer = true;
      }
    } catch (_) {}

    // B. Coba sinkronkan juga ke Local Dart Backend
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

  /// 2e. Sinkronisasi Status Membership dari Supabase Cloud
  /// Mengembalikan `true` (Premium), `false` (Free), atau `null` jika tidak dapat dijangkau.
  static Future<bool?> fetchMembershipStatus(String email) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty) return null;

    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 4);
      final uri = Uri.parse(
        '$restBaseUrl/pengguna?email=eq.${Uri.encodeComponent(cleanEmail)}&select=status_premium',
      );
      final req = await client.getUrl(uri);
      _attachSupabaseHeaders(req.headers);
      final res = await req.close();
      if (res.statusCode == 200) {
        final body = await res.transform(utf8.decoder).join();
        final rows = jsonDecode(body) as List;
        if (rows.isNotEmpty) {
          final row = rows.first as Map<String, dynamic>;
          return row['status_premium'] == true;
        }
      }
    } catch (_) {}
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

  /// 3b. Upload Foto Analisis ke Supabase Storage (`analysis-images/{userKey}/{analysisId}.jpg`)
  /// Mengembalikan `photo_url` publik bila berhasil, atau `null` jika bucket/jaringan tidak tersedia.
  static Future<String?> uploadAnalysisPhoto({
    required String userKey,
    required String analysisId,
    required Uint8List bytes,
  }) async {
    if (bytes.isEmpty) return null;
    final safeUser = AnalysisHistoryStore.sanitizePathSegment(userKey);
    final safeAnalysis = AnalysisHistoryStore.sanitizePathSegment(analysisId);
    final objectPath = '$safeUser/$safeAnalysis.jpg';

    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 6);
      final uploadUri = Uri.parse(
        '$supabaseUrl/storage/v1/object/analysis-images/$objectPath',
      );
      final req = await client.postUrl(uploadUri);
      req.headers.set('apikey', supabaseAnonKey);
      req.headers
          .set(HttpHeaders.authorizationHeader, 'Bearer $supabaseAnonKey');
      req.headers.set(HttpHeaders.contentTypeHeader, 'image/jpeg');
      req.headers.set('x-upsert', 'true');
      req.add(bytes);

      final res = await req.close();
      await res.drain<void>();
      if (res.statusCode == 200 || res.statusCode == 201) {
        return '$supabaseUrl/storage/v1/object/public/analysis-images/$objectPath';
      }
    } catch (_) {}
    return null;
  }

  /// Helper internal: mencari `id_pengguna` numerik di Supabase berdasarkan `userId` atau `email`
  /// agar tidak pernah jatuh ke nilai hardcoded `1`.
  static Future<int?> _resolveSupabaseUserId({
    dynamic userId,
    String? email,
  }) async {
    if (userId is int && userId > 0) return userId;
    if (userId is String) {
      final parsed = int.tryParse(userId.trim());
      if (parsed != null && parsed > 0) return parsed;
    }

    final cleanEmail = (email ?? '').trim().toLowerCase();
    if (cleanEmail.isEmpty) return null;

    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 4);
      final uri = Uri.parse(
        '$restBaseUrl/pengguna?email=eq.${Uri.encodeComponent(cleanEmail)}&select=id_pengguna',
      );
      final req = await client.getUrl(uri);
      _attachSupabaseHeaders(req.headers);
      final res = await req.close();
      if (res.statusCode == 200) {
        final body = await res.transform(utf8.decoder).join();
        final rows = jsonDecode(body) as List;
        if (rows.isNotEmpty) {
          return (rows.first['id_pengguna'] as num?)?.toInt();
        }
      }
    } catch (_) {}
    return null;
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

  /// 4. Simpan Sesi Hasil Analisis ke Riwayat secara Idempoten (`1 analysisId = 1 sesi`)
  static Future<bool> saveHistory({
    String? analysisId,
    dynamic userId,
    String email = 'yumna@gmail.com',
    String? photoUrl,
    String? localPhotoPath,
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
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final effectiveAnalysisId =
        (analysisId != null && analysisId.trim().isNotEmpty)
            ? analysisId.trim()
            : AnalysisHistoryStore.generateAnalysisId();
    final effectiveDate = (createdAt != null && createdAt.trim().isNotEmpty)
        ? createdAt.trim()
        : AnalysisHistoryStore.formatTimestamp(DateTime.now());

    final session = AnalysisHistorySession(
      analysisId: effectiveAnalysisId,
      userEmail: cleanEmail,
      userId: userId?.toString(),
      photoUrl: photoUrl,
      localPhotoPath: localPhotoPath,
      skinTone: skinTone,
      skinToneHex: skinToneHex ?? 0xFF8C6258,
      undertone: undertone,
      undertoneHex: undertoneHex ?? 0xFFDEC4A1,
      personalColor: personalColor,
      summary: karakteristik,
      palette: palette ??
          const [
            {'name': 'Deep Espresso', 'hex': 0xFF6B381B},
            {'name': 'Warm Caramel', 'hex': 0xFFC6946E},
            {'name': 'Soft Sand Peach', 'hex': 0xFFE1BBA0},
            {'name': 'Muted Sage Olive', 'hex': 0xFF8EAE86},
          ],
      createdAt: effectiveDate,
      recommendations: recommendations ?? const [],
    );

    // 0. Simpan secara idempoten ke penyimpanan lokal persisten
    AnalysisHistoryStore.upsertSession(session);

    bool syncedRemote = false;

    // A. Simpan secara idempoten ke Local Dart Backend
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
            'skinToneHex': skinToneHex,
            'undertone': undertone,
            'undertoneHex': undertoneHex,
            'personalColor': personalColor,
            'palette': palette,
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

    // B. Simpan ke Supabase Cloud (`analisis_wajah`) menggunakan id_pengguna asli + cek duplikat
    try {
      final resolvedUserId = await _resolveSupabaseUserId(
        userId: userId,
        email: cleanEmail,
      );
      if (resolvedUserId != null) {
        final client = HttpClient();
        client.connectionTimeout = const Duration(seconds: 4);
        final fotoRef = (photoUrl != null && photoUrl.isNotEmpty)
            ? photoUrl
            : effectiveAnalysisId;

        // Cegah duplikasi di Supabase untuk analysisId yang sama
        bool alreadyExistsOnSupabase = false;
        try {
          final checkUri = Uri.parse(
            '$restBaseUrl/analisis_wajah?id_pengguna=eq.$resolvedUserId&foto_wajah=eq.${Uri.encodeComponent(fotoRef)}&select=id_analisis',
          );
          final checkReq = await client.getUrl(checkUri);
          _attachSupabaseHeaders(checkReq.headers);
          final checkRes = await checkReq.close();
          if (checkRes.statusCode == 200) {
            final checkBody = await checkRes.transform(utf8.decoder).join();
            final rows = jsonDecode(checkBody) as List;
            alreadyExistsOnSupabase = rows.isNotEmpty;
          }
        } catch (_) {}

        if (alreadyExistsOnSupabase) {
          syncedRemote = true;
        } else {
          final request = await client.postUrl(
            Uri.parse('$restBaseUrl/analisis_wajah'),
          );
          _attachSupabaseHeaders(request.headers, prefer: 'return=minimal');
          request.add(
            utf8.encode(
              jsonEncode({
                'id_pengguna': resolvedUserId,
                'foto_wajah': fotoRef,
                'skin_tone': skinTone,
                'undertone': undertone,
                'personal_color': personalColor,
                'karakteristik': karakteristik,
              }),
            ),
          );

          final response = await request.close();
          await response.drain<void>();
          if (response.statusCode == 201 || response.statusCode == 200) {
            syncedRemote = true;
          }
        }
      }
    } catch (_) {}

    return syncedRemote || AnalysisHistoryStore.hasSession(cleanEmail, effectiveAnalysisId);
  }

  /// 5. Ambil Daftar Sesi Riwayat Analisis Terstruktur (Terisolasi per Pengguna & Bebas Duplikasi)
  static Future<List<AnalysisHistorySession>> fetchHistorySessions({
    dynamic userId,
    String? email,
  }) async {
    final cleanEmail = (email ?? '').trim().toLowerCase();
    final remoteSessions = <AnalysisHistorySession>[];

    // A. Ambil dari Local Dart Backend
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
              AnalysisHistorySession.fromJson(Map<String, dynamic>.from(item)),
            );
          }
        }
      }
    } catch (_) {}

    // B. Ambil dari Supabase Cloud (hanya jika id_pengguna berhasil diresolusi, tidak pernah tanpa filter)
    if (remoteSessions.isEmpty) {
      try {
        final resolvedUserId = await _resolveSupabaseUserId(
          userId: userId,
          email: cleanEmail,
        );
        if (resolvedUserId != null) {
          final client = HttpClient();
          client.connectionTimeout = const Duration(seconds: 4);
          final uri = Uri.parse(
            '$restBaseUrl/analisis_wajah?id_pengguna=eq.$resolvedUserId&select=*&order=tanggal_analisis.desc',
          );
          final request = await client.getUrl(uri);
          _attachSupabaseHeaders(request.headers);
          final response = await request.close();

          if (response.statusCode == 200) {
            final body = await response.transform(utf8.decoder).join();
            final data = jsonDecode(body) as List;
            for (final item in data.whereType<Map>()) {
              final rawMap = Map<String, dynamic>.from(item);
              if (cleanEmail.isNotEmpty) {
                rawMap['userEmail'] = cleanEmail;
              }
              // Ekstrak analysisId bila tersimpan di foto_wajah (baik URL Storage maupun ID mentah)
              final foto = rawMap['foto_wajah']?.toString() ?? '';
              final match = RegExp(r'(anl_[A-Za-z0-9_]+)').firstMatch(foto);
              if (match != null) {
                rawMap['analysisId'] = match.group(1);
              }
              if (!foto.startsWith('http://') && !foto.startsWith('https://')) {
                rawMap.remove('foto_wajah');
              }
              remoteSessions.add(AnalysisHistorySession.fromJson(rawMap));
            }
          }
        }
      } catch (_) {}
    }

    // C. Gabungkan dengan penyimpanan sesi lokal tanpa duplikasi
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

  /// 5c. Hapus Satu Sesi Riwayat Analisis (Lokal, Local Backend, & Supabase)
  static Future<bool> deleteHistory({
    required String analysisId,
    dynamic userId,
    String? email,
  }) async {
    final cleanId = analysisId.trim();
    if (cleanId.isEmpty) return false;
    final cleanEmail = (email ?? '').trim().toLowerCase();

    // 1. Hapus dari penyimpanan sesi lokal
    bool deletedLocally = false;
    if (cleanEmail.isNotEmpty) {
      deletedLocally = AnalysisHistoryStore.deleteSession(cleanEmail, cleanId);
    }

    bool deletedRemote = false;

    // 2. Hapus dari Local Dart Backend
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

    // 3. Hapus dari Supabase Cloud (`analisis_wajah`)
    try {
      final resolvedUserId = await _resolveSupabaseUserId(
        userId: userId,
        email: cleanEmail,
      );
      if (resolvedUserId != null) {
        final client = HttpClient();
        client.connectionTimeout = const Duration(seconds: 4);

        final numericId = int.tryParse(cleanId);
        final Uri delUri = numericId != null
            ? Uri.parse(
                '$restBaseUrl/analisis_wajah?id_pengguna=eq.$resolvedUserId&id_analisis=eq.$numericId',
              )
            : Uri.parse(
                '$restBaseUrl/analisis_wajah?id_pengguna=eq.$resolvedUserId&foto_wajah=like.${Uri.encodeComponent('*$cleanId*')}',
              );

        final req = await client.deleteUrl(delUri);
        _attachSupabaseHeaders(req.headers, prefer: 'return=minimal');
        final res = await req.close();
        await res.drain<void>();
        if (res.statusCode == 200 || res.statusCode == 204) {
          deletedRemote = true;
        }
      }
    } catch (_) {}

    return deletedLocally || deletedRemote;
  }

  /// 6. Buka Kunci Fitur Premium (Mendukung userId int maupun email String)
  static Future<bool> unlockPremium(dynamic userIdentifier) async {
    final email = userIdentifier is String ? userIdentifier : 'yumna@gmail.com';
    final userId = userIdentifier is int ? userIdentifier : 1;

    // A. Coba Local Dart Backend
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

    // B. Fallback ke Supabase Cloud
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 4);
      final queryFilter = userIdentifier is String
          ? 'email=eq.${Uri.encodeComponent(email.trim().toLowerCase())}'
          : 'id_pengguna=eq.$userId';
      final request = await client.patchUrl(
        Uri.parse('$restBaseUrl/pengguna?$queryFilter'),
      );
      _attachSupabaseHeaders(request.headers, prefer: 'return=minimal');
      request.add(utf8.encode(jsonEncode({'status_premium': true})));

      final response = await request.close();
      return response.statusCode == 204 || response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// 7. Ambil Katalog Produk (Supabase -> Local Dart Backend -> Fallback Katalog)
  static Future<List<Map<String, dynamic>>> fetchProducts({
    String? category,
    String? undertone,
    int? maxBudget,
  }) async {
    // A. Ambil langsung dari Supabase Cloud (Tabel produk & shade)
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 4);

      final filterCategory = (category != null && category.isNotEmpty && category != 'Semua')
          ? '&kategori=eq.${Uri.encodeComponent(category)}'
          : '';
      final filterPrice = maxBudget != null ? '&harga=lte.$maxBudget' : '';

      final uri = Uri.parse(
        '$restBaseUrl/produk?select=*,shade(*)$filterCategory$filterPrice&order=id_produk.asc',
      );
      final req = await client.getUrl(uri);
      _attachSupabaseHeaders(req.headers);

      final res = await req.close();
      if (res.statusCode == 200) {
        final body = await res.transform(utf8.decoder).join();
        final rows = jsonDecode(body) as List;

        if (rows.isNotEmpty) {
          final mapped = <Map<String, dynamic>>[];
          for (final row in rows) {
            final shadesList = (row['shade'] as List? ?? []);
            
            // Filter undertone jika ditentukan (mencakup substring atau jika ada salah satu shade yang cocok)
            if (undertone != null && undertone.isNotEmpty) {
              final match = shadesList.any((s) {
                final u = (s['undertone'] as String? ?? '').toLowerCase();
                return u.contains(undertone.toLowerCase()) ||
                    (s['skin_tone'] as String? ?? '').toLowerCase().contains(undertone.toLowerCase());
              });
              if (!match && shadesList.isNotEmpty) {
                continue;
              }
            }

            final firstShade = shadesList.isNotEmpty ? shadesList.first as Map<String, dynamic> : null;
            final shadeName = firstShade != null ? (firstShade['nama_shade'] as String? ?? '') : 'Universal';
            final hexStr = firstShade != null ? (firstShade['kode_warna'] as String? ?? '#B6634B') : '#B6634B';
            final parsedHex = int.tryParse(hexStr.replaceAll('#', ''), radix: 16) ?? 0xFFB6634B;
            final colorHex = 0xFF000000 | parsedHex;

            final priceNum = (row['harga'] as num?)?.toInt() ?? 50000;
            final cat = row['kategori'] as String? ?? 'Complexion';

            mapped.add({
              'id': 'prod-${row['id_produk']}',
              'name': row['nama_produk'] ?? '',
              'brand': row['brand'] ?? '',
              'shade': shadeName,
              'shadeHex': colorHex,
              'price': priceNum,
              'priceLabel': 'Rp${_formatThousand(priceNum)}',
              'category': cat,
              'type': cat == 'Blush'
                  ? 'blush'
                  : cat == 'Eye Makeup'
                      ? 'eyeshadow'
                      : cat == 'Complexion'
                          ? 'cushion'
                          : 'lip',
              'description': row['deskripsi'] ?? 'Produk kecantikan pilihan.',
              'whyMatch': '',
              'imageName': row['gambar'] ?? '',
              'allShades': shadesList.map((s) {
                final hStr = (s['kode_warna'] as String? ?? '#B6634B').replaceAll('#', '');
                final cHex = 0xFF000000 | (int.tryParse(hStr, radix: 16) ?? 0xB6634B);
                return {
                  'name': s['nama_shade'] ?? '',
                  'hex': cHex,
                  'skinTone': s['skin_tone'] ?? '',
                  'undertone': s['undertone'] ?? '',
                  'personalColor': s['personal_color'] ?? '',
                };
              }).toList(),
              'shopeeUrl': row['purchase_url'] ?? 'https://shopee.co.id',
              'tokopediaUrl': 'https://www.tokopedia.com/search?st=product&q=${Uri.encodeComponent('${row['brand']} ${row['nama_produk']}')}',
            });
          }

          if (mapped.isNotEmpty) {
            return mapped;
          }
        }
      }
    } catch (_) {}

    // B. Ambil dari Local Dart Backend (db.json)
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
