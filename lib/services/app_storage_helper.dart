import 'dart:io';
import 'package:flutter/foundation.dart';

/// Helper terpusat untuk resolusi direktori penyimpanan lokal aplikasi
/// (session, tier akun, dan riwayat/foto analisis) dengan fallback aman.
class AppStorageHelper {
  static String? baseDirOverrideForTest;

  /// Mengembalikan direktori persisten yang dapat ditulis oleh aplikasi.
  static Directory? getAppDirectory() {
    if (kIsWeb) return null;

    if (baseDirOverrideForTest != null && baseDirOverrideForTest!.isNotEmpty) {
      try {
        final dir = Directory(baseDirOverrideForTest!);
        if (!dir.existsSync()) {
          dir.createSync(recursive: true);
        }
        return dir;
      } catch (_) {}
    }

    try {
      final tempDir = Directory.systemTemp;
      if (Platform.isAndroid) {
        final filesDir = Directory('${tempDir.parent.path}/files');
        if (!filesDir.existsSync()) {
          filesDir.createSync(recursive: true);
        }
        if (_isDirectoryWritable(filesDir)) {
          return filesDir;
        }
      }
      if (_isDirectoryWritable(tempDir)) {
        return tempDir;
      }
    } catch (_) {}

    try {
      return Directory.systemTemp;
    } catch (_) {
      return null;
    }
  }

  /// Mengembalikan referensi [File] di dalam direktori penyimpanan aplikasi.
  static File? getAppFile(String fileName) {
    final dir = getAppDirectory();
    if (dir == null) return null;
    return File('${dir.path}/$fileName');
  }

  /// Menyimpan foto profil lokal per email agar tetap persisten antar sesi.
  static Future<String?> saveProfilePhoto({
    required String email,
    required Uint8List bytes,
  }) async {
    if (kIsWeb || bytes.isEmpty) return null;
    final dir = getAppDirectory();
    if (dir == null) return null;
    try {
      final safe = email
          .trim()
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9_-]'), '_');
      final folder = Directory('${dir.path}/profile-photos');
      if (!folder.existsSync()) {
        folder.createSync(recursive: true);
      }
      final file = File('${folder.path}/$safe.jpg');
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } catch (_) {
      return null;
    }
  }

  /// Mencari path foto profil lokal milik [email] jika tersedia.
  static String? getProfilePhotoPath(String email) {
    if (kIsWeb || email.trim().isEmpty) return null;
    final dir = getAppDirectory();
    if (dir == null) return null;
    final safe = email
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_-]'), '_');
    final file = File('${dir.path}/profile-photos/$safe.jpg');
    return file.existsSync() ? file.path : null;
  }

  /// Memindahkan file foto profil lokal ketika email akun diubah.
  static String? migrateProfilePhoto(String oldEmail, String newEmail) {
    if (kIsWeb) return null;
    final oldPath = getProfilePhotoPath(oldEmail);
    if (oldPath == null) return null;
    final dir = getAppDirectory();
    if (dir == null) return null;
    try {
      final safeNew = newEmail
          .trim()
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9_-]'), '_');
      final newPath = '${dir.path}/profile-photos/$safeNew.jpg';
      if (oldPath != newPath) {
        final f = File(oldPath);
        if (f.existsSync()) {
          f.renameSync(newPath);
        }
      }
      return newPath;
    } catch (_) {
      return oldPath;
    }
  }

  /// Menghapus foto profil lokal milik [email] (saat Hapus Akun).
  static void deleteProfilePhoto(String email) {
    final path = getProfilePhotoPath(email);
    if (path == null) return;
    try {
      final f = File(path);
      if (f.existsSync()) {
        f.deleteSync();
      }
    } catch (_) {}
  }

  static bool _isDirectoryWritable(Directory dir) {
    try {
      final probe = File(
        '${dir.path}/.cocokin_probe_${DateTime.now().microsecondsSinceEpoch}',
      );
      probe.writeAsStringSync('ok');
      if (probe.existsSync()) {
        probe.deleteSync();
      }
      return true;
    } catch (_) {
      return false;
    }
  }
}
