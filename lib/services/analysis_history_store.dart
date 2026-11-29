import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../models/product_model.dart';
import 'app_storage_helper.dart';
import 'product_matching_helper.dart';

/// Penyimpanan sesi Riwayat Analisis yang persisten & idempoten (`1 analysisId = 1 sesi`).
///
/// Menjamin:
/// - Setiap sesi analisis memiliki `analysisId` unik yang tidak menimpa sesi lama.
/// - Menyimpan ulang `analysisId` yang sama (2x, 10x, dst.) tetap menghasilkan 1 record.
/// - Foto analisis disimpan ke folder persisten (`analysis-images/<user>/<analysisId>.jpg`)
///   sebagai cadangan lokal selain URL Supabase Storage.
class AnalysisHistoryStore {
  static String? storageDirOverrideForTest;

  /// Membuat `analysis_id` unik sekali per sesi analisis.
  static String generateAnalysisId() {
    final nowMicros = DateTime.now().microsecondsSinceEpoch;
    final rand = Random.secure();
    final suffix = List.generate(
      4,
      (_) => rand.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    return 'anl_${nowMicros}_$suffix';
  }

  static String formatTimestamp(DateTime dt) {
    final local = dt.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  static Directory? _getBaseDir() {
    if (kIsWeb) return null;
    if (storageDirOverrideForTest != null &&
        storageDirOverrideForTest!.isNotEmpty) {
      final dir = Directory(storageDirOverrideForTest!);
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      return dir;
    }
    return AppStorageHelper.getAppDirectory();
  }

  static File? _getHistoryFile() {
    final baseDir = _getBaseDir();
    if (baseDir == null) return null;
    return File('${baseDir.path}/cocokin_analysis_history.json');
  }

  static String sanitizePathSegment(String input) {
    final cleaned = input
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_-]'), '_');
    return cleaned.isEmpty ? 'user' : cleaned;
  }

  /// Menyimpan salinan lokal foto analisis pada jalur konseptual:
  /// `analysis-images/{userKey}/{analysisId}.jpg`
  static Future<String?> saveLocalAnalysisPhoto({
    required String userKey,
    required String analysisId,
    required Uint8List bytes,
  }) async {
    if (kIsWeb || bytes.isEmpty) return null;
    final baseDir = _getBaseDir();
    if (baseDir == null) return null;
    try {
      final safeUser = sanitizePathSegment(userKey);
      final safeAnalysis = sanitizePathSegment(analysisId);
      final folder = Directory('${baseDir.path}/analysis-images/$safeUser');
      if (!folder.existsSync()) {
        folder.createSync(recursive: true);
      }
      final file = File('${folder.path}/$safeAnalysis.jpg');
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } catch (_) {
      return null;
    }
  }

  static Map<String, List<Map<String, dynamic>>> _readAllRaw() {
    final file = _getHistoryFile();
    if (file == null || !file.existsSync()) return {};
    try {
      final raw = file.readAsStringSync();
      if (raw.trim().isEmpty) return {};
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final result = <String, List<Map<String, dynamic>>>{};
        decoded.forEach((key, value) {
          if (value is List) {
            result[key.toString().trim().toLowerCase()] = value
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList();
          }
        });
        return result;
      }
    } catch (_) {}
    return {};
  }

  static void _writeAllRaw(Map<String, List<Map<String, dynamic>>> data) {
    final file = _getHistoryFile();
    if (file == null) return;
    try {
      file.writeAsStringSync(jsonEncode(data), flush: true);
    } catch (_) {}
  }

  /// Menyimpan sesi analisis secara idempoten (`1 analysisId = 1 record`).
  /// Mengembalikan `true` jika record baru dibuat, `false` jika record dengan
  /// `analysisId` yang sama sudah ada (diperbarui tanpa duplikasi).
  static bool upsertSession(AnalysisHistorySession session) {
    final cleanEmail = session.userEmail.trim().toLowerCase();
    if (cleanEmail.isEmpty) return false;
    final all = _readAllRaw();
    final list = all[cleanEmail] ?? <Map<String, dynamic>>[];

    final existingIdx = list.indexWhere(
      (item) =>
          (item['analysisId'] ?? item['id'])?.toString() == session.analysisId,
    );

    if (existingIdx != -1) {
      // Pertahankan metadata yang sudah terisi (mis. photoUrl / recommendations) jika update terbaru kosong
      final prev = AnalysisHistorySession.fromJson(list[existingIdx]);
      final merged = AnalysisHistorySession(
        analysisId: session.analysisId,
        userEmail: cleanEmail,
        userId: session.userId ?? prev.userId,
        photoUrl: session.photoUrl ?? prev.photoUrl,
        photoPath: session.photoPath ?? prev.photoPath,
        localPhotoPath: session.localPhotoPath ?? prev.localPhotoPath,
        skinTone: session.skinTone,
        skinToneHex: session.skinToneHex,
        undertone: session.undertone,
        undertoneHex: session.undertoneHex,
        personalColor: session.personalColor,
        summary: session.summary,
        palette: session.palette.isNotEmpty ? session.palette : prev.palette,
        createdAt: prev.createdAt.isNotEmpty ? prev.createdAt : session.createdAt,
        recommendations: session.recommendations.isNotEmpty
            ? session.recommendations
            : prev.recommendations,
      );
      list[existingIdx] = merged.toJson();
      all[cleanEmail] = list;
      _writeAllRaw(all);
      return false;
    }

    list.insert(0, session.toJson());
    all[cleanEmail] = list;
    _writeAllRaw(all);
    return true;
  }

  /// Mengambil daftar sesi riwayat milik satu pengguna tertentu saja.
  static List<AnalysisHistorySession> getSessionsForUser(String email) {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty) return [];
    final all = _readAllRaw();
    final rawList = all[cleanEmail] ?? const [];
    return rawList.map(AnalysisHistorySession.fromJson).toList();
  }

  /// Mengecek apakah `analysisId` sudah tersimpan untuk email tertentu.
  static bool hasSession(String email, String analysisId) {
    return getSessionsForUser(email)
        .any((s) => s.analysisId == analysisId);
  }

  /// Mengambil sesi analisis terbaru milik pengguna (berdasarkan urutan tersimpan / createdAt).
  static AnalysisHistorySession? getLatestSessionForUser(String email) {
    final sessions = getSessionsForUser(email);
    if (sessions.isEmpty) return null;
    final sorted = List<AnalysisHistorySession>.from(sessions)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return sorted.first;
  }

  /// Menghapus satu sesi riwayat milik pengguna (beserta file foto lokalnya).
  /// Mengembalikan `true` jika sesi ditemukan dan terhapus.
  static bool deleteSession(String email, String analysisId) {
    final cleanEmail = email.trim().toLowerCase();
    final cleanId = analysisId.trim();
    if (cleanEmail.isEmpty || cleanId.isEmpty) return false;

    final all = _readAllRaw();
    final list = all[cleanEmail];
    if (list == null || list.isEmpty) return false;

    final idx = list.indexWhere(
      (item) => (item['analysisId'] ?? item['id'])?.toString() == cleanId,
    );
    if (idx == -1) return false;

    final removed = AnalysisHistorySession.fromJson(list.removeAt(idx));
    all[cleanEmail] = list;
    _writeAllRaw(all);

    final localPath = removed.localPhotoPath;
    if (!kIsWeb && localPath != null && localPath.isNotEmpty) {
      try {
        final f = File(localPath);
        if (f.existsSync()) {
          f.deleteSync();
        }
      } catch (_) {}
    }

    return true;
  }

  /// Memindahkan riwayat lokal ke email baru saat pengguna mengubah email profil.
  static void migrateUserEmail(String oldEmail, String newEmail) {
    final cleanOld = oldEmail.trim().toLowerCase();
    final cleanNew = newEmail.trim().toLowerCase();
    if (cleanOld.isEmpty || cleanNew.isEmpty || cleanOld == cleanNew) return;
    final all = _readAllRaw();
    final oldList = all.remove(cleanOld);
    if (oldList == null || oldList.isEmpty) return;

    final existingNew = all[cleanNew] ?? <Map<String, dynamic>>[];
    for (final item in oldList) {
      item['userEmail'] = cleanNew;
      final id = (item['analysisId'] ?? item['id'])?.toString();
      final dup = existingNew.any(
        (e) => (e['analysisId'] ?? e['id'])?.toString() == id,
      );
      if (!dup) {
        existingNew.add(item);
      }
    }
    all[cleanNew] = existingNew;
    _writeAllRaw(all);
  }

  /// Menghapus seluruh riwayat & foto lokal milik pengguna (saat Hapus Akun).
  static void clearForUser(String email) {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty) return;
    final all = _readAllRaw();
    if (all.remove(cleanEmail) != null) {
      _writeAllRaw(all);
    }
    final baseDir = _getBaseDir();
    if (baseDir != null) {
      try {
        final userPhotoDir = Directory(
          '${baseDir.path}/analysis-images/${sanitizePathSegment(cleanEmail)}',
        );
        if (userPhotoDir.existsSync()) {
          userPhotoDir.deleteSync(recursive: true);
        }
      } catch (_) {}
    }
  }

  /// Membangun daftar referensi rekomendasi produk & shade untuk snapshot sesi analisis
  /// menggunakan scoring deterministik (+3 Personal Color, +2 Undertone, +2 Skin Tone).
  static List<AnalysisRecommendationRef> buildRecommendationRefs({
    required List<Map<String, dynamic>> catalog,
    required AnalysisResultModel analysis,
  }) {
    final evaluated = ProductMatchingHelper.evaluateCatalogProducts(
      catalog,
      analysis: analysis,
    );

    final refs = <AnalysisRecommendationRef>[];
    for (int i = 0; i < evaluated.length; i++) {
      final item = evaluated[i];
      final prodId = (item['id'] ?? '').toString();
      if (prodId.isEmpty) continue;
      refs.add(
        AnalysisRecommendationRef(
          productId: prodId,
          shadeId: item['shadeId']?.toString(),
          shadeName: (item['shade'] ?? 'Universal').toString(),
          shadeHex: (item['shadeHex'] as num?)?.toInt() ?? 0xFFB6634B,
          ranking: refs.length + 1,
          score: (item['matchScore'] as num?)?.toInt() ?? 0,
        ),
      );
    }
    return refs;
  }

  /// Menggabungkan daftar sesi dari server & lokal tanpa duplikasi berdasarkan `analysisId`.
  static List<AnalysisHistorySession> mergeAndDeduplicate({
    required List<AnalysisHistorySession> remoteSessions,
    required List<AnalysisHistorySession> localSessions,
  }) {
    final byId = <String, AnalysisHistorySession>{};

    // Masukkan lokal terlebih dahulu (punya localPhotoPath & recommendations yang kaya)
    for (final s in localSessions) {
      byId[s.analysisId] = s;
    }

    // Gabungkan dari remote tanpa menimpa field lokal yang tidak tersedia di remote
    for (final r in remoteSessions) {
      final existing = byId[r.analysisId];
      if (existing == null) {
        byId[r.analysisId] = r;
      } else {
        byId[r.analysisId] = AnalysisHistorySession(
          analysisId: existing.analysisId,
          userEmail:
              r.userEmail.isNotEmpty ? r.userEmail : existing.userEmail,
          userId: r.userId ?? existing.userId,
          photoUrl: r.photoUrl ?? existing.photoUrl,
          photoPath: r.photoPath ?? existing.photoPath,
          localPhotoPath: existing.localPhotoPath ?? r.localPhotoPath,
          skinTone: r.skinTone,
          skinToneHex: r.skinToneHex,
          undertone: r.undertone,
          undertoneHex: r.undertoneHex,
          personalColor: r.personalColor,
          summary: r.summary,
          palette: r.palette.isNotEmpty ? r.palette : existing.palette,
          createdAt:
              r.createdAt.isNotEmpty ? r.createdAt : existing.createdAt,
          recommendations: r.recommendations.isNotEmpty
              ? r.recommendations
              : existing.recommendations,
        );
      }
    }

    final merged = byId.values.toList();
    merged.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return merged;
  }
}
