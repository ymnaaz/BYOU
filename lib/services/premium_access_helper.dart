import 'dart:convert';
import 'dart:io';
import 'app_storage_helper.dart';

/// Tipe akun pengguna COCOKIN.
enum AccountType {
  free,
  premium,
}

AccountType accountTypeFromString(String? value) {
  if (value != null && value.trim().toLowerCase() == 'premium') {
    return AccountType.premium;
  }
  return AccountType.free;
}

String accountTypeToString(AccountType type) {
  return type == AccountType.premium ? 'premium' : 'free';
}

/// Menentukan tipe akun efektif dengan prioritas:
/// 1. Status server Supabase ([remoteIsPremium]) jika server terjangkau (`!= null`)
/// 2. Penyimpanan lokal per email ([localTier]) jika server tidak terjangkau
/// 3. Sesi lokal aktif ([currentSessionType])
AccountType resolveMembershipAccountType({
  required bool? remoteIsPremium,
  required AccountType localTier,
  required AccountType currentSessionType,
}) {
  if (remoteIsPremium != null) {
    return remoteIsPremium ? AccountType.premium : AccountType.free;
  }
  if (localTier == AccountType.premium) {
    return AccountType.premium;
  }
  return currentSessionType;
}

/// Menerapkan batas akses rekomendasi produk berdasarkan [accountType].
///
/// - `premium`: mengembalikan seluruh produk sesuai urutan/ranking asli.
/// - `free`: membatasi maksimal [maxPerCategory] produk per kategori
///   dengan tetap mempertahankan urutan/ranking rekomendasi dari engine.
List<Map<String, dynamic>> filterProductsByAccountType(
  List<Map<String, dynamic>> rankedProducts, {
  required AccountType accountType,
  int maxPerCategory = 2,
}) {
  if (accountType == AccountType.premium) {
    return List<Map<String, dynamic>>.from(rankedProducts);
  }

  final Map<String, int> categoryCount = {};
  final List<Map<String, dynamic>> visibleProducts = [];

  for (final product in rankedProducts) {
    final category =
        (product['category'] as String? ?? 'Lainnya').trim().toLowerCase();
    final count = categoryCount[category] ?? 0;
    if (count < maxPerCategory) {
      visibleProducts.add(product);
      categoryCount[category] = count + 1;
    }
  }

  return visibleProducts;
}

/// Memeriksa apakah pengguna dengan [accountType] boleh mengakses [product]
/// berdasarkan daftar produk hasil ranking [rankedProducts].
///
/// Melindungi agar akun Free tidak dapat membuka produk ke-3 dst. secara langsung.
bool canAccessProduct(
  Map<String, dynamic> product,
  List<Map<String, dynamic>> rankedProducts, {
  required AccountType accountType,
  int maxPerCategory = 2,
}) {
  if (accountType == AccountType.premium) {
    return true;
  }

  final allowed = filterProductsByAccountType(
    rankedProducts,
    accountType: accountType,
    maxPerCategory: maxPerCategory,
  );

  final targetId = product['id']?.toString();
  if (targetId != null && targetId.isNotEmpty) {
    return allowed.any((item) => item['id']?.toString() == targetId);
  }

  final targetName = product['name']?.toString() ?? '';
  final targetBrand = product['brand']?.toString() ?? '';
  return allowed.any(
    (item) =>
        item['name']?.toString() == targetName &&
        item['brand']?.toString() == targetBrand,
  );
}

/// Penyimpanan lokal status akun (free / premium) per email pengguna.
///
/// Dipisahkan dari file session agar status Premium tetap bertahan
/// ketika user melakukan logout lalu login kembali (tanpa menyimpan password).
class AccountTierStorage {
  static File? _getStorageFile() {
    return AppStorageHelper.getAppFile('cocokin_account_tiers.json');
  }

  static Map<String, String> _readAll() {
    final file = _getStorageFile();
    if (file == null || !file.existsSync()) return {};
    try {
      final raw = file.readAsStringSync();
      if (raw.trim().isEmpty) return {};
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map(
          (key, value) => MapEntry(
            key.toString().trim().toLowerCase(),
            value.toString().trim().toLowerCase(),
          ),
        );
      }
    } catch (_) {}
    return {};
  }

  static AccountType getAccountType(
    String email, {
    bool serverIsPremium = false,
  }) {
    if (serverIsPremium) return AccountType.premium;
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty) return AccountType.free;
    final all = _readAll();
    return accountTypeFromString(all[cleanEmail]);
  }

  static void saveAccountType(String email, AccountType type) {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty) return;
    final file = _getStorageFile();
    if (file == null) return;
    try {
      final all = _readAll();
      all[cleanEmail] = accountTypeToString(type);
      file.writeAsStringSync(jsonEncode(all), flush: true);
    } catch (_) {}
  }

  static void removeAccountType(String email) {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty) return;
    final file = _getStorageFile();
    if (file == null || !file.existsSync()) return;
    try {
      final all = _readAll();
      if (all.remove(cleanEmail) != null) {
        file.writeAsStringSync(jsonEncode(all), flush: true);
      }
    } catch (_) {}
  }
}
