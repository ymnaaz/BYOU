import 'package:flutter/material.dart';
import '../main.dart';
import '../services/premium_access_helper.dart';

class PremiumPage extends StatefulWidget {
  final AccountType accountType;
  final Future<void> Function() onUpgradePremium;
  final VoidCallback onBack;

  const PremiumPage({
    super.key,
    required this.accountType,
    required this.onUpgradePremium,
    required this.onBack,
  });

  @override
  State<PremiumPage> createState() => _PremiumPageState();
}

class _PremiumPageState extends State<PremiumPage> {
  bool _isUpgrading = false;

  Future<void> _handleUpgrade() async {
    if (_isUpgrading) return;
    setState(() => _isUpgrading = true);
    await widget.onUpgradePremium();
    if (mounted) {
      setState(() => _isUpgrading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPremium = widget.accountType == AccountType.premium;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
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
        const SizedBox(height: 4),
        const Text(
          'COCOKIN Premium',
          style: TextStyle(
            fontFamily: 'Georgia',
            fontSize: 25,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Dapatkan pengalaman analisis yang lebih lengkap.',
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
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: CocokinColors.bgMain,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: CocokinColors.borderLight),
                ),
                child: const Text(
                  'Mode simulasi pengembangan: aktivasi Premium tidak memerlukan pembayaran sungguhan. Status akun akan langsung berubah menjadi Premium.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: CocokinColors.textMuted,
                    height: 1.4,
                  ),
                ),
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
              ] else ...[
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isUpgrading ? null : _handleUpgrade,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: CocokinColors.primaryMauve,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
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
                const SizedBox(height: 10),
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
            ],
          ),
        ),
      ],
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
