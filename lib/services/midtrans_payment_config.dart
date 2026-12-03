/// Definisi paket langganan dan 6 metode pembayaran Midtrans Sandbox untuk BYOU Premium.
class PremiumPlanOption {
  final String code;
  final String badge;
  final String name;
  final int amount;
  final String priceLabel;
  final String subtitle;

  const PremiumPlanOption({
    required this.code,
    required this.badge,
    required this.name,
    required this.amount,
    required this.priceLabel,
    required this.subtitle,
  });
}

class MidtransPaymentMethod {
  final String code;
  final String label;
  final String subtitle;
  final String group;
  final String simulatorUrl;

  const MidtransPaymentMethod({
    required this.code,
    required this.label,
    required this.subtitle,
    required this.group,
    required this.simulatorUrl,
  });
}

class MidtransPaymentCatalog {
  static const List<PremiumPlanOption> plans = [
    PremiumPlanOption(
      code: 'bulanan',
      badge: 'BULANAN',
      name: 'BYOU Premium Bulanan',
      amount: 19000,
      priceLabel: 'Rp19.000',
      subtitle: 'Aktif 30 hari',
    ),
    PremiumPlanOption(
      code: 'lifetime',
      badge: 'HEMAT • LIFETIME',
      name: 'BYOU Premium Lifetime',
      amount: 49000,
      priceLabel: 'Rp49.000',
      subtitle: 'Sekali bayar selamanya',
    ),
  ];

  /// 6 metode pembayaran resmi yang didukung Midtrans Snap Sandbox.
  static const List<MidtransPaymentMethod> methods = [
    MidtransPaymentMethod(
      code: 'other_qris',
      label: 'QRIS',
      subtitle: 'Scan QR via e-wallet / m-banking',
      group: 'E-Wallet & QR',
      simulatorUrl: 'https://simulator.sandbox.midtrans.com/qris/index',
    ),
    MidtransPaymentMethod(
      code: 'gopay',
      label: 'GoPay',
      subtitle: 'Bayar instan lewat GoPay Sandbox',
      group: 'E-Wallet & QR',
      simulatorUrl: 'https://simulator.sandbox.midtrans.com/gopay/ui/index',
    ),
    MidtransPaymentMethod(
      code: 'shopeepay',
      label: 'ShopeePay',
      subtitle: 'Bayar langsung dengan ShopeePay',
      group: 'E-Wallet & QR',
      simulatorUrl: 'https://simulator.sandbox.midtrans.com/shopeepay/index',
    ),
    MidtransPaymentMethod(
      code: 'bca_va',
      label: 'BCA Virtual Account',
      subtitle: 'Transfer VA Bank BCA (otomatis)',
      group: 'Virtual Account',
      simulatorUrl: 'https://simulator.sandbox.midtrans.com/bca/va/index',
    ),
    MidtransPaymentMethod(
      code: 'bni_va',
      label: 'BNI Virtual Account',
      subtitle: 'Transfer VA Bank BNI (otomatis)',
      group: 'Virtual Account',
      simulatorUrl: 'https://simulator.sandbox.midtrans.com/bni/va/index',
    ),
    MidtransPaymentMethod(
      code: 'bri_va',
      label: 'BRI Virtual Account',
      subtitle: 'Transfer VA Bank BRI (otomatis)',
      group: 'Virtual Account',
      simulatorUrl: 'https://simulator.sandbox.midtrans.com/bri/va/index',
    ),
  ];

  static bool isSupportedPlanCode(String code) =>
      plans.any((p) => p.code == code.trim());

  static bool isSupportedMethodCode(String code) =>
      methods.any((m) => m.code == code.trim());

  static PremiumPlanOption findPlan(String code) => plans.firstWhere(
        (p) => p.code == code.trim(),
        orElse: () => plans.first,
      );

  static MidtransPaymentMethod findMethod(String code) => methods.firstWhere(
        (m) => m.code == code.trim(),
        orElse: () => methods.first,
      );
}
