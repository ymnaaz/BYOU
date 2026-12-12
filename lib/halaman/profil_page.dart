import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import '../main.dart';
import '../services/api_service.dart';
import '../services/app_storage_helper.dart';

class ProfilPage extends StatefulWidget {
  final String? userName;
  final String? userEmail;
  final String? profilePhotoPath;
  final bool isPremium;
  final bool isAdmin;
  final VoidCallback onLogin;
  final VoidCallback onLogout;
  final VoidCallback onOpenRiwayat;
  final VoidCallback onOpenCaraKerja;
  final VoidCallback onUnlockPremium;
  final VoidCallback? onOpenPremiumPage;
  final VoidCallback? onOpenAdminPanel;
  final Future<void> Function()? onDeleteAccount;
  final void Function(String newName, String newEmail, String? photoPath)?
      onProfileUpdated;

  const ProfilPage({
    super.key,
    required this.userName,
    required this.userEmail,
    this.profilePhotoPath,
    required this.isPremium,
    this.isAdmin = false,
    required this.onLogin,
    required this.onLogout,
    required this.onOpenRiwayat,
    required this.onOpenCaraKerja,
    required this.onUnlockPremium,
    this.onOpenPremiumPage,
    this.onOpenAdminPanel,
    this.onDeleteAccount,
    this.onProfileUpdated,
  });

  @override
  State<ProfilPage> createState() => _ProfilPageState();
}

class _ProfilPageState extends State<ProfilPage> {
  int _historyCount = 0;
  bool _isLoadingHistory = false;
  Uint8List? _localPhotoBytes;
  String? _localPhotoPath;
  String? _remotePhotoUrl;

  @override
  void initState() {
    super.initState();
    _loadProfilePhoto();
    _fetchRemoteProfilePhoto();
    _fetchHistoryStats();
  }

  @override
  void didUpdateWidget(covariant ProfilPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userEmail != widget.userEmail ||
        oldWidget.profilePhotoPath != widget.profilePhotoPath) {
      _loadProfilePhoto();
      _fetchRemoteProfilePhoto();
    }
    if (oldWidget.userEmail != widget.userEmail) {
      _fetchHistoryStats();
    }
  }

  Future<void> _fetchRemoteProfilePhoto() async {
    final signedUrl = await ApiService.fetchProfilePhotoSignedUrl();
    if (!mounted) return;
    if (signedUrl != null && signedUrl.isNotEmpty) {
      setState(() => _remotePhotoUrl = signedUrl);
    }
  }

  void _loadProfilePhoto() {
    if (kIsWeb) return;
    final path = widget.profilePhotoPath ??
        (widget.userEmail != null
            ? AppStorageHelper.getProfilePhotoPath(widget.userEmail!)
            : null);
    if (path != null && path.isNotEmpty) {
      final f = File(path);
      if (f.existsSync()) {
        try {
          _localPhotoPath = path;
          _localPhotoBytes = f.readAsBytesSync();
          return;
        } catch (_) {}
      }
    }
    _localPhotoPath = null;
    _localPhotoBytes = null;
  }

  Future<String?> _pickAndSaveProfilePhoto(ImageSource source) async {
    final email = widget.userEmail ?? '';
    if (email.isEmpty) return null;
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        preferredCameraDevice: CameraDevice.front,
        maxWidth: 720,
        maxHeight: 720,
        imageQuality: 85,
      );
      if (picked == null) return null;
      final bytes = await picked.readAsBytes();
      final savedPath = await AppStorageHelper.saveProfilePhoto(
        email: email,
        bytes: bytes,
      );
      final uploaded = await ApiService.uploadProfilePhoto(bytes: bytes);
      if (!mounted) return savedPath;
      setState(() {
        _localPhotoBytes = bytes;
        _localPhotoPath = savedPath ?? picked.path;
        if (uploaded?.signedUrl != null) {
          _remotePhotoUrl = uploaded!.signedUrl;
        }
      });
      widget.onProfileUpdated?.call(
        widget.userName ?? email.split('@').first,
        email,
        _localPhotoPath,
      );
      return _localPhotoPath;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: CocokinColors.textDark,
            content: Text(
              'Tidak dapat mengambil foto profil. Periksa izin kamera atau galeri.',
              style: TextStyle(fontSize: 12),
            ),
          ),
        );
      }
      return null;
    }
  }

  void _showPhotoSourceSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: CocokinColors.bgMain,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Ubah Foto Profil',
              style: TextStyle(
                fontFamily: 'Georgia',
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: CocokinColors.textDark,
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.camera_alt_outlined,
                color: CocokinColors.primaryMauve,
              ),
              title: const Text(
                'Ambil dari Kamera',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: CocokinColors.textDark,
                ),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                await _pickAndSaveProfilePhoto(ImageSource.camera);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.photo_library_outlined,
                color: CocokinColors.primaryMauve,
              ),
              title: const Text(
                'Pilih dari Galeri',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: CocokinColors.textDark,
                ),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                await _pickAndSaveProfilePhoto(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showProfileSettingsDialog() async {
    final nameCtrl = TextEditingController(text: widget.userName ?? '');
    final emailCtrl = TextEditingController(text: widget.userEmail ?? '');
    Uint8List? previewBytes = _localPhotoBytes;
    String? previewPath = _localPhotoPath;
    bool isSaving = false;
    String? errorMsg;

    final savedMessage = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            Future<void> pickInDialog(ImageSource source) async {
              try {
                final picker = ImagePicker();
                final picked = await picker.pickImage(
                  source: source,
                  preferredCameraDevice: CameraDevice.front,
                  maxWidth: 720,
                  maxHeight: 720,
                  imageQuality: 85,
                );
                if (picked == null) return;
                final bytes = await picked.readAsBytes();
                if (!ctx.mounted) return;
                setDialogState(() {
                  previewBytes = bytes;
                  previewPath = picked.path;
                });
              } catch (_) {
                if (!ctx.mounted) return;
                setDialogState(
                  () => errorMsg = 'Gagal mengambil foto dari perangkat.',
                );
              }
            }

            return AlertDialog(
              backgroundColor: CocokinColors.bgMain,
              title: const Text(
                'Pengaturan Profil',
                style: TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: CocokinColors.textDark,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Column(
                        children: [
                          CircleAvatar(
                            radius: 34,
                            backgroundColor: CocokinColors.bgSoftPink,
                            backgroundImage: previewBytes != null
                                ? MemoryImage(previewBytes!)
                                : null,
                            child: previewBytes == null
                                ? Text(
                                    (nameCtrl.text.trim().isNotEmpty
                                            ? nameCtrl.text.trim()[0]
                                            : 'C')
                                        .toUpperCase(),
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w700,
                                      color: CocokinColors.primaryMauve,
                                    ),
                                  )
                                : null,
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              OutlinedButton.icon(
                                onPressed: isSaving
                                    ? null
                                    : () => pickInDialog(ImageSource.camera),
                                icon: const Icon(
                                  Icons.camera_alt_outlined,
                                  size: 14,
                                ),
                                label: const Text(
                                  'Kamera',
                                  style: TextStyle(fontSize: 11.5),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: CocokinColors.primaryMauve,
                                  side: const BorderSide(
                                    color: CocokinColors.borderCard,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                onPressed: isSaving
                                    ? null
                                    : () => pickInDialog(ImageSource.gallery),
                                icon: const Icon(
                                  Icons.photo_library_outlined,
                                  size: 14,
                                ),
                                label: const Text(
                                  'Galeri',
                                  style: TextStyle(fontSize: 11.5),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: CocokinColors.primaryMauve,
                                  side: const BorderSide(
                                    color: CocokinColors.borderCard,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (errorMsg != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(8),
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFBEAEA),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          errorMsg!,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF9E3A3A),
                          ),
                        ),
                      ),
                    ],
                    const Text(
                      'Nama',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: CocokinColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextField(
                      controller: nameCtrl,
                      style: const TextStyle(
                        fontSize: 13,
                        color: CocokinColors.textDark,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Masukkan nama kamu',
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Akun (Email)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: CocokinColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextField(
                      controller: emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      style: const TextStyle(
                        fontSize: 13,
                        color: CocokinColors.textDark,
                      ),
                      decoration: InputDecoration(
                        hintText: 'nama@gmail.com',
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(ctx),
                  child: const Text(
                    'Batal',
                    style: TextStyle(color: CocokinColors.textMuted),
                  ),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final newName = nameCtrl.text.trim();
                          final newEmail = emailCtrl.text.trim().toLowerCase();
                          if (newName.isEmpty || newEmail.isEmpty) {
                            setDialogState(
                              () => errorMsg = 'Nama dan akun email wajib diisi.',
                            );
                            return;
                          }
                          if (!ApiService.isValidEmail(newEmail)) {
                            setDialogState(
                              () => errorMsg =
                                  'Format email tidak valid (contoh: nama@gmail.com).',
                            );
                            return;
                          }

                          setDialogState(() {
                            errorMsg = null;
                            isSaving = true;
                          });

                          final currentEmail = (widget.userEmail ?? '').trim();
                          final res = await ApiService.updateUserProfile(
                            currentEmail: currentEmail,
                            newName: newName,
                            newEmail: newEmail,
                          );

                          if (!ctx.mounted) return;
                          if (res['success'] != true) {
                            setDialogState(() {
                              isSaving = false;
                              errorMsg = res['message'] as String? ??
                                  'Gagal memperbarui profil.';
                            });
                            return;
                          }

                          String? finalPhotoPath = previewPath;
                          String? uploadedSignedUrl;
                          if (previewBytes != null) {
                            finalPhotoPath =
                                await AppStorageHelper.saveProfilePhoto(
                              email: newEmail,
                              bytes: previewBytes!,
                            );
                            final uploaded = await ApiService.uploadProfilePhoto(
                              bytes: previewBytes!,
                            );
                            uploadedSignedUrl = uploaded?.signedUrl;
                          }

                          final updatedUserMap = res['user'] as Map?;
                          final effectiveEmail =
                              (updatedUserMap?['email'] as String?)
                                      ?.trim()
                                      .toLowerCase() ??
                                  newEmail;

                          if (mounted) {
                            setState(() {
                              _localPhotoBytes = previewBytes;
                              _localPhotoPath = finalPhotoPath;
                              if (uploadedSignedUrl != null) {
                                _remotePhotoUrl = uploadedSignedUrl;
                              }
                            });
                          }

                          widget.onProfileUpdated?.call(
                            newName,
                            effectiveEmail.isNotEmpty ? effectiveEmail : newEmail,
                            finalPhotoPath,
                          );

                          if (!ctx.mounted) return;
                          Navigator.pop(
                            ctx,
                            res['message'] as String? ??
                                'Profil berhasil diperbarui.',
                          );
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: CocokinColors.primaryMauve,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(isSaving ? 'Menyimpan...' : 'Simpan'),
                ),
              ],
            );
          },
        );
      },
    );

    if (savedMessage != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: CocokinColors.textDark,
          content: Text(
            savedMessage,
            style: const TextStyle(fontSize: 12),
          ),
        ),
      );
    }
  }

  Future<void> _fetchHistoryStats() async {
    final email = widget.userEmail ?? '';
    if (email.isEmpty) return;

    setState(() => _isLoadingHistory = true);
    final list = await ApiService.fetchHistory(email: email);
    if (mounted) {
      setState(() {
        _historyCount = list.length;
        _isLoadingHistory = false;
      });
    }
  }

  void _showAboutDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: CocokinColors.bgMain,
        title: const Text(
          'Tentang BYOU',
          style: TextStyle(
            fontFamily: 'Georgia',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'BYOU — Personal Color & Makeup • Versi 1.0.0',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
                color: CocokinColors.primaryMauve,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'BYOU membantu kamu mengenali skin tone, undertone, dan kategori personal color untuk memilih shade makeup yang paling sesuai.',
              style: TextStyle(
                fontSize: 12.5,
                color: CocokinColors.textBody,
                height: 1.45,
              ),
            ),
            SizedBox(height: 12),
            Text(
              'Proyek Mata Kuliah IPPL\nInstitut Teknologi Kalimantan',
              style: TextStyle(fontSize: 11.5, color: CocokinColors.textMuted),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Tutup',
              style: TextStyle(
                color: CocokinColors.primaryMauve,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showChangePasswordDialog() async {
    final oldPassCtrl = TextEditingController();
    final newPassCtrl = TextEditingController();
    final confirmPassCtrl = TextEditingController();
    bool obscureOld = true;
    bool obscureNew = true;
    bool obscureConfirm = true;
    bool isSaving = false;
    String? errorMsg;

    final successMessage = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            Widget buildPassField({
              required TextEditingController controller,
              required String label,
              required String hint,
              required bool obscure,
              required VoidCallback onToggle,
            }) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: CocokinColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  TextField(
                    controller: controller,
                    obscureText: obscure,
                    style: const TextStyle(
                      fontSize: 13,
                      color: CocokinColors.textDark,
                    ),
                    decoration: InputDecoration(
                      hintText: hint,
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      suffixIcon: IconButton(
                        onPressed: onToggle,
                        icon: Icon(
                          obscure
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 18,
                          color: CocokinColors.textMuted,
                        ),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
              );
            }

            return AlertDialog(
              backgroundColor: CocokinColors.bgMain,
              title: const Text(
                'Ubah Password',
                style: TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: CocokinColors.textDark,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (errorMsg != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(8),
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFBEAEA),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          errorMsg!,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF9E3A3A),
                          ),
                        ),
                      ),
                    ],
                    buildPassField(
                      controller: oldPassCtrl,
                      label: 'Password Lama',
                      hint: 'Masukkan password saat ini',
                      obscure: obscureOld,
                      onToggle: () =>
                          setDialogState(() => obscureOld = !obscureOld),
                    ),
                    const SizedBox(height: 10),
                    buildPassField(
                      controller: newPassCtrl,
                      label: 'Password Baru',
                      hint: 'Minimal 8 karakter',
                      obscure: obscureNew,
                      onToggle: () =>
                          setDialogState(() => obscureNew = !obscureNew),
                    ),
                    const SizedBox(height: 10),
                    buildPassField(
                      controller: confirmPassCtrl,
                      label: 'Konfirmasi Password Baru',
                      hint: 'Ulangi password baru',
                      obscure: obscureConfirm,
                      onToggle: () => setDialogState(
                        () => obscureConfirm = !obscureConfirm,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(ctx),
                  child: const Text(
                    'Batal',
                    style: TextStyle(color: CocokinColors.textMuted),
                  ),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final oldPass = oldPassCtrl.text.trim();
                          final newPass = newPassCtrl.text.trim();
                          final confirmPass = confirmPassCtrl.text.trim();

                          if (oldPass.isEmpty || newPass.isEmpty) {
                            setDialogState(
                              () => errorMsg =
                                  'Password lama dan password baru wajib diisi.',
                            );
                            return;
                          }
                          if (newPass.length < 8) {
                            setDialogState(
                              () => errorMsg =
                                  'Password baru minimal 8 karakter.',
                            );
                            return;
                          }
                          if (newPass != confirmPass) {
                            setDialogState(
                              () => errorMsg =
                                  'Password baru dan konfirmasi tidak cocok.',
                            );
                            return;
                          }

                          setDialogState(() {
                            errorMsg = null;
                            isSaving = true;
                          });

                          final res = await ApiService.changePassword(
                            email: widget.userEmail ?? '',
                            oldPassword: oldPass,
                            newPassword: newPass,
                          );

                          if (!ctx.mounted) return;
                          if (res['success'] == true) {
                            Navigator.pop(
                              ctx,
                              res['message'] as String? ??
                                  'Password berhasil diperbarui.',
                            );
                          } else {
                            setDialogState(() {
                              isSaving = false;
                              errorMsg = res['message'] as String? ??
                                  'Gagal memperbarui password.';
                            });
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: CocokinColors.primaryMauve,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(isSaving ? 'Menyimpan...' : 'Simpan'),
                ),
              ],
            );
          },
        );
      },
    );

    if (successMessage != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: CocokinColors.textDark,
          content: Text(
            successMessage,
            style: const TextStyle(fontSize: 12),
          ),
        ),
      );
    }
  }

  Future<bool> _showIdentityConfirmDialog({
    required String title,
    required String description,
    required String confirmLabel,
    required String loadingLabel,
    required Color accentColor,
    required Future<void> Function() onVerifiedAction,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _IdentityConfirmDialog(
        title: title,
        description: description,
        confirmLabel: confirmLabel,
        loadingLabel: loadingLabel,
        accentColor: accentColor,
        expectedEmail: widget.userEmail ?? '',
        onVerifiedAction: onVerifiedAction,
      ),
    );
    return result == true;
  }

  Future<void> _showLogoutConfirmDialog() async {
    await _showIdentityConfirmDialog(
      title: 'Konfirmasi Keluar Akun',
      description:
          'Masukkan email dan password akun yang sedang digunakan untuk mengonfirmasi keluar akun.',
      confirmLabel: 'Konfirmasi Keluar',
      loadingLabel: 'Memverifikasi...',
      accentColor: CocokinColors.primaryMauve,
      onVerifiedAction: () async {
        widget.onLogout();
      },
    );
  }

  Future<void> _showDeleteAccountConfirmDialog() async {
    final proceedToVerify = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: CocokinColors.bgMain,
          title: const Text(
            'Hapus Akun Permanen?',
            style: TextStyle(
              fontFamily: 'Georgia',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Color(0xFF9E3A3A),
            ),
          ),
          content: const Text(
            'Tindakan ini bersifat permanen dan tidak dapat dibatalkan. Akun, status membership, serta seluruh riwayat hasil analisis kamu akan dihapus.',
            style: TextStyle(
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
                style: TextStyle(
                  color: CocokinColors.textDark,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF9E3A3A),
                foregroundColor: Colors.white,
              ),
              child: const Text('Ya, Hapus Akun'),
            ),
          ],
        );
      },
    );

    if (proceedToVerify != true || !mounted) return;

    final deleted = await _showIdentityConfirmDialog(
      title: 'Konfirmasi Identitas',
      description:
          'Untuk melanjutkan penghapusan akun permanen, masukkan email dan password akun yang sedang digunakan.',
      confirmLabel: 'Verifikasi & Hapus',
      loadingLabel: 'Menghapus...',
      accentColor: const Color(0xFF9E3A3A),
      onVerifiedAction: () async {
        if (widget.onDeleteAccount != null) {
          await widget.onDeleteAccount!();
        }
      },
    );

    if (deleted && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: CocokinColors.textDark,
          content: Text(
            'Akun kamu telah dihapus secara permanen.',
            style: TextStyle(fontSize: 12),
          ),
        ),
      );
    }
  }

  void _showPremiumSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: CocokinColors.bgMain,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
                'Buka Hasil Personal Color Lengkap',
                style: TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: CocokinColors.textDark,
                ),
              ),
              const SizedBox(height: 12),
              _buildBenefitRow('Membuka kategori Personal Color musiman'),
              const SizedBox(height: 8),
              _buildBenefitRow('Akses palet warna lengkap hasil analisis'),
              const SizedBox(height: 8),
              _buildBenefitRow('Simpan riwayat hasil tes ke akun tanpa batas'),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    (widget.onOpenPremiumPage ?? widget.onUnlockPremium)();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: CocokinColors.primaryMauve,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'Aktifkan Premium Sekarang',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBenefitRow(String text) {
    return Row(
      children: [
        const Icon(
          Icons.check_circle_outline,
          size: 16,
          color: CocokinColors.primaryMauve,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 12.5,
              color: CocokinColors.textBody,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLoggedIn = widget.userName != null && widget.userName!.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'AKUN SAYA',
          style: TextStyle(
            fontSize: 10.5,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w700,
            color: CocokinColors.primaryMauve,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Profil & Pengaturan',
          style: TextStyle(
            fontFamily: 'Georgia',
            fontSize: 25,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        const SizedBox(height: 16),

        // Kartu Informasi Akun
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: CocokinColors.borderLight),
          ),
          child: isLoggedIn
              ? Row(
                  children: [
                    GestureDetector(
                      onTap: _showPhotoSourceSheet,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          CircleAvatar(
                            radius: 27,
                            backgroundColor: CocokinColors.bgSoftPink,
                            backgroundImage: _localPhotoBytes != null
                                ? MemoryImage(_localPhotoBytes!)
                                : (_remotePhotoUrl != null
                                    ? NetworkImage(_remotePhotoUrl!)
                                        as ImageProvider
                                    : null),
                            child: (_localPhotoBytes == null &&
                                    _remotePhotoUrl == null)
                                ? Text(
                                    widget.userName![0].toUpperCase(),
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      color: CocokinColors.primaryMauve,
                                    ),
                                  )
                                : null,
                          ),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                color: CocokinColors.primaryMauve,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 1.5,
                                ),
                              ),
                              child: const Icon(
                                Icons.camera_alt_rounded,
                                size: 11,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  widget.userName!,
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: CocokinColors.textDark,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: widget.isPremium
                                      ? const Color(0xFFF3E5D8)
                                      : CocokinColors.bgSoftPink,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  widget.isPremium ? 'Premium' : 'Free',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: CocokinColors.primaryMauve,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            widget.userEmail ?? '',
                            style: const TextStyle(
                              fontSize: 12,
                              color: CocokinColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Belum masuk ke akun',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: CocokinColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Masuk terlebih dahulu untuk menyimpan hasil analisis warna kulit dan mengakses riwayat akunmu.',
                      style: TextStyle(
                        fontSize: 12,
                        color: CocokinColors.textBody,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: widget.onLogin,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: CocokinColors.primaryMauve,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          'Masuk atau Daftar Akun',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),

        const SizedBox(height: 12),

        // Kartu Status Premium (Sesuai Desain Aplikasi)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: CocokinColors.bgSoftPink,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: CocokinColors.borderCard),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  widget.isPremium
                      ? Icons.verified_outlined
                      : Icons.lock_open_outlined,
                  color: CocokinColors.primaryMauve,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.isPremium
                          ? 'Akses Premium Aktif'
                          : 'Buka Kunci Personal Color',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: CocokinColors.textDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.isPremium
                          ? 'Personal Color dan semua rekomendasi produk sudah terbuka.'
                          : 'Lihat Personal Color dan semua rekomendasi produk.',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: CocokinColors.textBody,
                      ),
                    ),
                  ],
                ),
              ),
              if (!widget.isPremium) ...[
                const SizedBox(width: 8),
                TextButton(
                  onPressed: isLoggedIn
                      ? (widget.onOpenPremiumPage ?? _showPremiumSheet)
                      : widget.onLogin,
                  style: TextButton.styleFrom(
                    backgroundColor: CocokinColors.primaryMauve,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'Buka',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 20),

        if (isLoggedIn && widget.isAdmin && widget.onOpenAdminPanel != null) ...[
          const Text(
            'Akses Administrator',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: CocokinColors.textDark,
            ),
          ),
          const SizedBox(height: 8),
          _buildMenuTile(
            icon: Icons.admin_panel_settings_outlined,
            title: 'Admin Panel BYOU',
            subtitle: 'Kelola katalog produk, shade, personal color & monitoring',
            onTap: widget.onOpenAdminPanel!,
          ),
          const SizedBox(height: 16),
        ],

        const Text(
          'Menu Akun',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: CocokinColors.textDark,
          ),
        ),
        const SizedBox(height: 8),

        _buildMenuTile(
          icon: Icons.history_rounded,
          title: 'Riwayat Analisis',
          subtitle: isLoggedIn
              ? (_isLoadingHistory
                  ? 'Memuat riwayat...'
                  : '$_historyCount hasil analisis tersimpan')
              : 'Lihat hasil analisis sebelumnya',
          onTap: isLoggedIn ? widget.onOpenRiwayat : widget.onLogin,
        ),
        const SizedBox(height: 8),
        _buildMenuTile(
          icon: Icons.menu_book_outlined,
          title: 'Panduan & Cara Kerja',
          subtitle: 'Tahapan pengambilan foto dan analisis warna',
          onTap: widget.onOpenCaraKerja,
        ),
        const SizedBox(height: 8),
        _buildMenuTile(
          icon: Icons.info_outline_rounded,
          title: 'Tentang BYOU',
          subtitle: 'BYOU — Personal Color & Makeup (v1.0.0)',
          onTap: _showAboutDialog,
        ),

        if (isLoggedIn) ...[
          const SizedBox(height: 8),
          _buildMenuTile(
            icon: Icons.manage_accounts_outlined,
            title: 'Pengaturan Profil',
            subtitle: 'Ubah nama, akun email, dan foto profil',
            onTap: _showProfileSettingsDialog,
          ),
          const SizedBox(height: 8),
          _buildMenuTile(
            icon: Icons.lock_reset_rounded,
            title: 'Ubah Password',
            subtitle: 'Perbarui kata sandi akunmu',
            onTap: _showChangePasswordDialog,
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: _showLogoutConfirmDialog,
              style: OutlinedButton.styleFrom(
                foregroundColor: CocokinColors.textDark,
                side: const BorderSide(color: CocokinColors.borderCard),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Keluar Akun',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: _showDeleteAccountConfirmDialog,
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF9E3A3A),
                side: const BorderSide(color: Color(0xFFE6B8B8)),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Hapus Akun',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMenuTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: CocokinColors.borderLight),
        ),
        child: Row(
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
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: CocokinColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: CocokinColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: CocokinColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _IdentityConfirmDialog extends StatefulWidget {
  final String title;
  final String description;
  final String confirmLabel;
  final String loadingLabel;
  final Color accentColor;
  final String expectedEmail;
  final Future<void> Function() onVerifiedAction;

  const _IdentityConfirmDialog({
    required this.title,
    required this.description,
    required this.confirmLabel,
    required this.loadingLabel,
    required this.accentColor,
    required this.expectedEmail,
    required this.onVerifiedAction,
  });

  @override
  State<_IdentityConfirmDialog> createState() => _IdentityConfirmDialogState();
}

class _IdentityConfirmDialogState extends State<_IdentityConfirmDialog> {
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _errorMsg;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleConfirm() async {
    final inputEmail = _emailCtrl.text.trim();
    final inputPassword = _passwordCtrl.text;

    if (inputEmail.isEmpty || inputPassword.isEmpty) {
      setState(() {
        _errorMsg = 'Email dan password wajib diisi.';
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMsg = null;
    });

    final verifyRes = await ApiService.verifyCurrentAccountCredentials(
      expectedEmail: widget.expectedEmail,
      inputEmail: inputEmail,
      password: inputPassword,
    );

    if (!mounted) return;
    if (verifyRes['success'] != true) {
      setState(() {
        _isSubmitting = false;
        _errorMsg = verifyRes['message'] as String? ??
            'Email atau password tidak sesuai.';
      });
      return;
    }

    try {
      await widget.onVerifiedAction();
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _errorMsg = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: CocokinColors.bgMain,
      title: Text(
        widget.title,
        style: TextStyle(
          fontFamily: 'Georgia',
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: widget.accentColor,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.description,
              style: const TextStyle(
                fontSize: 12.5,
                color: CocokinColors.textBody,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            if (_errorMsg != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFBEAEA),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2B3B3)),
                ),
                child: Text(
                  _errorMsg!,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF9E3A3A),
                  ),
                ),
              ),
            ],
            const Text(
              'Email Akun',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: CocokinColors.textDark,
              ),
            ),
            const SizedBox(height: 5),
            TextField(
              controller: _emailCtrl,
              enabled: !_isSubmitting,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Masukkan email akun yang digunakan',
                hintStyle: const TextStyle(
                  fontSize: 12,
                  color: CocokinColors.textMuted,
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(
                    color: CocokinColors.borderCard,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(
                    color: CocokinColors.borderCard,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(
                    color: CocokinColors.primaryMauve,
                    width: 1.5,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Password Akun',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: CocokinColors.textDark,
              ),
            ),
            const SizedBox(height: 5),
            TextField(
              controller: _passwordCtrl,
              enabled: !_isSubmitting,
              obscureText: _obscurePassword,
              autocorrect: false,
              enableSuggestions: false,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Masukkan password akunmu',
                hintStyle: const TextStyle(
                  fontSize: 12,
                  color: CocokinColors.textMuted,
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(
                    color: CocokinColors.borderCard,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(
                    color: CocokinColors.borderCard,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(
                    color: CocokinColors.primaryMauve,
                    width: 1.5,
                  ),
                ),
                suffixIcon: IconButton(
                  onPressed: _isSubmitting
                      ? null
                      : () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 18,
                    color: CocokinColors.textMuted,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.pop(context, false),
          child: const Text(
            'Batal',
            style: TextStyle(
              color: CocokinColors.textDark,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        ElevatedButton(
          onPressed: _isSubmitting ? null : _handleConfirm,
          style: ElevatedButton.styleFrom(
            backgroundColor: widget.accentColor,
            foregroundColor: Colors.white,
          ),
          child: Text(_isSubmitting ? widget.loadingLabel : widget.confirmLabel),
        ),
      ],
    );
  }
}
