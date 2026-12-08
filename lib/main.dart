import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'halaman/beranda_page.dart';
import 'halaman/auth_page.dart';
import 'halaman/kamera_page.dart';
import 'halaman/loading_page.dart';
import 'halaman/hasil_page.dart';
import 'halaman/rekomendasi_page.dart';
import 'halaman/detail_produk_page.dart';
import 'halaman/detail_riwayat_page.dart';
import 'halaman/riwayat_page.dart';
import 'halaman/profil_page.dart';
import 'halaman/premium_page.dart';
import 'halaman/admin_page.dart';
import 'models/product_model.dart';
import 'services/admin_data_service.dart';
import 'services/analysis_history_store.dart';
import 'services/api_service.dart';
import 'services/app_storage_helper.dart';
import 'services/premium_access_helper.dart';
import 'services/product_matching_helper.dart';
import 'services/supabase_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseConfig.initializeIfConfigured();
  runApp(const CocokinApp());
}

class CocokinColors {
  static const Color bgMain = Color(0xFFF7F3EE);
  static const Color bgSoftPink = Color(0xFFF2E5E2);
  static const Color bgCard = Color(0xFFFFFFFF);
  static const Color primaryMauve = Color(0xFF8D5B5B);
  static const Color textDark = Color(0xFF4A332D);
  static const Color textBody = Color(0xFF6E564F);
  static const Color textMuted = Color(0xFF9A847D);
  static const Color borderLight = Color(0xFFE4D7D0);
  static const Color borderCard = Color(0xFFD9C7BF);
}

class CocokinApp extends StatelessWidget {
  const CocokinApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BYOU',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: CocokinColors.bgMain,
        colorScheme: ColorScheme.fromSeed(
          seedColor: CocokinColors.primaryMauve,
          surface: CocokinColors.bgMain,
        ),
        useMaterial3: true,
      ),
      home: const MainMobileShell(),
    );
  }
}

class MainMobileShell extends StatefulWidget {
  const MainMobileShell({super.key});

  @override
  State<MainMobileShell> createState() => _MainMobileShellState();
}

class _MainMobileShellState extends State<MainMobileShell>
    with WidgetsBindingObserver {
  String currentPage = 'beranda';
  String _redirectAfterLogin = 'beranda';
  String _pageBeforeRekomendasi = 'beranda';
  String _pageBeforeRiwayat = 'profil';
  String _pageBeforePremium = 'hasil';
  String _pageBeforeDetailProduk = 'rekomendasi';
  int bottomNavIndex = 0;
  String? loggedInUser;
  String? loggedInEmail;
  String? loggedInUserId;
  String? loggedInProfilePhotoPath;
  AccountType accountType = AccountType.free;
  Map<String, dynamic> selectedProduct = kCatalogProducts.first;
  List<Map<String, dynamic>> _latestRankedProducts =
      ProductMatchingHelper.evaluateCatalogProducts(kCatalogProducts);
  final Map<String, Map<String, dynamic>> _selectedShadeByProductId = {};
  KameraCapturePayload? _capturedPayload;
  AnalysisHistorySession? _selectedHistorySession;

  bool get isPremiumUser => accountType == AccountType.premium;
  bool _isAdminUser = false;
  bool _isRefreshingAdminRole = false;
  AnalysisResultModel? _latestAnalysisResult;
  StreamSubscription<AuthState>? _authSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _restoreSessionState();
    _initSupabaseAuthListener();
    _restoreSupabaseAuthSession();
    if (_hasValidActiveSession) {
      _refreshMembershipFromSupabase();
      _refreshAdminRoleFromSupabase();
      if (_latestAnalysisResult == null) {
        _syncLatestAnalysisFromHistory();
      }
    }
  }

  /// Memastikan sesi pengguna benar-benar memiliki `auth.currentUser` yang valid
  /// apabila Supabase Cloud dikonfigurasi (`SupabaseConfig.clientOrNull != null`).
  bool get _hasValidActiveSession {
    final client = SupabaseConfig.clientOrNull;
    if (client != null) {
      return loggedInUser != null && client.auth.currentUser != null;
    }
    return loggedInUser != null;
  }

  void _initSupabaseAuthListener() {
    final client = SupabaseConfig.clientOrNull;
    if (client == null) return;
    _authSubscription = client.auth.onAuthStateChange.listen((data) {
      if (!mounted) return;
      if (data.event == AuthChangeEvent.signedOut && loggedInUser != null) {
        _clearSessionState();
        setState(() {
          _resetSessionLocalState(targetPage: 'beranda');
        });
      }
    });
  }

  /// Memulihkan atau menyinkronkan sesi pengguna aktif dari Supabase Auth SDK.
  /// Jika Supabase aktif namun `auth.currentUser == null`, bersihkan sesi lokal lama
  /// agar aplikasi tidak berjalan dalam state semu (tampak login di UI tetapi gagal RLS).
  Future<void> _restoreSupabaseAuthSession() async {
    final client = SupabaseConfig.clientOrNull;
    if (client == null) return;

    final currentSession = client.auth.currentSession;
    final currentUser = client.auth.currentUser;
    if (currentSession == null || currentUser == null) {
      if (loggedInUser != null) {
        debugPrint(
          '[History] Sesi lokal lama dibersihkan karena Supabase auth.currentUser == null.',
        );
        _clearSessionState();
        if (mounted) {
          setState(() {
            _resetSessionLocalState(targetPage: 'beranda');
          });
        }
      }
      return;
    }

    final profile = await ApiService.getCurrentSupabaseUserProfile();
    if (!mounted || profile == null) return;

    final id = (profile['id']?.toString() ?? '').trim();
    final name = (profile['name'] as String? ?? '').trim();
    final email = (profile['email'] as String? ?? '').trim().toLowerCase();
    final isPremium = profile['isPremium'] == true;
    final serverIsAdmin =
        (profile['role'] as String? ?? 'user').trim().toLowerCase() == 'admin';
    final resolvedType = isPremium ? AccountType.premium : AccountType.free;

    if (email.isNotEmpty) {
      AccountTierStorage.saveAccountType(email, resolvedType);
    }

    setState(() {
      loggedInUserId = id.isNotEmpty ? id : currentUser.id;
      loggedInUser = name.isNotEmpty ? name : loggedInUser;
      loggedInEmail = email.isNotEmpty ? email : loggedInEmail;
      loggedInProfilePhotoPath ??=
          email.isNotEmpty ? AppStorageHelper.getProfilePhotoPath(email) : null;
      accountType = resolvedType;
      _isAdminUser = serverIsAdmin;
      if (!_isAdminUser && currentPage == 'admin') {
        currentPage = 'beranda';
      }
    });
    debugPrint(
      '[AdminAuth] _restoreSupabaseAuthSession: uid=$loggedInUserId | role=${profile['role']} | _isAdminUser=$_isAdminUser | currentPage=$currentPage',
    );
    _saveSessionState();

    if (_latestAnalysisResult == null) {
      _syncLatestAnalysisFromHistory();
    }
  }

  /// Mengambil sesi analisis terbaru dari riwayat pengguna jika belum ada analisis aktif
  /// (misal saat baru login ulang atau setelah sesi aktif dihapus).
  Future<void> _syncLatestAnalysisFromHistory({bool forceLatest = false}) async {
    if (loggedInUser == null) return;
    final sessions = await ApiService.fetchHistorySessions(
      userId: loggedInUserId,
      email: _currentUserEmail,
    );
    if (!mounted || loggedInUser == null) return;

    final nextResult =
        sessions.isNotEmpty ? sessions.first.toAnalysisResult() : null;
    if (!forceLatest && _latestAnalysisResult != null) return;

    setState(() {
      _latestAnalysisResult = nextResult;
      _latestRankedProducts = ProductMatchingHelper.evaluateCatalogProducts(
        kCatalogProducts,
        analysis: _latestAnalysisResult,
      );
    });
    _saveSessionState();
  }

  /// Sinkronisasi status membership dengan prioritas:
  /// 1. Supabase Cloud -> 2. AccountTierStorage -> 3. Session lokal
  Future<void> _refreshMembershipFromSupabase() async {
    if (loggedInUser == null) return;
    final email = _currentUserEmail;
    final remoteIsPremium = await ApiService.fetchMembershipStatus(email);
    if (!mounted || loggedInUser == null) return;

    final localTier = AccountTierStorage.getAccountType(email);
    final AccountType resolved = resolveMembershipAccountType(
      remoteIsPremium: remoteIsPremium,
      localTier: localTier,
      currentSessionType: accountType,
    );

    // Jika server Supabase merespons, jadikan server sebagai sumber kebenaran
    // dan sinkronkan penyimpanan lokal mengikuti status server.
    if (remoteIsPremium != null) {
      AccountTierStorage.saveAccountType(email, resolved);
    }

    if (resolved != accountType) {
      setState(() {
        accountType = resolved;
      });
      _saveSessionState();
    }
  }

  /// Memverifikasi hak akses Admin langsung ke server (`public.profiles.role == 'admin'`).
  /// Tidak pernah disimpan ke file sesi lokal agar tidak dapat dimanipulasi dari client.
  Future<void> _refreshAdminRoleFromSupabase() async {
    if (loggedInUser == null || _isRefreshingAdminRole) return;
    _isRefreshingAdminRole = true;
    try {
      final verifiedAdmin =
          await AdminDataService.gateway.verifyCurrentUserIsAdmin();
      if (!mounted || loggedInUser == null) return;
      debugPrint(
        '[AdminAuth] _refreshAdminRoleFromSupabase: uid=$loggedInUserId | verifiedAdmin=$verifiedAdmin | prev=$_isAdminUser | page=$currentPage',
      );
      if (verifiedAdmin != _isAdminUser) {
        setState(() {
          _isAdminUser = verifiedAdmin;
          if (!_isAdminUser && currentPage == 'admin') {
            currentPage = 'beranda';
          }
        });
      }
    } finally {
      _isRefreshingAdminRole = false;
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _saveSessionState();
    }
  }

  File? _getSessionFile() {
    return AppStorageHelper.getAppFile('cocokin_session.json');
  }

  void _saveSessionState() {
    final file = _getSessionFile();
    if (file == null) return;
    try {
      final String persistedPage = currentPage == 'loading'
          ? 'hasil'
          : (currentPage == 'admin' ? 'profil' : currentPage);
      final payload = <String, dynamic>{
        'loggedInUser': loggedInUser,
        'loggedInEmail': loggedInEmail,
        'loggedInUserId': loggedInUserId,
        if (loggedInProfilePhotoPath != null)
          'loggedInProfilePhotoPath': loggedInProfilePhotoPath,
        'accountType': accountTypeToString(accountType),
        'isPremiumUser': isPremiumUser,
        'currentPage': persistedPage,
        'redirectAfterLogin': _redirectAfterLogin,
        'pageBeforeRekomendasi': _pageBeforeRekomendasi,
        'pageBeforeRiwayat': _pageBeforeRiwayat,
        'pageBeforePremium': _pageBeforePremium,
        'pageBeforeDetailProduk': _pageBeforeDetailProduk,
        'bottomNavIndex': bottomNavIndex,
        'selectedProduct': selectedProduct,
        if (_latestAnalysisResult != null)
          'latestAnalysisResult': _latestAnalysisResult!.toJson(),
        if (_selectedHistorySession != null)
          'selectedHistorySession': _selectedHistorySession!.toJson(),
      };
      file.writeAsStringSync(jsonEncode(payload), flush: true);
    } catch (_) {}
  }

  void _restoreSessionState() {
    final file = _getSessionFile();
    if (file == null || !file.existsSync()) return;
    try {
      final raw = file.readAsStringSync();
      if (raw.trim().isEmpty) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;

      final savedUser = decoded['loggedInUser'] as String?;
      loggedInUser = (savedUser != null && savedUser.trim().isNotEmpty)
          ? savedUser.trim()
          : null;
      final savedEmail = decoded['loggedInEmail'] as String?;
      loggedInEmail = (savedEmail != null && savedEmail.trim().isNotEmpty)
          ? savedEmail.trim().toLowerCase()
          : null;
      final savedUserId = decoded['loggedInUserId']?.toString();
      loggedInUserId = (savedUserId != null && savedUserId.trim().isNotEmpty)
          ? savedUserId.trim()
          : null;
      final savedPhoto = decoded['loggedInProfilePhotoPath'] as String?;
      loggedInProfilePhotoPath =
          (savedPhoto != null && savedPhoto.trim().isNotEmpty)
              ? savedPhoto.trim()
              : (loggedInEmail != null
                  ? AppStorageHelper.getProfilePhotoPath(loggedInEmail!)
                  : null);

      final savedTypeStr = decoded['accountType'] as String?;
      if (savedTypeStr != null) {
        accountType = accountTypeFromString(savedTypeStr);
      } else {
        accountType = decoded['isPremiumUser'] == true
            ? AccountType.premium
            : AccountType.free;
      }

      if (loggedInUser != null) {
        accountType = AccountTierStorage.getAccountType(
          _currentUserEmail,
          serverIsPremium: accountType == AccountType.premium,
        );
      }

      _redirectAfterLogin =
          decoded['redirectAfterLogin'] as String? ?? 'beranda';
      _pageBeforeRekomendasi =
          decoded['pageBeforeRekomendasi'] as String? ?? 'beranda';
      _pageBeforeRiwayat =
          decoded['pageBeforeRiwayat'] as String? ?? 'profil';
      _pageBeforePremium =
          decoded['pageBeforePremium'] as String? ?? 'hasil';
      _pageBeforeDetailProduk =
          decoded['pageBeforeDetailProduk'] as String? ?? 'rekomendasi';
      bottomNavIndex = (decoded['bottomNavIndex'] as num?)?.toInt() ?? 0;

      if (decoded['selectedProduct'] is Map) {
        final restoredProd =
            Map<String, dynamic>.from(decoded['selectedProduct'] as Map);
        if (restoredProd['allShades'] is List) {
          restoredProd['allShades'] = (restoredProd['allShades'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
        selectedProduct = restoredProd;
      }

      if (decoded['latestAnalysisResult'] is Map) {
        _latestAnalysisResult = AnalysisResultModel.fromJson(
          Map<String, dynamic>.from(decoded['latestAnalysisResult'] as Map),
        );
      } else {
        _latestAnalysisResult = null;
      }

      _latestRankedProducts = ProductMatchingHelper.evaluateCatalogProducts(
        kCatalogProducts,
        analysis: _latestAnalysisResult,
      );

      if (decoded['selectedHistorySession'] is Map) {
        _selectedHistorySession = AnalysisHistorySession.fromJson(
          Map<String, dynamic>.from(decoded['selectedHistorySession'] as Map),
        );
      }

      final savedPage = decoded['currentPage'] as String? ?? 'beranda';
      if (loggedInUser == null) {
        const protectedPages = {
          'kamera',
          'loading',
          'hasil',
          'riwayat',
          'detail_riwayat',
          'premium',
          'admin',
        };
        currentPage = protectedPages.contains(savedPage) ? 'beranda' : savedPage;
      } else {
        if (savedPage == 'admin') {
          currentPage = 'profil';
        } else if (savedPage == 'detail_riwayat' &&
            _selectedHistorySession == null) {
          currentPage = 'riwayat';
        } else if (savedPage == 'hasil' && _latestAnalysisResult == null) {
          currentPage = 'beranda';
        } else {
          currentPage = savedPage == 'loading' ? 'hasil' : savedPage;
        }
      }
    } catch (_) {}
  }

  void _clearSessionState() {
    final file = _getSessionFile();
    try {
      if (file != null && file.existsSync()) {
        file.deleteSync();
      }
    } catch (_) {}
  }

  String get _currentUserEmail {
    if (loggedInEmail != null && loggedInEmail!.isNotEmpty) {
      return loggedInEmail!;
    }
    return loggedInUser != null
        ? '${loggedInUser!.toLowerCase().replaceAll(' ', '')}@gmail.com'
        : 'yumna@gmail.com';
  }

  void _handleAuthSuccess(Map<String, dynamic> userData) {
    final userId = (userData['id']?.toString() ?? '').trim();
    final name = (userData['name'] as String? ?? '').trim();
    final email = (userData['email'] as String? ?? '').trim().toLowerCase();
    final serverIsPremium = userData['isPremium'] == true;
    final serverIsAdmin =
        (userData['role'] as String? ?? 'user').trim().toLowerCase() == 'admin';
    final effectiveEmail = email.isNotEmpty
        ? email
        : '${name.toLowerCase().replaceAll(' ', '')}@gmail.com';
    final resolvedType = AccountTierStorage.getAccountType(
      effectiveEmail,
      serverIsPremium: serverIsPremium,
    );

    if (resolvedType == AccountType.premium) {
      AccountTierStorage.saveAccountType(effectiveEmail, AccountType.premium);
    }

    setState(() {
      loggedInUser = name.isNotEmpty ? name : effectiveEmail.split('@').first;
      loggedInEmail = effectiveEmail;
      loggedInUserId = userId.isNotEmpty ? userId : null;
      loggedInProfilePhotoPath =
          AppStorageHelper.getProfilePhotoPath(effectiveEmail);
      accountType = resolvedType;
      _isAdminUser = serverIsAdmin;
      if (serverIsAdmin) {
        currentPage = 'admin';
      } else {
        currentPage = _redirectAfterLogin == 'admin'
            ? 'beranda'
            : _redirectAfterLogin;
      }
    });
    debugPrint(
      '[AdminAuth] _handleAuthSuccess: uid=$userId | role=${userData['role']} | _isAdminUser=$_isAdminUser | currentPage=$currentPage',
    );
    _saveSessionState();
    _refreshMembershipFromSupabase();
    _refreshAdminRoleFromSupabase();
    _syncLatestAnalysisFromHistory();
  }

  void _handleProfileUpdated(
    String newName,
    String newEmail,
    String? photoPath,
  ) {
    final oldEmail = _currentUserEmail;
    final cleanNewEmail = newEmail.trim().toLowerCase();
    String? resolvedPhotoPath = photoPath ?? loggedInProfilePhotoPath;

    if (cleanNewEmail.isNotEmpty && cleanNewEmail != oldEmail) {
      final currentTier = AccountTierStorage.getAccountType(
        oldEmail,
        serverIsPremium: accountType == AccountType.premium,
      );
      AccountTierStorage.saveAccountType(cleanNewEmail, currentTier);
      AccountTierStorage.removeAccountType(oldEmail);
      AnalysisHistoryStore.migrateUserEmail(oldEmail, cleanNewEmail);
      resolvedPhotoPath = photoPath ??
          AppStorageHelper.migrateProfilePhoto(oldEmail, cleanNewEmail);
    }

    setState(() {
      loggedInUser = newName.trim();
      loggedInEmail = cleanNewEmail;
      loggedInProfilePhotoPath = resolvedPhotoPath;
    });
    _saveSessionState();
  }

  void _useHistorySessionResult(AnalysisHistorySession session) {
    final nextAnalysis = session.toAnalysisResult();
    setState(() {
      _latestAnalysisResult = nextAnalysis;
      _latestRankedProducts = ProductMatchingHelper.evaluateCatalogProducts(
        kCatalogProducts,
        analysis: nextAnalysis,
      );
      _pageBeforeRekomendasi = currentPage;
      currentPage = 'rekomendasi';
    });
    _saveSessionState();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: CocokinColors.textDark,
        content: Text(
          AnalysisResultModel.isDeferredUndertoneValue(session.undertone)
              ? 'Menggunakan hasil analisis ${session.skinTone} • ${session.personalColor} sebagai acuan produk.'
              : 'Menggunakan hasil analisis ${session.skinTone} • ${session.undertone} sebagai acuan produk.',
          style: const TextStyle(fontSize: 12),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _handleHistorySessionDeleted(String deletedId) async {
    final bool wasSelected = _selectedHistorySession?.analysisId == deletedId;
    final bool wasActiveResult = _latestAnalysisResult?.analysisId == deletedId;

    setState(() {
      if (wasSelected) {
        _selectedHistorySession = null;
        if (currentPage == 'detail_riwayat') {
          currentPage = 'riwayat';
        }
      }
      if (wasActiveResult) {
        _latestAnalysisResult = null;
        _latestRankedProducts =
            ProductMatchingHelper.evaluateCatalogProducts(kCatalogProducts);
      }
    });
    _saveSessionState();

    if (wasActiveResult) {
      await _syncLatestAnalysisFromHistory(forceLatest: true);
    }
  }

  void _resetSessionLocalState({required String targetPage}) {
    loggedInUser = null;
    loggedInEmail = null;
    loggedInUserId = null;
    loggedInProfilePhotoPath = null;
    accountType = AccountType.free;
    _isAdminUser = false;
    _capturedPayload = null;
    _selectedHistorySession = null;
    _latestAnalysisResult = null;
    _latestRankedProducts =
        ProductMatchingHelper.evaluateCatalogProducts(kCatalogProducts);
    selectedProduct = kCatalogProducts.first;
    _redirectAfterLogin = 'beranda';
    _pageBeforeRekomendasi = 'beranda';
    _pageBeforeRiwayat = 'profil';
    _pageBeforePremium = 'hasil';
    _pageBeforeDetailProduk = 'rekomendasi';
    bottomNavIndex = 0;
    currentPage = targetPage;
  }

  void _handleLogout() {
    unawaited(ApiService.logoutUser());
    _clearSessionState();
    setState(() {
      _resetSessionLocalState(targetPage: 'beranda');
    });
  }

  Future<void> _handleDeleteAccount() async {
    final emailToDelete = _currentUserEmail;
    final res = await ApiService.deleteAccount(email: emailToDelete);
    if (res['success'] != true || res['deletedOnServer'] != true) {
      throw Exception(
        res['message'] as String? ??
            'Gagal menghapus akun di server. Periksa koneksi internet dan coba lagi.',
      );
    }
    AccountTierStorage.removeAccountType(emailToDelete);
    AnalysisHistoryStore.clearForUser(emailToDelete);
    AppStorageHelper.deleteProfilePhoto(emailToDelete);
    _clearSessionState();
    if (!mounted) return;
    setState(() {
      _resetSessionLocalState(targetPage: 'login');
    });
  }

  void _openPremiumPage() {
    if (loggedInUser == null) {
      _redirectAfterLogin = 'premium';
      navigateTo('login');
      return;
    }
    setState(() {
      if (currentPage != 'premium' &&
          currentPage != 'login' &&
          currentPage != 'daftar') {
        _pageBeforePremium = currentPage;
      }
      currentPage = 'premium';
    });
    _saveSessionState();
  }

  void _handleMidtransPaymentVerified() {
    AccountTierStorage.saveAccountType(_currentUserEmail, AccountType.premium);
    setState(() {
      accountType = AccountType.premium;
      currentPage = _pageBeforePremium;
    });
    _saveSessionState();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: CocokinColors.textDark,
        content: Text(
          'Pembayaran Midtrans Sandbox terverifikasi! BYOU Premium kini aktif.',
          style: TextStyle(fontSize: 12),
        ),
      ),
    );
  }

  Future<void> _performUpgradePremium() async {
    final bool isSupabaseActive = SupabaseConfig.clientOrNull != null;
    final bool upgraded = await ApiService.unlockPremium(_currentUserEmail);

    if (!mounted) return;
    if (isSupabaseActive && !upgraded) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFF9E3A3A),
          content: Text(
            'Gagal mengaktifkan Premium di server. Silakan periksa koneksi atau status pembayaranmu.',
            style: TextStyle(fontSize: 12),
          ),
        ),
      );
      return;
    }

    AccountTierStorage.saveAccountType(_currentUserEmail, AccountType.premium);
    setState(() {
      accountType = AccountType.premium;
      currentPage = _pageBeforePremium;
    });
    _saveSessionState();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: CocokinColors.textDark,
        content: Text(
          'Upgrade berhasil! Personal Color dan semua rekomendasi produk kini terbuka.',
          style: TextStyle(fontSize: 12),
        ),
      ),
    );
  }

  void navigateTo(String page) {
    final bool needsAuth = page == 'kamera' ||
        page == 'riwayat' ||
        page == 'detail_riwayat' ||
        page == 'admin';
    final bool hasValidAuth = _hasValidActiveSession;

    if (needsAuth && !hasValidAuth && loggedInUser != null) {
      debugPrint(
        '[History] Navigasi ke "$page" ditolak karena Supabase auth.currentUser == null; sesi lokal dibersihkan.',
      );
      _clearSessionState();
    }

    if (page == 'admin' && hasValidAuth && !_isAdminUser) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFF9E3A3A),
          content: Text(
            'Akses ditolak: halaman ini hanya dapat dibuka oleh Admin BYOU.',
            style: TextStyle(fontSize: 12),
          ),
        ),
      );
      return;
    }

    setState(() {
      if (page == 'rekomendasi' &&
          currentPage != 'rekomendasi' &&
          currentPage != 'detail_produk' &&
          currentPage != 'premium' &&
          currentPage != 'login' &&
          currentPage != 'daftar') {
        _pageBeforeRekomendasi = currentPage;
      }
      if (page == 'riwayat' &&
          currentPage != 'riwayat' &&
          currentPage != 'login' &&
          currentPage != 'daftar') {
        _pageBeforeRiwayat = currentPage;
      }

      if (needsAuth && !hasValidAuth) {
        if (loggedInUser != null) {
          _resetSessionLocalState(targetPage: 'login');
        }
        _redirectAfterLogin = page == 'detail_riwayat' ? 'riwayat' : page;
        currentPage = 'login';
      } else {
        currentPage = page;
      }
    });
    _saveSessionState();
  }

  void handleBack() {
    setState(() {
      if (currentPage == 'login' || currentPage == 'daftar') {
        currentPage = 'beranda';
        bottomNavIndex = 0;
      } else if (currentPage == 'kamera') {
        currentPage = 'beranda';
        bottomNavIndex = 0;
      } else if (currentPage == 'loading') {
        currentPage = 'kamera';
      } else if (currentPage == 'hasil') {
        currentPage = 'kamera';
      } else if (currentPage == 'riwayat') {
        currentPage = (_pageBeforeRiwayat == 'hasil') ? 'hasil' : 'profil';
      } else if (currentPage == 'detail_riwayat') {
        currentPage = 'riwayat';
      } else if (currentPage == 'carakerja') {
        currentPage = 'profil';
      } else if (currentPage == 'admin') {
        currentPage = 'profil';
      } else if (currentPage == 'premium') {
        currentPage = _pageBeforePremium;
      } else if (currentPage == 'rekomendasi') {
        if (_pageBeforeRekomendasi == 'hasil' ||
            _pageBeforeRekomendasi == 'riwayat' ||
            _pageBeforeRekomendasi == 'detail_riwayat') {
          currentPage = _pageBeforeRekomendasi;
        } else {
          currentPage = 'beranda';
          bottomNavIndex = 0;
        }
      } else if (currentPage == 'detail_produk') {
        currentPage = _pageBeforeDetailProduk == 'detail_riwayat'
            ? 'detail_riwayat'
            : 'rekomendasi';
      } else if (currentPage == 'profil') {
        currentPage = 'beranda';
        bottomNavIndex = 0;
      } else {
        currentPage = 'beranda';
        bottomNavIndex = 0;
      }
    });
    _saveSessionState();
  }

  String get _activeLandingTab {
    if (currentPage == 'carakerja') return 'carakerja';
    return 'beranda';
  }

  // AppBar Bersih Selayaknya Aplikasi HP (Dilengkapi Akses Riwayat & Tombol Keluar/Logout)
  Widget buildMobileAppBar() {
    final bool isLanding = currentPage == 'beranda';

    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: const BoxDecoration(
        color: CocokinColors.bgMain,
        border: Border(
          bottom: BorderSide(color: CocokinColors.borderLight, width: 1),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              if (!isLanding) ...[
                GestureDetector(
                  onTap: handleBack,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: CocokinColors.bgSoftPink,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 15,
                      color: CocokinColors.textDark,
                    ),
                  ),
                ),
              ],
              GestureDetector(
                onTap: () {
                  setState(() {
                    currentPage = 'beranda';
                    bottomNavIndex = 0;
                  });
                  _saveSessionState();
                },
                child: const Text(
                  'BYOU',
                  style: TextStyle(
                    fontFamily: 'Georgia',
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                    color: CocokinColors.primaryMauve,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
            ],
          ),
          if (isLanding)
            loggedInUser != null
                ? GestureDetector(
                    onTap: () => navigateTo('profil'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: CocokinColors.bgSoftPink,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        'Halo, $loggedInUser',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: CocokinColors.textBody,
                        ),
                      ),
                    ),
                  )
                : ElevatedButton(
                    onPressed: () {
                      _redirectAfterLogin = 'beranda';
                      navigateTo('login');
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: CocokinColors.primaryMauve,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      minimumSize: Size.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    child: const Text(
                      'Masuk',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  )
          else
            Text(
              _getPageTitle(),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: CocokinColors.textMuted,
              ),
            ),
        ],
      ),
    );
  }

  String _getPageTitle() {
    switch (currentPage) {
      case 'login':
        return 'Masuk Akun';
      case 'daftar':
        return 'Daftar Akun';
      case 'kamera':
        return 'Ambil Foto';
      case 'loading':
        return 'Proses Analisis';
      case 'hasil':
        return 'Hasil Analisis';
      case 'riwayat':
        return 'Riwayat Analisis';
      case 'detail_riwayat':
        return 'Detail Riwayat';
      case 'rekomendasi':
        return 'Rekomendasi';
      case 'detail_produk':
        return 'Detail Produk';
      case 'profil':
        return 'Akun Saya';
      case 'carakerja':
        return 'Cara Kerja';
      case 'premium':
        return 'BYOU Premium';
      case 'admin':
        return 'Admin Panel';
      default:
        return '';
    }
  }

  Widget _buildRiwayatPage() {
    return RiwayatPage(
      userEmail: _currentUserEmail,
      userId: loggedInUserId,
      accountType: accountType,
      activeAnalysisId: _latestAnalysisResult?.analysisId,
      onGoToRekomendasi: () => navigateTo('rekomendasi'),
      onNewAnalysis: () => navigateTo('kamera'),
      onSelectSession: (session) {
        setState(() {
          _selectedHistorySession = session;
          currentPage = 'detail_riwayat';
        });
        _saveSessionState();
      },
      onUseSessionResult: _useHistorySessionResult,
      onSessionDeleted: _handleHistorySessionDeleted,
    );
  }

  Widget buildPageBody() {
    switch (currentPage) {
      case 'beranda':
      case 'carakerja':
        return BerandaPage(
          activeTab: _activeLandingTab,
          isLoggedIn: loggedInUser != null,
          latestAnalysis: _latestAnalysisResult,
          accountType: accountType,
          onStartAnalysis: () {
            if (loggedInUser != null) {
              navigateTo('kamera');
            } else {
              _redirectAfterLogin = 'kamera';
              navigateTo('login');
            }
          },
          onOpenHasil: _latestAnalysisResult != null
              ? () => navigateTo('hasil')
              : null,
          onOpenRiwayat: loggedInUser != null
              ? () => navigateTo('riwayat')
              : null,
          onOpenRekomendasi: () => navigateTo('rekomendasi'),
        );
      case 'login':
        return AuthPage(
          isRegister: false,
          onSwitchMode: (toRegister) =>
              navigateTo(toRegister ? 'daftar' : 'login'),
          onAuthSuccess: (name) => _handleAuthSuccess({'name': name}),
          onAuthUserLoaded: _handleAuthSuccess,
        );
      case 'daftar':
        return AuthPage(
          isRegister: true,
          onSwitchMode: (toRegister) =>
              navigateTo(toRegister ? 'daftar' : 'login'),
          onAuthSuccess: (name) => _handleAuthSuccess({'name': name}),
          onAuthUserLoaded: _handleAuthSuccess,
        );
      case 'kamera':
        return KameraPage(
          onCapture: (payload) {
            setState(() {
              _capturedPayload = payload;
            });
            navigateTo('loading');
          },
        );
      case 'loading':
        return LoadingPage(
          capturePayload: _capturedPayload,
          userEmail: _currentUserEmail,
          userId: loggedInUserId,
          onRetakePhoto: () => navigateTo('kamera'),
          onFinish: (result) {
            setState(() {
              _latestAnalysisResult = result;
              _latestRankedProducts =
                  ProductMatchingHelper.evaluateCatalogProducts(
                kCatalogProducts,
                analysis: result,
              );
            });
            navigateTo('hasil');
          },
        );
      case 'hasil':
        final activeResult = _latestAnalysisResult;
        if (activeResult == null) {
          return KameraPage(
            onCapture: (payload) {
              setState(() {
                _capturedPayload = payload;
              });
              navigateTo('loading');
            },
          );
        }
        return HasilPage(
          analysisResult: activeResult,
          userEmail: _currentUserEmail,
          userId: loggedInUserId,
          accountType: accountType,
          onGoToRekomendasi: () => navigateTo('rekomendasi'),
          onGoToRiwayat: () => navigateTo('riwayat'),
          onUpgradePremium: _openPremiumPage,
        );
      case 'riwayat':
        return _buildRiwayatPage();
      case 'detail_riwayat':
        final activeSession = _selectedHistorySession;
        if (activeSession == null) {
          return _buildRiwayatPage();
        }
        return DetailRiwayatPage(
          session: activeSession,
          accountType: accountType,
          isActiveSession: _latestAnalysisResult?.analysisId ==
              activeSession.analysisId,
          onUpgradePremium: _openPremiumPage,
          onBackToRiwayat: () => navigateTo('riwayat'),
          onUseSessionResult: () => _useHistorySessionResult(activeSession),
          onDeleteSession: () async {
            final ok = await ApiService.deleteHistory(
              analysisId: activeSession.analysisId,
              userId: loggedInUserId,
              email: _currentUserEmail,
            );
            if (!mounted) return;
            if (ok) {
              await _handleHistorySessionDeleted(activeSession.analysisId);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  backgroundColor: CocokinColors.textDark,
                  content: Text(
                    'Riwayat analisis berhasil dihapus.',
                    style: TextStyle(fontSize: 12),
                  ),
                  duration: Duration(seconds: 2),
                ),
              );
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  backgroundColor: const Color(0xFF9E3A3A),
                  content: Text(
                    ApiService.lastHistoryError ??
                        'Gagal menghapus riwayat analisis di server.',
                    style: const TextStyle(fontSize: 12),
                  ),
                  duration: const Duration(seconds: 3),
                ),
              );
            }
          },
          onSelectProduct: (prod) {
            setState(() {
              selectedProduct = prod;
              _pageBeforeDetailProduk = 'detail_riwayat';
              currentPage = 'detail_produk';
            });
            _saveSessionState();
          },
        );
      case 'rekomendasi':
        return RekomendasiPage(
          analysisResult: _latestAnalysisResult,
          accountType: accountType,
          selectedShadesByProductId: _selectedShadeByProductId,
          onShadeSelected: (prodKey, shade) {
            setState(() {
              _selectedShadeByProductId[prodKey] = shade;
            });
          },
          onUpgradePremium: _openPremiumPage,
          onStartAnalysis: () => navigateTo('kamera'),
          onRankedProductsLoaded: (ranked) {
            _latestRankedProducts = ranked;
            final currentId = selectedProduct['id']?.toString().trim() ?? '';
            if (currentId.isNotEmpty) {
              for (final freshProd in ranked) {
                if ((freshProd['id']?.toString().trim() ?? '') == currentId) {
                  final currentShadeName =
                      (selectedProduct['shade'] ?? '').toString();
                  final refreshed = Map<String, dynamic>.from(freshProd);
                  final freshShades =
                      (refreshed['allShades'] as List? ?? const [])
                          .whereType<Map>()
                          .map((e) => Map<String, dynamic>.from(e))
                          .toList();
                  if (freshShades.isNotEmpty && currentShadeName.isNotEmpty) {
                    final matchedShade = freshShades.firstWhere(
                      (s) => (s['name'] ?? '').toString() == currentShadeName,
                      orElse: () => <String, dynamic>{},
                    );
                    if (matchedShade.isNotEmpty) {
                      refreshed['shade'] = currentShadeName;
                      refreshed['shadeHex'] =
                          (matchedShade['hex'] as num?)?.toInt() ??
                              refreshed['shadeHex'];
                      final freshShadeImg =
                          (matchedShade['imageUrl'] ??
                                  matchedShade['shade_image_url'] ??
                                  '')
                              .toString()
                              .trim();
                      if (ProductMatchingHelper.isValidHttpImageUrl(
                        freshShadeImg,
                      )) {
                        refreshed['shadeImageUrl'] = freshShadeImg;
                      } else {
                        refreshed.remove('shadeImageUrl');
                      }
                    }
                  }
                  selectedProduct = refreshed;
                  break;
                }
              }
            }
          },
          onSelectProduct: (prod) {
            if (!canAccessProduct(
              prod,
              _latestRankedProducts,
              accountType: accountType,
              maxPerCategory: 2,
            )) {
              _openPremiumPage();
              return;
            }
            setState(() {
              selectedProduct = prod;
              _pageBeforeDetailProduk = 'rekomendasi';
              currentPage = 'detail_produk';
            });
            _saveSessionState();
          },
        );
      case 'detail_produk':
        final allowedDetail = _pageBeforeDetailProduk == 'detail_riwayat'
            ? true
            : canAccessProduct(
                selectedProduct,
                _latestRankedProducts,
                accountType: accountType,
                maxPerCategory: 2,
              );
        return DetailProdukPage(
          product: selectedProduct,
          isAccessAllowed: allowedDetail,
          hasAnalysis: _latestAnalysisResult != null ||
              _pageBeforeDetailProduk == 'detail_riwayat',
          analysisResult: _latestAnalysisResult,
          onShadeChanged: (shade) {
            final prodKey = (selectedProduct['id']?.toString().trim().isNotEmpty == true)
                ? selectedProduct['id'].toString().trim()
                : '${selectedProduct['brand']}_${selectedProduct['name']}'.toLowerCase();
            setState(() {
              _selectedShadeByProductId[prodKey] = shade;
              selectedProduct = Map<String, dynamic>.from(selectedProduct)
                ..['shade'] = (shade['name'] ?? selectedProduct['shade']).toString()
                ..['shadeHex'] = (shade['hex'] as num?)?.toInt() ??
                    selectedProduct['shadeHex'];
              final shadeImg =
                  (shade['imageUrl'] ?? shade['shade_image_url'] ?? '')
                      .toString()
                      .trim();
              if (ProductMatchingHelper.isValidHttpImageUrl(shadeImg)) {
                selectedProduct['shadeImageUrl'] = shadeImg;
              } else {
                selectedProduct.remove('shadeImageUrl');
              }
            });
          },
          onUpgradePremium: _openPremiumPage,
          onBackToRekomendasi: () => navigateTo(
            _pageBeforeDetailProduk == 'detail_riwayat'
                ? 'detail_riwayat'
                : 'rekomendasi',
          ),
        );
      case 'premium':
        return PremiumPage(
          accountType: accountType,
          onUpgradePremium: _performUpgradePremium,
          onPaymentVerified: _handleMidtransPaymentVerified,
          onBack: handleBack,
        );
      case 'admin':
        return AdminPage(
          adminName: loggedInUser,
          adminEmail: loggedInUser != null ? _currentUserEmail : null,
          onExitAdmin: () => navigateTo('profil'),
        );
      case 'profil':
        return ProfilPage(
          userName: loggedInUser,
          userEmail: loggedInUser != null ? _currentUserEmail : null,
          profilePhotoPath: loggedInProfilePhotoPath,
          isPremium: isPremiumUser,
          isAdmin: _isAdminUser,
          onLogin: () {
            _redirectAfterLogin = 'profil';
            navigateTo('login');
          },
          onLogout: _handleLogout,
          onOpenRiwayat: () => navigateTo('riwayat'),
          onOpenCaraKerja: () => navigateTo('carakerja'),
          onOpenPremiumPage: _openPremiumPage,
          onUnlockPremium: _openPremiumPage,
          onOpenAdminPanel:
              _isAdminUser ? () => navigateTo('admin') : null,
          onDeleteAccount: _handleDeleteAccount,
          onProfileUpdated: _handleProfileUpdated,
        );
      default:
        return BerandaPage(
          activeTab: _activeLandingTab,
          isLoggedIn: loggedInUser != null,
          onStartAnalysis: () => navigateTo('login'),
        );
    }
  }

  // Bottom Navigation Bar 4 Tab Standar Aplikasi Mobile
  Widget buildBottomNavBar() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: CocokinColors.borderLight, width: 1),
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildNavItem(
            icon: Icons.home_outlined,
            activeIcon: Icons.home_rounded,
            label: 'Beranda',
            active: currentPage == 'beranda',
            onTap: () {
              setState(() {
                currentPage = 'beranda';
                bottomNavIndex = 0;
              });
              _saveSessionState();
            },
          ),
          _buildNavItem(
            icon: Icons.camera_enhance_outlined,
            activeIcon: Icons.camera_enhance_rounded,
            label: 'Analisis',
            active: currentPage == 'kamera' ||
                currentPage == 'loading' ||
                currentPage == 'hasil',
            onTap: () => navigateTo('kamera'),
          ),
          _buildNavItem(
            icon: Icons.shopping_bag_outlined,
            activeIcon: Icons.shopping_bag_rounded,
            label: 'Produk',
            active:
                currentPage == 'rekomendasi' || currentPage == 'detail_produk',
            onTap: () => navigateTo('rekomendasi'),
          ),
          _buildNavItem(
            icon: Icons.person_outline_rounded,
            activeIcon: Icons.person_rounded,
            label: 'Akun',
            active: currentPage == 'profil' ||
                currentPage == 'admin' ||
                currentPage == 'riwayat' ||
                currentPage == 'detail_riwayat' ||
                currentPage == 'carakerja' ||
                currentPage == 'login' ||
                currentPage == 'daftar',
            onTap: () {
              if (currentPage != 'profil') {
                setState(() {
                  currentPage = 'profil';
                });
                _saveSessionState();
              }
              if (_hasValidActiveSession) {
                unawaited(_refreshAdminRoleFromSupabase());
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                active ? activeIcon : icon,
                size: 21,
                color: active
                    ? CocokinColors.primaryMauve
                    : CocokinColors.textMuted,
              ),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active
                        ? CocokinColors.primaryMauve
                        : CocokinColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: currentPage == 'beranda',
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        handleBack();
      },
      child: Scaffold(
        backgroundColor: CocokinColors.bgMain,
        body: SafeArea(
          child: Column(
            children: [
              buildMobileAppBar(),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                  child: buildPageBody(),
                ),
              ),
              buildBottomNavBar(),
            ],
          ),
        ),
      ),
    );
  }
}
