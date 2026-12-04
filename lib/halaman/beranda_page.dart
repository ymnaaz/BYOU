import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import '../main.dart';
import '../models/product_model.dart';
import '../services/premium_access_helper.dart';

class BerandaPage extends StatelessWidget {
  final String activeTab;
  final bool isLoggedIn;
  final VoidCallback onStartAnalysis;
  final AnalysisResultModel? latestAnalysis;
  final AccountType accountType;
  final VoidCallback? onOpenHasil;
  final VoidCallback? onOpenRiwayat;
  final VoidCallback? onOpenRekomendasi;

  const BerandaPage({
    super.key,
    required this.activeTab,
    required this.isLoggedIn,
    required this.onStartAnalysis,
    this.latestAnalysis,
    this.accountType = AccountType.free,
    this.onOpenHasil,
    this.onOpenRiwayat,
    this.onOpenRekomendasi,
  });

  @override
  Widget build(BuildContext context) {
    if (activeTab == 'carakerja') {
      return _buildCaraKerja();
    }
    if (activeTab == 'tentang') {
      return _buildTentang();
    }
    return _buildBerandaUtama();
  }

  Widget _buildBerandaUtama() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Kenali warna\nyang paling\ncocok untukmu.',
          style: TextStyle(
            fontFamily: 'Georgia',
            fontSize: 30,
            height: 1.18,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Temukan skin tone, undertone, dan personal color melalui analisis warna kulit, lalu dapatkan rekomendasi makeup yang sesuai dengan kebutuhan kamu.',
          style: TextStyle(
            fontSize: 13.5,
            height: 1.5,
            color: CocokinColors.textBody,
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: onStartAnalysis,
            style: ElevatedButton.styleFrom(
              backgroundColor: CocokinColors.primaryMauve,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            child: const Text(
              'Mulai Analisis →',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const Icon(Icons.lock_outline, size: 14, color: CocokinColors.textMuted),
            const SizedBox(width: 6),
            Text(
              isLoggedIn
                  ? 'Akun sudah aktif, siap memulai analisis.'
                  : 'Login diperlukan untuk memulai analisis.',
              style: const TextStyle(fontSize: 11.5, color: CocokinColors.textMuted),
            ),
          ],
        ),
        const SizedBox(height: 22),

        // Tiga Langkah Sederhana sesuai Figma
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: CocokinColors.bgSoftPink,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              const Text(
                'CARA KERJA BYOU',
                style: TextStyle(
                  fontSize: 10.5,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w700,
                  color: CocokinColors.primaryMauve,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Tiga langkah sederhana',
                style: TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: CocokinColors.textDark,
                ),
              ),
              const SizedBox(height: 16),
              _buildStepItem(
                icon: Icons.camera_alt_outlined,
                num: '01',
                title: 'Unggah Foto',
                desc: 'Pilih foto wajah dengan pencahayaan yang jelas.',
              ),
              const SizedBox(height: 12),
              _buildStepItem(
                icon: Icons.auto_awesome_outlined,
                num: '02',
                title: 'Analisis Warna',
                desc: 'Sistem akan mengenali skintone, undertone, dan personal color kamu.',
              ),
              const SizedBox(height: 12),
              _buildStepItem(
                icon: Icons.shopping_bag_outlined,
                num: '03',
                title: 'Dapatkan Rekomendasi',
                desc: 'Lihat palet warna dan produk makeup yang sesuai denganmu.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),

        // Kartu Hasil Analisis Terakhir (jika sudah ada riwayat) atau Pratinjau Kolase
        if (latestAnalysis != null)
          _buildLatestAnalysisCard(latestAnalysis!)
        else
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: CocokinColors.borderLight),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 130,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFE3DC),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            for (final c in [
                              const Color(0xFF8C6258),
                              const Color(0xFFC6946E),
                              const Color(0xFFDEC4A1),
                              const Color(0xFF8EAE86),
                            ])
                              Container(
                                width: 12,
                                height: 12,
                                margin: const EdgeInsets.only(right: 4),
                                decoration: BoxDecoration(
                                  color: c,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Belum Ada Analisis',
                              style: TextStyle(
                                fontSize: 10,
                                color: CocokinColors.textMuted,
                              ),
                            ),
                            Text(
                              'Mulai Pindai',
                              style: TextStyle(
                                fontFamily: 'Georgia',
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: CocokinColors.textDark,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    height: 130,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: CocokinColors.bgSoftPink,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Palet Warna',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: CocokinColors.primaryMauve,
                          ),
                        ),
                        Row(
                          children: [
                            for (final c in [
                              const Color(0xFF6B381B),
                              const Color(0xFFC6946E),
                              const Color(0xFFE1BBA0),
                              const Color(0xFF8EAE86),
                            ])
                              Expanded(
                                child: Container(
                                  height: 32,
                                  margin: const EdgeInsets.only(right: 4),
                                  decoration: BoxDecoration(
                                    color: c,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildLatestAnalysisCard(AnalysisResultModel res) {
    final bool isPremium = accountType == AccountType.premium;
    final url = res.photoUrl;
    final localPath = res.localPhotoPath;

    Widget buildThumb() {
      Widget localFallback() {
        if (!kIsWeb && localPath != null && localPath.isNotEmpty) {
          final f = File(localPath);
          if (f.existsSync()) {
            return Image.file(f, width: 54, height: 54, fit: BoxFit.cover);
          }
        }
        return Container(
          width: 54,
          height: 54,
          color: CocokinColors.bgSoftPink,
          child: const Icon(
            Icons.face_retouching_natural,
            size: 24,
            color: CocokinColors.primaryMauve,
          ),
        );
      }

      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: (url != null &&
                (url.startsWith('http://') || url.startsWith('https://')))
            ? Image.network(
                url,
                width: 54,
                height: 54,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => localFallback(),
              )
            : localFallback(),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: CocokinColors.borderCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              buildThumb(),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Flexible(
                          child: Text(
                            'HASIL ANALISIS TERAKHIR',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              letterSpacing: 0.8,
                              fontWeight: FontWeight.w700,
                              color: CocokinColors.primaryMauve,
                            ),
                          ),
                        ),
                        if (res.createdAt != null &&
                            res.createdAt!.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Text(
                            res.createdAt!,
                            style: const TextStyle(
                              fontSize: 10,
                              color: CocokinColors.textMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isPremium
                          ? res.personalColor
                          : '${res.skinTone} • ${res.undertone} Undertone',
                      style: const TextStyle(
                        fontFamily: 'Georgia',
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: CocokinColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isPremium
                          ? 'Skin Tone ${res.skinTone} • ${res.undertone} Undertone'
                          : 'Personal Color terkunci (Premium)',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: CocokinColors.textBody,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: CocokinColors.bgMain,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: CocokinColors.borderLight),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: Color(res.skinToneHex),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          res.skinTone,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: CocokinColors.textDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: CocokinColors.bgMain,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: CocokinColors.borderLight),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: Color(res.undertoneHex),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          res.undertone,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: CocokinColors.textDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (isPremium && res.palette.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                for (final item in res.palette)
                  Expanded(
                    child: Container(
                      height: 22,
                      margin: const EdgeInsets.only(right: 5),
                      decoration: BoxDecoration(
                        color: Color((item['hex'] as num).toInt()),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              if (onOpenHasil != null)
                Expanded(
                  child: ElevatedButton(
                    onPressed: onOpenHasil,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: CocokinColors.primaryMauve,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'Lihat Hasil',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              if (onOpenHasil != null && onOpenRiwayat != null)
                const SizedBox(width: 8),
              if (onOpenRiwayat != null)
                Expanded(
                  child: OutlinedButton(
                    onPressed: onOpenRiwayat,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: CocokinColors.primaryMauve,
                      side: const BorderSide(color: CocokinColors.primaryMauve),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'Riwayat',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStepItem({
    required IconData icon,
    required String num,
    required String title,
    required String desc,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: CocokinColors.borderLight),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: CocokinColors.bgSoftPink,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: CocokinColors.primaryMauve),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  num,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: CocokinColors.textMuted,
                  ),
                ),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: CocokinColors.textDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  desc,
                  style: const TextStyle(
                    fontSize: 12,
                    color: CocokinColors.textBody,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCaraKerja() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'PANDUAN PENGGUNA',
          style: TextStyle(
            fontSize: 10.5,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w700,
            color: CocokinColors.primaryMauve,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Dari foto wajah hingga pilihan makeup yang lebih terarah.',
          style: TextStyle(
            fontFamily: 'Georgia',
            fontSize: 24,
            height: 1.2,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Kenali setiap tahapan BYOU, mulai dari persiapan foto hingga memahami hasil analisis dan memilih produk yang sesuai.',
          style: TextStyle(fontSize: 13, color: CocokinColors.textBody),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: CocokinColors.bgSoftPink,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SEBELUM MEMULAI',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: CocokinColors.primaryMauve,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Siapkan foto wajah yang jelas',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: CocokinColors.textDark,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Gunakan pencahayaan yang merata, hindari filter yang mengubah warna kulit, dan pastikan wajah terlihat jelas.',
                style: TextStyle(fontSize: 12.5, color: CocokinColors.textBody),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Pahami setiap tahapnya',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        const SizedBox(height: 12),
        _buildStageCard(
          stage: 'TAHAP 01',
          title: 'Masuk ke BYOU',
          desc: 'Buat akun atau masuk melalui halaman login sebelum memulai pengambilan foto.',
        ),
        const SizedBox(height: 10),
        _buildStageCard(
          stage: 'TAHAP 02',
          title: 'Unggah & periksa foto wajah',
          desc: 'Posisikan wajah pada panduan kamera lalu periksa pratinjau foto sebelum dianalisis.',
        ),
        const SizedBox(height: 10),
        _buildStageCard(
          stage: 'TAHAP 03',
          title: 'Pahami hasil analisis',
          desc: 'Hasil menampilkan skin tone, undertone, dan kategori personal color.',
        ),
        const SizedBox(height: 10),
        _buildStageCard(
          stage: 'TAHAP 04',
          title: 'Jelajahi rekomendasi produk',
          desc: 'Pilih kategori complexion, lip product, blush, atau eye makeup yang sesuai.',
        ),
      ],
    );
  }

  Widget _buildStageCard({
    required String stage,
    required String title,
    required String desc,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: CocokinColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            stage,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: CocokinColors.primaryMauve,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: CocokinColors.textDark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            desc,
            style: const TextStyle(fontSize: 12.5, color: CocokinColors.textBody),
          ),
        ],
      ),
    );
  }

  Widget _buildTentang() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'TENTANG BYOU',
          style: TextStyle(
            fontSize: 10.5,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w700,
            color: CocokinColors.primaryMauve,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Setiap warna punya ceritanya sendiri.',
          style: TextStyle(
            fontFamily: 'Georgia',
            fontSize: 25,
            height: 1.2,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'BYOU hadir untuk membantu kamu mengenali karakteristik warna kulit dan memahami referensi makeup yang sesuai agar setiap pilihan terasa lebih terarah dan personal.',
          style: TextStyle(fontSize: 13, color: CocokinColors.textBody),
        ),
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: onStartAnalysis,
          style: ElevatedButton.styleFrom(
            backgroundColor: CocokinColors.primaryMauve,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          child: const Text(
            'Kenali Personal Colormu →',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: CocokinColors.borderLight),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Apa itu BYOU?',
                style: TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: CocokinColors.textDark,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'BYOU — Personal Color & Makeup merupakan aplikasi personal color analysis yang membantu pengguna memahami skin tone, undertone, dan personal color, serta menemukan referensi makeup berdasarkan hasil analisis.',
                style: TextStyle(fontSize: 12.5, color: CocokinColors.textBody),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
