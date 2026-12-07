import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../main.dart';
import '../services/api_service.dart';
import '../services/midtrans_payment_config.dart';
import '../services/premium_access_helper.dart';
import '../services/supabase_config.dart';

class PremiumPage extends StatefulWidget {
  final AccountType accountType;
  final Future<void> Function() onUpgradePremium;
  final VoidCallback? onPaymentVerified;
  final VoidCallback onBack;
  final Future<Map<String, dynamic>> Function({
    required String planCode,
    required String paymentMethod,
  })? createPaymentOverride;
  final Future<Map<String, dynamic>> Function({required String orderId})?
      checkPaymentOverride;
  final bool? isSupabaseConfiguredOverride;

  const PremiumPage({
    super.key,
    required this.accountType,
    required this.onUpgradePremium,
    this.onPaymentVerified,
    required this.onBack,
    this.createPaymentOverride,
    this.checkPaymentOverride,
    this.isSupabaseConfiguredOverride,
  });

  @override
  State<PremiumPage> createState() => _PremiumPageState();
}

class _PremiumPageState extends State<PremiumPage> {
  static const MethodChannel _externalUrlChannel =
      MethodChannel('cocokin/external_url');

  String _selectedPlanCode = MidtransPaymentCatalog.plans.first.code;
  String _selectedMethodCode = MidtransPaymentCatalog.methods.first.code;

  // 1 = Pilih Paket, 2 = Pilih Metode Pembayaran (6 metode Midtrans Sandbox)
  int _checkoutStep = 1;
  bool _isUpgrading = false;
  bool _isCheckingStatus = false;

  String? _activeOrderId;
  String? _activeRedirectUrl;
  String? _activePlanName;
  String? _activeMethodLabel;
  int? _activeAmount;
  String? _statusMessage;
  bool _isError = false;

  bool get _isSupabaseConfigured =>
      widget.isSupabaseConfiguredOverride ??
      (SupabaseConfig.clientOrNull != null);

  bool get _isOfflineUnitTestMode =>
      !kReleaseMode &&
      !_isSupabaseConfigured &&
      widget.createPaymentOverride == null;

  bool get _useMidtransGateway =>
      widget.createPaymentOverride != null ||
      (_isSupabaseConfigured && ApiService.isSupabaseAuthenticated);

  PremiumPlanOption get _selectedPlan =>
      MidtransPaymentCatalog.findPlan(_selectedPlanCode);

  MidtransPaymentMethod get _selectedMethod =>
      MidtransPaymentCatalog.findMethod(_selectedMethodCode);

  Future<void> _handleProceedToPaymentMethod() async {
    if (_isUpgrading) return;

    // Mode offline HANYA diizinkan pada non-release saat Supabase belum dikonfigurasi (unit test offline)
    if (_isOfflineUnitTestMode) {
      setState(() => _isUpgrading = true);
      await widget.onUpgradePremium();
      if (mounted) {
        setState(() => _isUpgrading = false);
      }
      return;
    }

    // Release tanpa konfigurasi Supabase atau sesi login tidak valid -> dilarang fallback aktivasi offline
    if (!_useMidtransGateway) {
      setState(() {
        _isError = true;
        _statusMessage = !_isSupabaseConfigured
            ? 'Layanan pembayaran belum terkonfigurasi. Silakan perbarui aplikasi atau hubungi dukungan BYOU.'
            : 'Sesi login kamu telah berakhir. Silakan masuk kembali untuk melanjutkan pembayaran Premium.';
      });
      return;
    }

    setState(() {
      _checkoutStep = 2;
      _statusMessage = null;
      _isError = false;
    });
  }

  Future<void> _handleCreateMidtransOrder() async {
    if (_isUpgrading) return;

    setState(() {
      _isUpgrading = true;
      _statusMessage = null;
      _isError = false;
    });

    final creator =
        widget.createPaymentOverride ?? ApiService.createMidtransSandboxPayment;
    final res = await creator(
      planCode: _selectedPlanCode,
      paymentMethod: _selectedMethodCode,
    );

    if (!mounted) return;
    if (res['success'] == true) {
      setState(() {
        _isUpgrading = false;
        _activeOrderId = res['orderId']?.toString();
        _activeRedirectUrl = res['redirectUrl']?.toString();
        _activePlanName = res['planName']?.toString().isNotEmpty == true
            ? res['planName'].toString()
            : _selectedPlan.name;
        _activeMethodLabel =
            res['paymentMethodLabel']?.toString().isNotEmpty == true
                ? res['paymentMethodLabel'].toString()
                : _selectedMethod.label;
        _activeAmount = (res['amount'] as num?)?.toInt() ?? _selectedPlan.amount;
        _isError = false;
        _statusMessage =
            'Tagihan Midtrans Sandbox berhasil dibuat untuk $_activeMethodLabel. Selesaikan pembayaran di halaman Midtrans, lalu klik "Cek Status Pembayaran".';
      });
    } else {
      setState(() {
        _isUpgrading = false;
        _isError = true;
        _statusMessage = res['message']?.toString() ??
            'Gagal membuat transaksi Midtrans Sandbox.';
      });
    }
  }

  Future<void> _handleCheckStatus() async {
    final orderId = _activeOrderId;
    if (orderId == null || orderId.isEmpty || _isCheckingStatus) return;

    setState(() {
      _isCheckingStatus = true;
      _statusMessage = null;
      _isError = false;
    });

    final checker =
        widget.checkPaymentOverride ?? ApiService.checkMidtransPaymentStatus;
    final res = await checker(orderId: orderId);

    if (!mounted) return;
    setState(() => _isCheckingStatus = false);

    if (res['success'] != true) {
      setState(() {
        _isError = true;
        _statusMessage = res['message']?.toString() ??
            'Gagal memeriksa status pembayaran.';
      });
      return;
    }

    final status = (res['status']?.toString() ?? 'pending').toLowerCase();
    final isPremium = res['isPremium'] == true;

    if (status == 'active' || isPremium) {
      setState(() {
        _activeOrderId = null;
        _activeRedirectUrl = null;
        _statusMessage = null;
        _isError = false;
      });
      if (widget.onPaymentVerified != null) {
        widget.onPaymentVerified!();
      } else {
        await widget.onUpgradePremium();
      }
      return;
    }

    setState(() {
      _isError = status == 'failed' ||
          status == 'expired' ||
          status == 'cancelled' ||
          status == 'refunded';
      _statusMessage = status == 'pending'
          ? 'Status Midtrans: PENDING. Silakan selesaikan simulasi pembayaran di halaman Midtrans Sandbox lalu cek kembali.'
          : 'Status Midtrans: ${status.toUpperCase()}. Silakan buat tagihan baru jika transaksi dibatalkan atau kedaluwarsa.';
    });
  }

  Future<void> _openPaymentUrl(String rawUrl) async {
    final url = rawUrl.trim();
    final uri = Uri.tryParse(url);
    final isValidHttp = uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;

    if (!isValidHttp) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFF9E3A3A),
          content: Text(
            'Tautan pembayaran Midtrans tidak valid.',
            style: TextStyle(fontSize: 12),
          ),
        ),
      );
      return;
    }

    bool opened = false;
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final res = await _externalUrlChannel.invokeMethod<bool>(
          'openExternalUrl',
          {'url': url},
        );
        opened = res == true;
      } catch (_) {
        opened = false;
      }
    } else if (!kIsWeb && Platform.isWindows) {
      try {
        final proc = await Process.run('cmd', ['/c', 'start', '', url]);
        opened = proc.exitCode == 0;
      } catch (_) {
        opened = false;
      }
    }

    if (!opened && mounted) {
      await _copyToClipboard(url, 'Link pembayaran Midtrans');
    }
  }

  Future<void> _copyToClipboard(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: CocokinColors.textDark,
        content: Text(
          '$label berhasil disalin ke clipboard.',
          style: const TextStyle(fontSize: 12),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  IconData _iconForMethod(String code) {
    switch (code) {
      case 'other_qris':
        return Icons.qr_code_2_rounded;
      case 'gopay':
        return Icons.account_balance_wallet_outlined;
      case 'shopeepay':
        return Icons.shopping_bag_outlined;
      case 'bca_va':
      case 'bni_va':
      case 'bri_va':
      default:
        return Icons.account_balance_outlined;
    }
  }

  String _formatRupiah(int amount) {
    final s = amount.toString();
    final buf = StringBuffer();
    int c = 0;
    for (int i = s.length - 1; i >= 0; i--) {
      buf.write(s[i]);
      c++;
      if (c % 3 == 0 && i > 0) buf.write('.');
    }
    return 'Rp${buf.toString().split('').reversed.join()}';
  }

  @override
  Widget build(BuildContext context) {
    final isPremium = widget.accountType == AccountType.premium;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'AKSES PREMIUM',
              style: TextStyle(
                fontSize: 10.5,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w700,
                color: CocokinColors.primaryMauve,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF4E5),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: const Color(0xFFF0D5B0)),
              ),
              child: const Text(
                'MIDTRANS SANDBOX',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF8C581A),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'BYOU Premium',
          style: TextStyle(
            fontFamily: 'Georgia',
            fontSize: 25,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Dapatkan pengalaman analisis yang lebih lengkap dengan pembayaran Midtrans Sandbox.',
          style: TextStyle(
            fontSize: 13,
            color: CocokinColors.textBody,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 18),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: CocokinColors.borderCard),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Keuntungan Akun Premium',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: CocokinColors.textDark,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isPremium
                          ? const Color(0xFFF3E5D8)
                          : CocokinColors.bgSoftPink,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      isPremium ? 'Aktif' : 'Free',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: CocokinColors.primaryMauve,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _buildBenefitItem(
                'Lihat Personal Color',
                'Buka kategori Personal Color musiman lengkap beserta deskripsi dan palet warnamu tanpa perlu analisis ulang.',
              ),
              const SizedBox(height: 12),
              _buildBenefitItem(
                'Lihat semua rekomendasi produk',
                'Akses seluruh produk makeup yang direkomendasikan di setiap kategori tanpa batas 2 produk per kategori.',
              ),
              const SizedBox(height: 18),

              if (isPremium) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 14,
                  ),
                  decoration: BoxDecoration(
                    color: CocokinColors.bgSoftPink,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: CocokinColors.borderCard),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.verified_rounded,
                        size: 18,
                        color: CocokinColors.primaryMauve,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Akun kamu sudah berstatus Premium',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: CocokinColors.textDark,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: widget.onBack,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: CocokinColors.textDark,
                      side: const BorderSide(color: CocokinColors.borderCard),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'Kembali',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ] else if (_activeOrderId != null) ...[
                _buildActiveInvoiceSection(),
              ] else if (_checkoutStep == 2) ...[
                _buildPaymentMethodStep(),
              ] else ...[
                _buildPlanSelectionStep(),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPlanSelectionStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Langkah 1 dari 2 • Pilih Paket Premium',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (int i = 0; i < MidtransPaymentCatalog.plans.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _buildPlanCard(MidtransPaymentCatalog.plans[i]),
              ),
            ],
          ],
        ),
        if (_statusMessage != null) ...[
          const SizedBox(height: 10),
          _buildStatusBanner(_statusMessage!, isError: _isError),
        ],
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _isUpgrading ? null : _handleProceedToPaymentMethod,
            style: ElevatedButton.styleFrom(
              backgroundColor: CocokinColors.primaryMauve,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: _isUpgrading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text(
                    'Upgrade Premium',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: TextButton(
            onPressed: widget.onBack,
            child: const Text(
              'Nanti Saja',
              style: TextStyle(
                fontSize: 12.5,
                color: CocokinColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentMethodStep() {
    const methods = MidtransPaymentCatalog.methods;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: CocokinColors.bgMain,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: CocokinColors.borderLight),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  '${_selectedPlan.name} (${_selectedPlan.priceLabel})',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: CocokinColors.textDark,
                  ),
                ),
              ),
              GestureDetector(
                onTap: _isUpgrading
                    ? null
                    : () {
                        setState(() {
                          _checkoutStep = 1;
                          _statusMessage = null;
                          _isError = false;
                        });
                      },
                child: const Text(
                  'Ubah Paket',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: CocokinColors.primaryMauve,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Langkah 2 dari 2 • Pilih Metode Pembayaran',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        const SizedBox(height: 8),

        for (int row = 0; row < methods.length; row += 2) ...[
          Row(
            children: [
              Expanded(child: _buildPaymentMethodTile(methods[row])),
              const SizedBox(width: 8),
              Expanded(
                child: row + 1 < methods.length
                    ? _buildPaymentMethodTile(methods[row + 1])
                    : const SizedBox.shrink(),
              ),
            ],
          ),
          const SizedBox(height: 6),
        ],

        if (_statusMessage != null) ...[
          const SizedBox(height: 6),
          _buildStatusBanner(_statusMessage!, isError: _isError),
        ],

        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _isUpgrading ? null : _handleCreateMidtransOrder,
            style: ElevatedButton.styleFrom(
              backgroundColor: CocokinColors.primaryMauve,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: _isUpgrading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    'Bayar Sekarang (${_selectedPlan.priceLabel})',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildActiveInvoiceSection() {
    final redirectUrl = _activeRedirectUrl ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: CocokinColors.bgMain,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: CocokinColors.borderCard),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Tagihan Midtrans Sandbox',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: CocokinColors.textDark,
                    ),
                  ),
                  GestureDetector(
                    onTap: () =>
                        _copyToClipboard(_activeOrderId ?? '', 'Order ID'),
                    child: const Icon(
                      Icons.copy_rounded,
                      size: 16,
                      color: CocokinColors.primaryMauve,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _buildInvoiceRow('Order ID', _activeOrderId ?? '-'),
              const SizedBox(height: 4),
              _buildInvoiceRow('Paket', _activePlanName ?? _selectedPlan.name),
              const SizedBox(height: 4),
              _buildInvoiceRow(
                'Metode',
                _activeMethodLabel ?? _selectedMethod.label,
              ),
              const SizedBox(height: 4),
              _buildInvoiceRow(
                'Total',
                _formatRupiah(_activeAmount ?? _selectedPlan.amount),
              ),
            ],
          ),
        ),
        if (_statusMessage != null) ...[
          const SizedBox(height: 10),
          _buildStatusBanner(_statusMessage!, isError: _isError),
        ],
        const SizedBox(height: 14),
        if (redirectUrl.isNotEmpty) ...[
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _openPaymentUrl(redirectUrl),
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: const Text(
                'Buka Halaman Bayar Midtrans',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: CocokinColors.primaryMauve,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () =>
                  _copyToClipboard(redirectUrl, 'Link pembayaran Midtrans'),
              icon: const Icon(Icons.link_rounded, size: 16),
              label: const Text(
                'Salin Link Pembayaran',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: CocokinColors.textDark,
                side: const BorderSide(color: CocokinColors.borderCard),
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        Row(
          children: [
            Expanded(
              child: ElevatedButton(
                onPressed: _isCheckingStatus ? null : _handleCheckStatus,
                style: ElevatedButton.styleFrom(
                  backgroundColor: CocokinColors.textDark,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  _isCheckingStatus
                      ? 'Mengecek...'
                      : 'Cek Status Pembayaran',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: _isCheckingStatus
                  ? null
                  : () {
                      setState(() {
                        _activeOrderId = null;
                        _activeRedirectUrl = null;
                        _statusMessage = null;
                        _isError = false;
                      });
                    },
              style: OutlinedButton.styleFrom(
                foregroundColor: CocokinColors.textBody,
                side: const BorderSide(color: CocokinColors.borderCard),
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Ganti Metode',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildInvoiceRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, color: CocokinColors.textMuted),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: CocokinColors.textDark,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusBanner(String message, {required bool isError}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isError ? const Color(0xFFFBEAEA) : const Color(0xFFFFF4E5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isError ? const Color(0xFFE5B8B8) : const Color(0xFFF0D5B0),
        ),
      ),
      child: Text(
        message,
        style: TextStyle(
          fontSize: 11.5,
          color: isError ? const Color(0xFF9E3A3A) : const Color(0xFF6B4210),
          height: 1.35,
        ),
      ),
    );
  }

  Widget _buildPlanCard(PremiumPlanOption plan) {
    final selected = _selectedPlanCode == plan.code;
    return GestureDetector(
      onTap: () => setState(() => _selectedPlanCode = plan.code),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? CocokinColors.bgSoftPink : CocokinColors.bgMain,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color:
                selected ? CocokinColors.primaryMauve : CocokinColors.borderCard,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              plan.badge,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: selected
                    ? CocokinColors.primaryMauve
                    : CocokinColors.textMuted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              plan.priceLabel,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: CocokinColors.textDark,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              plan.subtitle,
              style: const TextStyle(
                fontSize: 11,
                color: CocokinColors.textBody,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentMethodTile(MidtransPaymentMethod method) {
    final selected = _selectedMethodCode == method.code;
    return GestureDetector(
      onTap: () => setState(() => _selectedMethodCode = method.code),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? CocokinColors.bgSoftPink : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color:
                selected ? CocokinColors.primaryMauve : CocokinColors.borderLight,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              _iconForMethod(method.code),
              size: 16,
              color: CocokinColors.primaryMauve,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                method.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: CocokinColors.textDark,
                ),
              ),
            ),
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              size: 15,
              color: selected
                  ? CocokinColors.primaryMauve
                  : CocokinColors.borderCard,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBenefitItem(String title, String subtitle) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 2),
          child: Icon(
            Icons.check_circle_rounded,
            size: 18,
            color: CocokinColors.primaryMauve,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: CocokinColors.textDark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  color: CocokinColors.textBody,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
