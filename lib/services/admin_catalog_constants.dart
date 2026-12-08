import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';

/// Konstanta resmi, pemetaan kategori, label Personal Color Matching,
/// dan validator upload foto untuk Admin Panel BYOU.
///
/// Seluruh label mengikuti nilai aktual yang digunakan oleh:
/// - `public.products` (`category` & `product_type` CHECK constraint)
/// - `public.shades` (`skin_tone`, `undertone`, `personal_color`, `color_hex`)
/// - `ProductMatchingHelper.scoreShadeForAnalysis()` & model AI BYOU.
class AdminCatalogConstants {
  AdminCatalogConstants._();

  /// Bucket Supabase Storage khusus foto katalog produk & shade yang diunggah Admin.
  static const String catalogImagesBucket = 'catalog-images';

  /// Batas maksimal ukuran file foto katalog (5 MB).
  static const int maxPhotoSizeBytes = 5 * 1024 * 1024;

  /// Kategori resmi di `public.products.category` (sesuai CHECK constraint DB).
  static const List<String> officialCategories = [
    'Complexion',
    'Blush',
    'Lip Product',
    'Eye Makeup',
  ];

  /// Label ramah tampilan untuk kategori produk di Admin UI.
  static String categoryDisplayLabel(String dbCategory) {
    switch (dbCategory.trim()) {
      case 'Lip Product':
        return 'Lip (Lip Product)';
      default:
        return dbCategory.trim();
    }
  }

  /// Pemetaan wajib `category` -> `product_type` sesuai CHECK constraint `public.products`.
  static String productTypeForCategory(String category) {
    switch (category.trim()) {
      case 'Complexion':
        return 'cushion';
      case 'Blush':
        return 'blush';
      case 'Eye Makeup':
        return 'eyeshadow';
      case 'Lip Product':
      default:
        return 'lip';
    }
  }

  /// Label resmi Skin Tone di `public.shades.skin_tone` & output AI BYOU.
  static const List<String> skinToneOptions = [
    'Light',
    'Medium',
    'Deep',
  ];

  /// Label resmi Undertone di `public.shades.undertone` & `ProductMatchingHelper`.
  static const List<String> undertoneOptions = [
    'Warm',
    'Neutral',
    'Cool',
  ];

  /// Label resmi Personal Color (4 musim BYOU) di `public.shades.personal_color`.
  /// Kompatibel baik untuk output AI bentuk panjang (`Warm Autumn`) maupun pendek (`Autumn`)
  /// pada `ProductMatchingHelper._matchesTokenOrSubstring`.
  static const List<String> personalColorOptions = [
    'Warm Spring',
    'Cool Summer',
    'Warm Autumn',
    'Cool Winter',
  ];

  /// Preset palet warna bantu untuk memudahkan input `color_hex` shade.
  static const List<Map<String, String>> presetShadeColors = [
    {'label': 'Light Ivory', 'hex': '#F3D5C3'},
    {'label': 'Warm Sand', 'hex': '#DCB695'},
    {'label': 'Natural Beige', 'hex': '#CCA380'},
    {'label': 'Soft Peach', 'hex': '#DE876B'},
    {'label': 'Rose Mauve', 'hex': '#B86B79'},
    {'label': 'Plum Berry', 'hex': '#9C3D61'},
    {'label': 'Warm Terracotta', 'hex': '#B6634B'},
    {'label': 'Ruby Red', 'hex': '#A02534'},
    {'label': 'Cool Taupe', 'hex': '#8E7B82'},
    {'label': 'Deep Cocoa', 'hex': '#6B483B'},
  ];

  static final RegExp _hexColorRegex = RegExp(r'^#[0-9A-Fa-f]{6}$');

  /// Memvalidasi format kode warna `#RRGGBB` sesuai CHECK constraint `public.shades.color_hex`.
  static bool isValidHexColor(String value) {
    return _hexColorRegex.hasMatch(value.trim());
  }

  /// Menormalkan input hex warna menjadi `#RRGGBB` huruf kapital.
  static String normalizeHexColor(String raw, {String fallback = '#B6634B'}) {
    final cleaned = raw.trim().toUpperCase();
    final withHash = cleaned.startsWith('#') ? cleaned : '#$cleaned';
    if (isValidHexColor(withHash)) return withHash;
    return fallback;
  }

  /// Mengubah string `#RRGGBB` menjadi objek [Color] Flutter.
  static Color colorFromHex(String? raw, {Color fallback = const Color(0xFFB6634B)}) {
    if (raw == null || raw.trim().isEmpty) return fallback;
    final cleaned = raw.trim().replaceFirst('#', '');
    final parsed = int.tryParse(cleaned, radix: 16);
    if (parsed == null || cleaned.length != 6) return fallback;
    return Color(0xFF000000 | parsed);
  }

  /// Memecah string CSV (`"Light, Medium"`) menjadi daftar token bersih unik.
  static List<String> parseCsvTokens(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    final seen = <String>{};
    final result = <String>[];
    for (final part in raw.split(',')) {
      final trimmed = part.trim();
      if (trimmed.isEmpty) continue;
      final lower = trimmed.toLowerCase();
      if (seen.add(lower)) {
        // Samakan kapitalisasi dengan opsi resmi bila cocok
        final canonical = _findCanonicalToken(trimmed);
        result.add(canonical ?? trimmed);
      }
    }
    return result;
  }

  static String? _findCanonicalToken(String token) {
    final lower = token.trim().toLowerCase();
    for (final list in const [
      skinToneOptions,
      undertoneOptions,
      personalColorOptions,
    ]) {
      for (final opt in list) {
        if (opt.toLowerCase() == lower) return opt;
      }
    }
    return null;
  }

  /// Menggabungkan pilihan multi-select menjadi format CSV standar BYOU (`"Light, Medium"`),
  /// menjaga urutan kanonis serta mempertahankan token tambahan lama jika ada.
  static String joinCsvTokens(
    Iterable<String> selected,
    List<String> canonicalOrder,
  ) {
    final normalizedMap = <String, String>{};
    for (final s in selected) {
      final t = s.trim();
      if (t.isNotEmpty) {
        normalizedMap[t.toLowerCase()] = _findCanonicalToken(t) ?? t;
      }
    }
    final ordered = <String>[];
    final usedKeys = <String>{};
    for (final canon in canonicalOrder) {
      final key = canon.toLowerCase();
      if (normalizedMap.containsKey(key)) {
        ordered.add(canon);
        usedKeys.add(key);
      }
    }
    for (final entry in normalizedMap.entries) {
      if (!usedKeys.contains(entry.key)) {
        ordered.add(entry.value);
      }
    }
    return ordered.join(', ');
  }

  /// Memvalidasi byte file gambar (format JPEG/PNG/WEBP via magic bytes & ukuran <= 5 MB).
  /// Mengembalikan `null` jika valid, atau pesan error Bahasa Indonesia jika ditolak.
  static ({
    bool isValid,
    String? errorMessage,
    String contentType,
    String extension,
  }) validateCatalogPhotoBytes(Uint8List bytes, {String? fileName}) {
    if (bytes.isEmpty) {
      return (
        isValid: false,
        errorMessage: 'File foto kosong atau gagal dibaca dari perangkat.',
        contentType: '',
        extension: '',
      );
    }
    if (bytes.length > maxPhotoSizeBytes) {
      final sizeMb = (bytes.length / (1024 * 1024)).toStringAsFixed(2);
      return (
        isValid: false,
        errorMessage:
            'Ukuran foto ($sizeMb MB) melebihi batas maksimal 5 MB. Pilih foto yang lebih kecil.',
        contentType: '',
        extension: '',
      );
    }

    // PNG: 89 50 4E 47 0D 0A 1A 0A
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return (
        isValid: true,
        errorMessage: null,
        contentType: 'image/png',
        extension: 'png',
      );
    }

    // WEBP: RIFF....WEBP
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return (
        isValid: true,
        errorMessage: null,
        contentType: 'image/webp',
        extension: 'webp',
      );
    }

    // JPEG: FF D8 FF
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return (
        isValid: true,
        errorMessage: null,
        contentType: 'image/jpeg',
        extension: 'jpg',
      );
    }

    return (
      isValid: false,
      errorMessage:
          'Format file tidak didukung. Gunakan gambar berformat JPG, PNG, atau WEBP.',
      contentType: '',
      extension: '',
    );
  }

  /// Mengekstrak object path internal pada bucket `catalog-images` dari public URL Supabase.
  /// Mengembalikan `null` jika URL berasal dari CDN eksternal (mis. Guardian/Shopify)
  /// atau bucket lain, sehingga sistem tidak pernah menghapus URL eksternal.
  static String? extractCatalogStorageObjectPath(
    String? rawUrl, {
    String? supabaseBaseUrl,
  }) {
    final url = (rawUrl ?? '').trim();
    if (url.isEmpty) return null;
    const markerPublic = '/storage/v1/object/public/$catalogImagesBucket/';
    const markerSign = '/storage/v1/object/sign/$catalogImagesBucket/';

    if (supabaseBaseUrl != null && supabaseBaseUrl.trim().isNotEmpty) {
      final base = supabaseBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
      if (!url.startsWith(base)) return null;
    }

    int idx = url.indexOf(markerPublic);
    int prefixLen = markerPublic.length;
    if (idx < 0) {
      idx = url.indexOf(markerSign);
      prefixLen = markerSign.length;
    }
    if (idx < 0) return null;

    var objectPath = url.substring(idx + prefixLen);
    final qIdx = objectPath.indexOf('?');
    if (qIdx >= 0) {
      objectPath = objectPath.substring(0, qIdx);
    }
    objectPath = Uri.decodeFull(objectPath).trim();
    if (objectPath.isEmpty || objectPath.contains('..') || objectPath.startsWith('/')) {
      return null;
    }
    return objectPath;
  }

  /// Mengecek apakah pengguna berstatus Premium aktif berdasarkan data profil terverifikasi backend.
  static bool isVerifiedActivePremium({
    required bool isPremiumFlag,
    String? premiumExpiresAt,
    DateTime? now,
  }) {
    if (!isPremiumFlag) return false;
    final rawExp = (premiumExpiresAt ?? '').trim();
    if (rawExp.isEmpty) {
      // NULL pada premium_expires_at dengan is_premium=true berarti paket Lifetime aktif
      return true;
    }
    final exp = DateTime.tryParse(rawExp);
    if (exp == null) return false;
    return exp.isAfter(now ?? DateTime.now());
  }
}
