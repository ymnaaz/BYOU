import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import '../main.dart';
import '../models/product_model.dart';
import '../services/api_service.dart';
import '../services/premium_access_helper.dart';
import '../services/supabase_config.dart';

class RiwayatPage extends StatefulWidget {
  final String userEmail;
  final String? userId;
  final AccountType accountType;
  final String? activeAnalysisId;
  final VoidCallback onGoToRekomendasi;
  final VoidCallback onNewAnalysis;
  final ValueChanged<AnalysisHistorySession>? onSelectSession;
  final ValueChanged<AnalysisHistorySession>? onUseSessionResult;
  final ValueChanged<String>? onSessionDeleted;
  final List<AnalysisHistorySession>? initialSessions;

  const RiwayatPage({
    super.key,
    required this.userEmail,
    this.userId,
    this.accountType = AccountType.free,
    this.activeAnalysisId,
    required this.onGoToRekomendasi,
    required this.onNewAnalysis,
    this.onSelectSession,
    this.onUseSessionResult,
    this.onSessionDeleted,
    this.initialSessions,
  });

  @override
  State<RiwayatPage> createState() => _RiwayatPageState();
}

class _RiwayatPageState extends State<RiwayatPage> {
  List<AnalysisHistorySession> _historyList = [];
  bool _isLoading = true;
  String? _deletingId;
  String? _loadErrorMsg;

  @override
  void initState() {
    super.initState();
    if (widget.initialSessions != null) {
      _historyList = List<AnalysisHistorySession>.from(widget.initialSessions!);
      _isLoading = false;
    } else {
      _loadHistory();
    }
  }

  Future<void> _loadHistory() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _loadErrorMsg = null;
      });
    }
    final data = await ApiService.fetchHistorySessions(
      userId: widget.userId,
      email: widget.userEmail,
    );
    final err = SupabaseConfig.clientOrNull != null
        ? ApiService.lastHistoryError
        : null;
    if (mounted) {
      setState(() {
        _historyList = data;
        _loadErrorMsg = err;
        _isLoading = false;
      });
    }
  }

  Future<void> _confirmAndDeleteSession(AnalysisHistorySession session) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: CocokinColors.bgMain,
        title: const Text(
          'Hapus Riwayat Analisis?',
          style: TextStyle(
            fontFamily: 'Georgia',
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: Color(0xFF9E3A3A),
          ),
        ),
        content: Text(
          'Sesi analisis pada ${session.createdAt} (${session.skinTone} • ${session.undertone}) akan dihapus dari riwayat akunmu.',
          style: const TextStyle(
            fontSize: 12.5,
            color: CocokinColors.textBody,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Batal',
              style: TextStyle(color: CocokinColors.textDark),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF9E3A3A),
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _deletingId = session.analysisId);
    final deleted = await ApiService.deleteHistory(
      analysisId: session.analysisId,
      userId: widget.userId,
      email: widget.userEmail,
    );

    if (!mounted) return;
    setState(() => _deletingId = null);

    if (deleted) {
      setState(() {
        _historyList.removeWhere((s) => s.analysisId == session.analysisId);
      });
      widget.onSessionDeleted?.call(session.analysisId);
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
            ApiService.lastHistoryError ?? 'Gagal menghapus riwayat analisis.',
            style: const TextStyle(fontSize: 12),
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  Widget _buildThumbnail(AnalysisHistorySession item) {
    final url = item.photoUrl;
    final localPath = item.localPhotoPath;

    Widget localFallback() {
      if (!kIsWeb && localPath != null && localPath.isNotEmpty) {
        final f = File(localPath);
        if (f.existsSync()) {
          return Image.file(f, width: 48, height: 48, fit: BoxFit.cover);
        }
      }
      return Container(
        width: 48,
        height: 48,
        color: CocokinColors.bgSoftPink,
        child: const Icon(
          Icons.face_retouching_natural,
          size: 22,
          color: CocokinColors.primaryMauve,
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: (url != null &&
              (url.startsWith('http://') || url.startsWith('https://')))
          ? Image.network(
              url,
              width: 48,
              height: 48,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => localFallback(),
            )
          : localFallback(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final latestSession =
        _historyList.isNotEmpty ? _historyList.first : null;
    final bool latestDiffersFromActive = latestSession != null &&
        widget.activeAnalysisId != null &&
        widget.activeAnalysisId != latestSession.analysisId;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'RIWAYAT ANALISIS',
          style: TextStyle(
            fontSize: 10.5,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w700,
            color: CocokinColors.primaryMauve,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Catatan Hasil Color\nAnalysis Kamu',
          style: TextStyle(
            fontSize: 21,
            height: 1.25,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Pilih sesi analisis untuk melihat kembali foto, memilih hasil aktif, atau menghapus riwayat.',
          style: TextStyle(fontSize: 12.5, color: CocokinColors.textBody),
        ),
        const SizedBox(height: 14),

        if (latestDiffersFromActive && widget.onUseSessionResult != null) ...[
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: CocokinColors.bgSoftPink,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: CocokinColors.borderCard),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tersedia Hasil Analisis Terbaru',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: CocokinColors.textDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Hasil terbaru (${latestSession.createdAt}: ${latestSession.skinTone} • ${latestSession.undertone}) berbeda dari hasil yang sedang dipakai saat ini.',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: CocokinColors.textBody,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () =>
                        widget.onUseSessionResult!(latestSession),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: CocokinColors.primaryMauve,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'Gunakan Hasil Analisis Terbaru',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        if (_isLoading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(
                color: CocokinColors.primaryMauve,
              ),
            ),
          )
        else if (_loadErrorMsg != null && _loadErrorMsg!.isNotEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFFFBEAEA),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2B3B3)),
            ),
            child: Column(
              children: [
                Text(
                  _loadErrorMsg!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF9E3A3A),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _loadHistory,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text(
                    'Muat Ulang Riwayat',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF9E3A3A),
                    side: const BorderSide(color: Color(0xFFE2B3B3)),
                  ),
                ),
              ],
            ),
          )
        else if (_historyList.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: CocokinColors.borderLight),
            ),
            child: const Text(
              'Belum ada riwayat analisis yang tersimpan.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: CocokinColors.textBody),
            ),
          )
        else
          for (int i = 0; i < _historyList.length; i++) ...[
            Builder(
              builder: (context) {
                final item = _historyList[i];
                final isLatest = i == 0;
                final isActive = widget.activeAnalysisId != null &&
                    widget.activeAnalysisId == item.analysisId;
                final isDeleting = _deletingId == item.analysisId;

                return GestureDetector(
                  onTap: () {
                    if (widget.onSelectSession != null) {
                      widget.onSelectSession!(item);
                    } else {
                      widget.onGoToRekomendasi();
                    }
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isActive
                            ? CocokinColors.primaryMauve
                            : CocokinColors.borderCard,
                        width: isActive ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildThumbnail(item),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: CocokinColors.bgSoftPink,
                                          borderRadius:
                                              BorderRadius.circular(99),
                                        ),
                                        child: Text(
                                          item.createdAt,
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                            color: CocokinColors.textDark,
                                          ),
                                        ),
                                      ),
                                      if (isLatest)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFEAF3EC),
                                            borderRadius:
                                                BorderRadius.circular(99),
                                          ),
                                          child: const Text(
                                            'Terbaru',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFF2E6B3E),
                                            ),
                                          ),
                                        ),
                                      if (isActive)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: CocokinColors.primaryMauve,
                                            borderRadius:
                                                BorderRadius.circular(99),
                                          ),
                                          child: const Text(
                                            'Dipakai',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    widget.accountType == AccountType.premium
                                        ? 'Personal Color: ${item.personalColor}'
                                        : 'Personal Color: Terkunci (Premium)',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: CocokinColors.primaryMauve,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Hapus Riwayat',
                              onPressed: isDeleting
                                  ? null
                                  : () => _confirmAndDeleteSession(item),
                              icon: isDeleting
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Color(0xFF9E3A3A),
                                      ),
                                    )
                                  : const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 20,
                                      color: Color(0xFF9E3A3A),
                                    ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _buildMiniStat(
                                label: 'Skin Tone',
                                value: item.skinTone,
                                dotColor: Color(item.skinToneHex),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _buildMiniStat(
                                label: 'Undertone',
                                value: item.undertone,
                                dotColor: Color(item.undertoneHex),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () {
                                  if (widget.onSelectSession != null) {
                                    widget.onSelectSession!(item);
                                  } else {
                                    widget.onGoToRekomendasi();
                                  }
                                },
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: CocokinColors.primaryMauve,
                                  side: const BorderSide(
                                    color: CocokinColors.primaryMauve,
                                  ),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 10),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child: const Text(
                                  'Detail Sesi',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            if (widget.onUseSessionResult != null &&
                                !isActive) ...[
                              const SizedBox(width: 8),
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: () =>
                                      widget.onUseSessionResult!(item),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: CocokinColors.primaryMauve,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: const Text(
                                    'Gunakan Hasil Ini',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
          ],

        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: widget.onNewAnalysis,
            style: ElevatedButton.styleFrom(
              backgroundColor: CocokinColors.primaryMauve,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text(
              'Mulai Analisis Baru',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMiniStat({
    required String label,
    required String value,
    required Color dotColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: CocokinColors.bgMain,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: CocokinColors.borderLight),
      ),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: CocokinColors.textDark,
                  ),
                ),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: CocokinColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
