/// Standar penyeragaman status transaksi pembayaran dan langganan Premium BYOU
/// dalam Bahasa Indonesia secara konsisten.
///
/// Memisahkan secara tegas:
/// 1. Status Transaksi Pembayaran: Menunggu | Sukses | Gagal | Dibatalkan
/// 2. Status Langganan Premium:    Menunggu | Aktif | Kedaluwarsa
enum PaymentTransactionStatus {
  menunggu('Menunggu'),
  sukses('Sukses'),
  gagal('Gagal'),
  dibatalkan('Dibatalkan');

  final String label;
  const PaymentTransactionStatus(this.label);
}

enum PremiumSubscriptionStatus {
  menunggu('Menunggu'),
  aktif('Aktif'),
  kedaluwarsa('Kedaluwarsa');

  final String label;
  const PremiumSubscriptionStatus(this.label);
}

class PaymentStatusHelper {
  /// Batas waktu pembayaran resmi yang dikonfigurasi pada Midtrans Snap BYOU
  /// (`supabase/functions/create-payment/index.ts`: `expiry: { unit: 'minutes', duration: 60 }`).
  static const int paymentExpiryMinutes = 60;

  /// Opsi filter status transaksi Bahasa Indonesia untuk Admin Panel.
  static const List<String> transactionFilterOptions = [
    'Semua',
    'Menunggu',
    'Sukses',
    'Gagal',
    'Dibatalkan',
  ];

  /// Memetakan baris transaksi / langganan (`public.premium_subscriptions`)
  /// ke 4 status transaksi pembayaran standar Bahasa Indonesia:
  /// `Menunggu`, `Sukses`, `Gagal`, `Dibatalkan`.
  ///
  /// Aturan konsistensi:
  /// - Transaksi yang sudah terverifikasi berhasil (`paid_at` terisi, `status == 'active'`,
  ///   atau `midtrans_status == 'settlement'/'capture'`) tetap **Sukses**, meskipun
  ///   masa aktif langganan Premium (`expires_at`) telah berakhir (`Kedaluwarsa`).
  /// - Transaksi yang belum dibayar hingga batas waktu pembayaran Midtrans habis
  ///   (`midtrans_status == 'expire'` atau `status == 'expired'` tanpa `paid_at`)
  ///   dipetakan ke **Gagal**.
  static PaymentTransactionStatus resolveTransactionStatus(
    Map<String, dynamic> tx,
  ) {
    final status = (tx['status'] ?? '').toString().trim().toLowerCase();
    final midtransStatus =
        (tx['midtrans_status'] ?? '').toString().trim().toLowerCase();
    final paidAt = (tx['paid_at'] ?? '').toString().trim();

    return resolveTransactionStatusFromFields(
      status: status,
      midtransStatus: midtransStatus,
      paidAt: paidAt,
    );
  }

  static PaymentTransactionStatus resolveTransactionStatusFromFields({
    required String status,
    String midtransStatus = '',
    String paidAt = '',
  }) {
    final st = status.trim().toLowerCase();
    final mt = midtransStatus.trim().toLowerCase();
    final hasPaidAt = paidAt.trim().isNotEmpty;

    // 1. Dibatalkan (jika belum pernah sukses)
    if ((st == 'cancelled' || st == 'canceled' || mt == 'cancel') &&
        !hasPaidAt &&
        st != 'active' &&
        mt != 'settlement') {
      return PaymentTransactionStatus.dibatalkan;
    }

    // 2. Sukses: pembayaran telah terverifikasi berhasil (tidak pernah turun ke Gagal
    //    hanya karena langganan berakhir / status == 'expired' dengan paid_at terisi)
    final bool isVerifiedSettlement = mt == 'settlement' || mt == 'capture';
    if (st == 'active' ||
        isVerifiedSettlement ||
        (hasPaidAt && st != 'refunded' && mt != 'refund')) {
      return PaymentTransactionStatus.sukses;
    }

    // 3. Gagal: ditolak, gagal, refund, atau batas waktu pembayaran habis sebelum dibayar
    if (st == 'failed' ||
        st == 'expired' ||
        st == 'refunded' ||
        mt == 'deny' ||
        mt == 'failure' ||
        mt == 'expire' ||
        mt == 'refund' ||
        mt == 'partial_refund' ||
        mt == 'chargeback' ||
        mt == 'partial_chargeback') {
      return PaymentTransactionStatus.gagal;
    }

    // 4. Default: Menunggu pembayaran
    return PaymentTransactionStatus.menunggu;
  }

  /// Memetakan baris langganan (`public.premium_subscriptions`) ke 3 status
  /// langganan Premium standar Bahasa Indonesia (`Menunggu`, `Aktif`, `Kedaluwarsa`),
  /// atau `null` jika transaksi gagal/dibatalkan sehingga langganan tidak pernah aktif.
  static PremiumSubscriptionStatus? resolveSubscriptionStatus(
    Map<String, dynamic> sub, {
    DateTime? now,
  }) {
    final txStatus = resolveTransactionStatus(sub);
    if (txStatus == PaymentTransactionStatus.menunggu) {
      return PremiumSubscriptionStatus.menunggu;
    }
    if (txStatus == PaymentTransactionStatus.gagal ||
        txStatus == PaymentTransactionStatus.dibatalkan) {
      return null;
    }

    // Transaksi Sukses -> cek masa aktif langganan (`expires_at`)
    final rawExpiry = (sub['expires_at'] ?? '').toString().trim();
    if (rawExpiry.isEmpty) {
      // Paket Lifetime (tanpa batas waktu)
      return PremiumSubscriptionStatus.aktif;
    }
    final parsedExpiry = DateTime.tryParse(rawExpiry);
    if (parsedExpiry == null) {
      return PremiumSubscriptionStatus.aktif;
    }
    final refNow = now ?? DateTime.now();
    return parsedExpiry.isAfter(refNow)
        ? PremiumSubscriptionStatus.aktif
        : PremiumSubscriptionStatus.kedaluwarsa;
  }

  /// Memetakan status langganan profil pengguna (`public.profiles`).
  static PremiumSubscriptionStatus? resolveProfileSubscriptionStatus({
    required bool isPremiumFlag,
    String? premiumExpiresAt,
    DateTime? now,
  }) {
    final rawExp = (premiumExpiresAt ?? '').trim();
    if (isPremiumFlag) {
      if (rawExp.isEmpty) return PremiumSubscriptionStatus.aktif;
      final parsed = DateTime.tryParse(rawExp);
      if (parsed == null) return PremiumSubscriptionStatus.aktif;
      return parsed.isAfter(now ?? DateTime.now())
          ? PremiumSubscriptionStatus.aktif
          : PremiumSubscriptionStatus.kedaluwarsa;
    }
    if (rawExp.isNotEmpty) {
      final parsed = DateTime.tryParse(rawExp);
      if (parsed != null && !parsed.isAfter(now ?? DateTime.now())) {
        return PremiumSubscriptionStatus.kedaluwarsa;
      }
    }
    return null;
  }

  /// Pesan ramah pengguna dalam Bahasa Indonesia untuk status hasil cek pembayaran.
  static String buildUserStatusMessage({
    required String status,
    String midtransStatus = '',
  }) {
    final txStatus = resolveTransactionStatusFromFields(
      status: status,
      midtransStatus: midtransStatus,
    );
    switch (txStatus) {
      case PaymentTransactionStatus.sukses:
        return 'Status Pembayaran: Sukses. Langganan BYOU Premium kamu kini Aktif.';
      case PaymentTransactionStatus.menunggu:
        return 'Status Pembayaran: Menunggu. Pembayaran belum diselesaikan di halaman Midtrans, silakan selesaikan pembayaran lalu cek kembali.';
      case PaymentTransactionStatus.dibatalkan:
        return 'Status Pembayaran: Dibatalkan. Transaksi telah dibatalkan, silakan buat transaksi baru untuk melanjutkan upgrade Premium.';
      case PaymentTransactionStatus.gagal:
        return 'Status Pembayaran: Gagal. Batas waktu pembayaran telah habis atau transaksi tidak berhasil, silakan buat transaksi baru untuk melanjutkan upgrade Premium.';
    }
  }
}
