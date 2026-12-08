import 'package:material_ui/material_ui.dart';
import '../main.dart';
import '../services/api_service.dart';

class AuthPage extends StatefulWidget {
  final bool isRegister;
  final ValueChanged<bool> onSwitchMode;
  final ValueChanged<String> onAuthSuccess;
  final ValueChanged<Map<String, dynamic>>? onAuthUserLoaded;

  const AuthPage({
    super.key,
    required this.isRegister,
    required this.onSwitchMode,
    required this.onAuthSuccess,
    this.onAuthUserLoaded,
  });

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();
  final TextEditingController _confirmCtrl = TextEditingController();
  String? _errorMsg;
  String? _successBanner;
  bool _isSubmitting = false;
  bool _obscurePass = true;
  bool _obscureConfirm = true;

  Future<void> _handleSubmit() async {
    setState(() {
      _errorMsg = null;
      _successBanner = null;
    });

    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text.trim();
    final confirm = _confirmCtrl.text.trim();

    // Langkah 1: Validasi Input di Sisi Client (Frontend)
    if (widget.isRegister && name.isEmpty) {
      setState(() => _errorMsg = 'Nama lengkap wajib diisi.');
      return;
    }
    if (email.isEmpty || pass.isEmpty) {
      setState(() => _errorMsg = 'Email dan password wajib diisi.');
      return;
    }
    if (!ApiService.isValidEmail(email)) {
      setState(
        () => _errorMsg = 'Format email tidak valid (contoh: nama@gmail.com).',
      );
      return;
    }
    if (widget.isRegister) {
      if (pass.length < 8) {
        setState(() => _errorMsg = 'Password minimal 8 karakter.');
        return;
      }
      if (pass != confirm) {
        setState(
          () => _errorMsg = 'Password dan konfirmasi kata sandi tidak cocok.',
        );
        return;
      }
    }

    // Langkah 2: Kirim Request HTTP POST ke Backend API (/api/login atau /api/register)
    setState(() => _isSubmitting = true);

    final Map<String, dynamic> response = widget.isRegister
        ? await ApiService.registerUser(
            name: name,
            email: email,
            password: pass,
          )
        : await ApiService.loginUser(
            email: email,
            password: pass,
          );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    // Langkah 3: Evaluasi Response dari Server Backend
    if (response['success'] != true) {
      setState(() {
        _errorMsg =
            response['message'] as String? ?? 'Gagal memproses autentikasi.';
      });
      return;
    }

    // Langkah 4: Jika barusan Daftar (Buat Akun), arahkan ke tab Masuk (Login) dulu
    if (widget.isRegister) {
      _passCtrl.clear();
      _confirmCtrl.clear();
      setState(() {
        _successBanner = response['message'] as String? ??
            'Akun berhasil dibuat! Silakan masuk menggunakan akunmu.';
      });
      widget.onSwitchMode(false);
      return;
    }

    // Langkah 5: Jika Login berhasil, simpan state sesi pengguna (tanpa password)
    final userObj = response['user'] as Map<String, dynamic>?;
    final userId = userObj?['id']?.toString().trim();
    final displayName =
        userObj?['name'] as String? ?? email.split('@').first;
    final userEmail =
        (userObj?['email'] as String? ?? email).trim().toLowerCase();
    final userRole =
        (userObj?['role']?.toString() ?? 'user').trim().toLowerCase();
    final isPremium = userObj?['isPremium'] == true;
    debugPrint(
      '[AdminAuth] AuthPage login success: uid=${userId ?? 'null'} | role=$userRole',
    );

    if (widget.onAuthUserLoaded != null) {
      widget.onAuthUserLoaded!({
        'id': userId,
        'name': displayName,
        'email': userEmail,
        'role': userRole,
        'isPremium': isPremium,
      });
    } else {
      widget.onAuthSuccess(displayName);
    }
  }

  Future<void> _showForgotPasswordDialog() async {
    final resetEmailCtrl = TextEditingController(text: _emailCtrl.text.trim());
    String? dialogError;
    bool isSending = false;

    final resultMsg = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: CocokinColors.bgMain,
              title: const Text(
                'Lupa Password',
                style: TextStyle(
                  fontFamily: 'Georgia',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: CocokinColors.textDark,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Masukkan alamat email akunmu. Sistem akan mengirimkan instruksi reset password ke email tersebut.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: CocokinColors.textBody,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (dialogError != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFBEAEA),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        dialogError!,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF9E3A3A),
                        ),
                      ),
                    ),
                  ],
                  TextField(
                    controller: resetEmailCtrl,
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
              actions: [
                TextButton(
                  onPressed: isSending ? null : () => Navigator.pop(ctx),
                  child: const Text(
                    'Batal',
                    style: TextStyle(color: CocokinColors.textMuted),
                  ),
                ),
                ElevatedButton(
                  onPressed: isSending
                      ? null
                      : () async {
                          final targetEmail = resetEmailCtrl.text.trim();
                          if (targetEmail.isEmpty) {
                            setDialogState(
                              () => dialogError = 'Email wajib diisi.',
                            );
                            return;
                          }
                          if (!ApiService.isValidEmail(targetEmail)) {
                            setDialogState(
                              () => dialogError =
                                  'Format email tidak valid (contoh: nama@gmail.com).',
                            );
                            return;
                          }

                          setDialogState(() {
                            dialogError = null;
                            isSending = true;
                          });

                          final res = await ApiService.requestPasswordReset(
                            email: targetEmail,
                          );

                          if (!ctx.mounted) return;
                          if (res['success'] == true) {
                            Navigator.pop(
                              ctx,
                              res['message'] as String? ??
                                  'Permintaan reset password berhasil dikirim.',
                            );
                          } else {
                            setDialogState(() {
                              isSending = false;
                              dialogError = res['message'] as String? ??
                                  'Gagal memproses permintaan reset password.';
                            });
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: CocokinColors.primaryMauve,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(isSending ? 'Mengirim...' : 'Kirim Reset'),
                ),
              ],
            );
          },
        );
      },
    );

    if (resultMsg != null && mounted) {
      setState(() {
        _errorMsg = null;
        _successBanner = resultMsg;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isReg = widget.isRegister;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: CocokinColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isReg ? 'Buatkan Akun' : 'Selamat datang!',
            style: const TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w700,
              color: CocokinColors.textDark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isReg
                ? 'Daftar untuk memulai analisis personal color.'
                : 'Masuk ke akun BYOU untuk memulai analisis.',
            style: const TextStyle(fontSize: 13, color: CocokinColors.textBody),
          ),
          const SizedBox(height: 18),

          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => widget.onSwitchMode(false),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: !isReg ? CocokinColors.bgSoftPink : Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: !isReg
                            ? CocokinColors.primaryMauve
                            : CocokinColors.borderCard,
                      ),
                    ),
                    child: Text(
                      'Masuk',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: !isReg
                            ? CocokinColors.textDark
                            : CocokinColors.textBody,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onTap: () => widget.onSwitchMode(true),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isReg ? CocokinColors.bgSoftPink : Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isReg
                            ? CocokinColors.primaryMauve
                            : CocokinColors.borderCard,
                      ),
                    ),
                    child: Text(
                      'Daftar',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isReg
                            ? CocokinColors.textDark
                            : CocokinColors.textBody,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          if (_successBanner != null && !isReg)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF5EC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFC3E2C8)),
              ),
              child: Text(
                _successBanner!,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2E6B38),
                ),
              ),
            ),

          if (_errorMsg != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFFBEAEA),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _errorMsg!,
                style: const TextStyle(fontSize: 12, color: Color(0xFF9E3A3A)),
              ),
            ),

          if (isReg) ...[
            _buildInputLabel('Nama Lengkap'),
            _buildTextField(_nameCtrl, 'Masukkan nama lengkap', false),
            const SizedBox(height: 14),
          ],

          _buildInputLabel('Email'),
          _buildTextField(_emailCtrl, 'nama@gmail.com', false),
          const SizedBox(height: 14),

          _buildInputLabel('Password'),
          _buildTextField(
            _passCtrl,
            isReg ? 'Minimal 8 karakter' : 'Masukkan password',
            _obscurePass,
            onToggleObscure: () {
              setState(() => _obscurePass = !_obscurePass);
            },
          ),

          if (isReg) ...[
            const SizedBox(height: 14),
            _buildInputLabel('Konfirmasi kata sandi'),
            _buildTextField(
              _confirmCtrl,
              'Ulangi kata sandi',
              _obscureConfirm,
              onToggleObscure: () {
                setState(() => _obscureConfirm = !_obscureConfirm);
              },
            ),
          ] else ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                onTap: _showForgotPasswordDialog,
                child: const Text(
                  'Lupa Password?',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: CocokinColors.primaryMauve,
                  ),
                ),
              ),
            ),
          ],

          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isSubmitting ? null : _handleSubmit,
              style: ElevatedButton.styleFrom(
                backgroundColor: CocokinColors.primaryMauve,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                _isSubmitting
                    ? 'Memproses...'
                    : (isReg ? 'Buat Akun' : 'Masuk'),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),
          Center(
            child: GestureDetector(
              onTap: () => widget.onSwitchMode(!isReg),
              child: RichText(
                text: TextSpan(
                  style: const TextStyle(
                    fontSize: 12,
                    color: CocokinColors.textMuted,
                  ),
                  children: [
                    TextSpan(
                      text: isReg
                          ? 'Sudah punya akun? '
                          : 'Belum punya akun? ',
                    ),
                    TextSpan(
                      text: isReg ? 'Masuk' : 'Daftar sekarang',
                      style: const TextStyle(
                        color: CocokinColors.primaryMauve,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: CocokinColors.textDark,
        ),
      ),
    );
  }

  Widget _buildTextField(
    TextEditingController ctrl,
    String hint,
    bool obscure, {
    VoidCallback? onToggleObscure,
  }) {
    return TextField(
      controller: ctrl,
      obscureText: obscure,
      style: const TextStyle(fontSize: 13.5, color: CocokinColors.textDark),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(
          fontSize: 13,
          color: CocokinColors.textMuted,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        suffixIcon: onToggleObscure != null
            ? IconButton(
                onPressed: onToggleObscure,
                icon: Icon(
                  obscure
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 19,
                  color: CocokinColors.textMuted,
                ),
              )
            : null,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFB8A69E)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(
            color: CocokinColors.primaryMauve,
            width: 1.5,
          ),
        ),
      ),
    );
  }
}
