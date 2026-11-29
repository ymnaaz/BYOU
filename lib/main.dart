import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'halaman/beranda_page.dart';
import 'halaman/auth_page.dart';
import 'halaman/kamera_page.dart';
import 'halaman/loading_page.dart';
import 'halaman/hasil_page.dart';
import 'halaman/rekomendasi_page.dart';
import 'halaman/detail_produk_page.dart';
import 'halaman/riwayat_page.dart';
import 'halaman/profil_page.dart';
import 'halaman/premium_page.dart';
import 'models/product_model.dart';
import 'services/api_service.dart';
import 'services/premium_access_helper.dart';

void main() {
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
      title: 'Cocokin',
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
  int bottomNavIndex = 0;
  String? loggedInUser;
  String? loggedInEmail;
  AccountType accountType = AccountType.free;
  Map<String, dynamic> selectedProduct = kCatalogProducts.first;
  List<Map<String, dynamic>> _latestRankedProducts = kCatalogProducts;
  KameraCapturePayload? _capturedPayload;

  bool get isPremiumUser => accountType == AccountType.premium;
  AnalysisResultModel _latestAnalysisResult = const AnalysisResultModel(
    skinTone: 'Medium',
    skinToneHex: 0xFF8C6258,
    undertone: 'Warm',
    undertoneHex: 0xFFDEC4A1,
    personalColor: 'Warm Autumn',
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _restoreSessionState();
    if (loggedInUser != null) {
      _refreshMembershipFromSupabase();
    }
  }

  /// Sinkronisasi status membership dengan prioritas:
  /// 1. Supabase Cloud -> 2. AccountTierStorage -> 3. Session lokal
  Future<void> _refreshMembershipFromSupabase() async {
    if (loggedInUser == null) return;
    final email = _currentUserEmail;
    final remoteIsPremium = await ApiService.fetchMembershipStatus(email);
    if (!mounted || loggedInUser == null) return;

    final localTier = AccountTierStorage.getAccountType(email);
    AccountType resolved = accountType;

    if (remoteIsPremium == true) {
      resolved = AccountType.premium;
      AccountTierStorage.saveAccountType(email, AccountType.premium);
    } else if (localTier == AccountType.premium) {
      // Pertahankan hasil simulasi upgrade lokal & sinkronkan ke Supabase
      resolved = AccountType.premium;
      ApiService.unlockPremium(email);
    } else if (remoteIsPremium == false) {
      resolved = AccountType.free;
    }

    if (resolved != accountType) {
      setState(() {
        accountType = resolved;
      });
      _saveSessionState();
    }
  }

  @override
  void dispose() {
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
    if (kIsWeb) return null;
    try {
      final tempDir = Directory.systemTemp;
      if (Platform.isAndroid) {
        final filesDir = Directory('${tempDir.parent.path}/files');
        if (!filesDir.existsSync()) {
          filesDir.createSync(recursive: true);
        }
        return File('${filesDir.path}/cocokin_session.json');
      }
      return File('${tempDir.path}/cocokin_session.json');
    } catch (_) {
      try {
        return File('${Directory.systemTemp.path}/cocokin_session.json');
      } catch (_) {
        return null;
      }
    }
  }

  void _saveSessionState() {
    final file = _getSessionFile();
    if (file == null) return;
    try {
      final String persistedPage =
          currentPage == 'loading' ? 'hasil' : currentPage;
      final payload = <String, dynamic>{
        'loggedInUser': loggedInUser,
        'loggedInEmail': loggedInEmail,
        'accountType': accountTypeToString(accountType),
        'isPremiumUser': isPremiumUser,
        'currentPage': persistedPage,
        'redirectAfterLogin': _redirectAfterLogin,
        'pageBeforeRekomendasi': _pageBeforeRekomendasi,
        'pageBeforeRiwayat': _pageBeforeRiwayat,
        'pageBeforePremium': _pageBeforePremium,
        'bottomNavIndex': bottomNavIndex,
        'selectedProduct': selectedProduct,
        'latestAnalysisResult': {
          'skinTone': _latestAnalysisResult.skinTone,
          'skinToneHex': _latestAnalysisResult.skinToneHex,
          'undertone': _latestAnalysisResult.undertone,
          'undertoneHex': _latestAnalysisResult.undertoneHex,
          'personalColor': _latestAnalysisResult.personalColor,
          'summary': _latestAnalysisResult.summary,
          'confidence': _latestAnalysisResult.confidence,
          'palette': _latestAnalysisResult.palette,
          'metrics': _latestAnalysisResult.metrics,
          'isPremiumLocked': _latestAnalysisResult.isPremiumLocked,
        },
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
      }

      final savedPage = decoded['currentPage'] as String? ?? 'beranda';
      if (loggedInUser == null) {
        const protectedPages = {
          'kamera',
          'loading',
          'hasil',
          'riwayat',
          'rekomendasi',
          'detail_produk',
          'premium',
        };
        currentPage = protectedPages.contains(savedPage) ? 'beranda' : savedPage;
      } else {
        currentPage = savedPage == 'loading' ? 'hasil' : savedPage;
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
    final name = (userData['name'] as String? ?? '').trim();
    final email = (userData['email'] as String? ?? '').trim().toLowerCase();
    final serverIsPremium = userData['isPremium'] == true;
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
      accountType = resolvedType;
      currentPage = _redirectAfterLogin;
    });
    _saveSessionState();
    _refreshMembershipFromSupabase();
  }

  Future<void> _handleDeleteAccount() async {
    final emailToDelete = _currentUserEmail;
    await ApiService.deleteAccount(email: emailToDelete);
    AccountTierStorage.removeAccountType(emailToDelete);
    _clearSessionState();
    if (!mounted) return;
    setState(() {
      loggedInUser = null;
      loggedInEmail = null;
      accountType = AccountType.free;
      _capturedPayload = null;
      _latestAnalysisResult = const AnalysisResultModel(
        skinTone: 'Medium',
        skinToneHex: 0xFF8C6258,
        undertone: 'Warm',
        undertoneHex: 0xFFDEC4A1,
        personalColor: 'Warm Autumn',
      );
      selectedProduct = kCatalogProducts.first;
      _redirectAfterLogin = 'beranda';
      _pageBeforeRekomendasi = 'beranda';
      _pageBeforeRiwayat = 'profil';
      _pageBeforePremium = 'hasil';
      bottomNavIndex = 0;
      currentPage = 'login';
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

  Future<void> _performUpgradePremium() async {
    await ApiService.unlockPremium(_currentUserEmail);
    AccountTierStorage.saveAccountType(_currentUserEmail, AccountType.premium);
    if (!mounted) return;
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

      if ((page == 'kamera' || page == 'rekomendasi') && loggedInUser == null) {
        _redirectAfterLogin = page;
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
      } else if (currentPage == 'carakerja') {
        currentPage = 'profil';
      } else if (currentPage == 'premium') {
        currentPage = _pageBeforePremium;
      } else if (currentPage == 'rekomendasi') {
        if (_pageBeforeRekomendasi == 'hasil' ||
            _pageBeforeRekomendasi == 'riwayat') {
          currentPage = _pageBeforeRekomendasi;
        } else {
          currentPage = 'beranda';
          bottomNavIndex = 0;
        }
      } else if (currentPage == 'detail_produk') {
        currentPage = 'rekomendasi';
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
                  'cocokin.',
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
                ? Row(
                    children: [
                      GestureDetector(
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
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            loggedInUser = null;
                            loggedInEmail = null;
                            accountType = AccountType.free;
                            currentPage = 'beranda';
                            bottomNavIndex = 0;
                          });
                          _clearSessionState();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFBEAEA),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: const Text(
                            'Keluar',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF9E3A3A),
                            ),
                          ),
                        ),
                      ),
                    ],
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
      case 'rekomendasi':
        return 'Rekomendasi';
      case 'detail_produk':
        return 'Detail Produk';
      case 'profil':
        return 'Akun Saya';
      case 'carakerja':
        return 'Cara Kerja';
      case 'premium':
        return 'COCOKIN Premium';
      default:
        return '';
    }
  }

  Widget buildPageBody() {
    switch (currentPage) {
      case 'beranda':
      case 'carakerja':
        return BerandaPage(
          activeTab: _activeLandingTab,
          isLoggedIn: loggedInUser != null,
          onStartAnalysis: () {
            if (loggedInUser != null) {
              navigateTo('kamera');
            } else {
              _redirectAfterLogin = 'kamera';
              navigateTo('login');
            }
          },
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
          onFinish: (result) {
            setState(() {
              _latestAnalysisResult = result;
            });
            navigateTo('hasil');
          },
        );
      case 'hasil':
        return HasilPage(
          analysisResult: _latestAnalysisResult,
          userEmail: _currentUserEmail,
          accountType: accountType,
          onGoToRekomendasi: () => navigateTo('rekomendasi'),
          onGoToRiwayat: () => navigateTo('riwayat'),
          onUpgradePremium: _openPremiumPage,
        );
      case 'riwayat':
        return RiwayatPage(
          userEmail: _currentUserEmail,
          onGoToRekomendasi: () => navigateTo('rekomendasi'),
          onNewAnalysis: () => navigateTo('kamera'),
        );
      case 'rekomendasi':
        return RekomendasiPage(
          analysisResult: _latestAnalysisResult,
          accountType: accountType,
          onUpgradePremium: _openPremiumPage,
          onRankedProductsLoaded: (ranked) {
            _latestRankedProducts = ranked;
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
              currentPage = 'detail_produk';
            });
            _saveSessionState();
          },
        );
      case 'detail_produk':
        final allowedDetail = canAccessProduct(
          selectedProduct,
          _latestRankedProducts,
          accountType: accountType,
          maxPerCategory: 2,
        );
        return DetailProdukPage(
          product: selectedProduct,
          isAccessAllowed: allowedDetail,
          onUpgradePremium: _openPremiumPage,
          onBackToRekomendasi: () => navigateTo('rekomendasi'),
        );
      case 'premium':
        return PremiumPage(
          accountType: accountType,
          onUpgradePremium: _performUpgradePremium,
          onBack: handleBack,
        );
      case 'profil':
        return ProfilPage(
          userName: loggedInUser,
          userEmail: loggedInUser != null ? _currentUserEmail : null,
          isPremium: isPremiumUser,
          onLogin: () {
            _redirectAfterLogin = 'profil';
            navigateTo('login');
          },
          onLogout: () {
            setState(() {
              loggedInUser = null;
              loggedInEmail = null;
              accountType = AccountType.free;
              currentPage = 'beranda';
              bottomNavIndex = 0;
            });
            _clearSessionState();
          },
          onOpenRiwayat: () => navigateTo('riwayat'),
          onOpenCaraKerja: () => navigateTo('carakerja'),
          onOpenPremiumPage: _openPremiumPage,
          onUnlockPremium: _performUpgradePremium,
          onDeleteAccount: _handleDeleteAccount,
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
                currentPage == 'riwayat' ||
                currentPage == 'carakerja' ||
                currentPage == 'login' ||
                currentPage == 'daftar',
            onTap: () {
              setState(() {
                currentPage = 'profil';
              });
              _saveSessionState();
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
