import 'dart:io';
import '../services/password_security_helper.dart';
import 'database_helper.dart';

/// Controller Backend untuk Fitur Autentikasi Pengguna & Admin (FR-01 & FR-02)
class AuthController {
  final DatabaseHelper dbHelper;

  AuthController(this.dbHelper);

  /// Validasi format email: local-part@domain.extension
  static bool isValidEmail(String email) {
    final trimmed = email.trim();
    if (trimmed.isEmpty || trimmed.contains(' ')) return false;
    final regex = RegExp(
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]+)*\.[a-zA-Z]{2,}$',
    );
    if (!regex.hasMatch(trimmed)) return false;
    final localPart = trimmed.split('@').first;
    if (localPart.startsWith('.') ||
        localPart.endsWith('.') ||
        localPart.contains('..')) {
      return false;
    }
    return true;
  }

  /// POST /api/login — Validasi kredensial login pengguna & admin
  Map<String, dynamic> handleLogin(Map<String, dynamic> body) {
    final email = (body['email'] as String? ?? '').trim().toLowerCase();
    final password = (body['password'] as String? ?? '').trim();

    if (email.isEmpty || password.isEmpty) {
      return {
        'statusCode': HttpStatus.badRequest,
        'data': {
          'success': false,
          'message': 'Email dan password wajib diisi.',
        },
      };
    }

    if (!isValidEmail(email)) {
      return {
        'statusCode': HttpStatus.badRequest,
        'data': {
          'success': false,
          'message': 'Format email tidak valid (contoh: nama@gmail.com).',
        },
      };
    }

    final users = dbHelper.getUsers();
    final idx = users.indexWhere(
      (u) => (u['email'] as String? ?? '').toLowerCase() == email,
    );

    if (idx == -1) {
      return {
        'statusCode': HttpStatus.unauthorized,
        'data': {
          'success': false,
          'message': 'Email belum terdaftar. Silakan daftar terlebih dahulu.',
        },
      };
    }

    final user = users[idx];
    final storedPassword = user['password'] as String? ?? '';
    if (!PasswordSecurityHelper.verifyPassword(password, storedPassword)) {
      return {
        'statusCode': HttpStatus.unauthorized,
        'data': {
          'success': false,
          'message': 'Password yang dimasukkan salah.',
        },
      };
    }

    // Auto-upgrade password legacy plaintext ke format hash salted
    if (PasswordSecurityHelper.needsRehash(storedPassword)) {
      users[idx]['password'] = PasswordSecurityHelper.hashPassword(password);
      dbHelper.updateTable('users', users);
    }

    return {
      'statusCode': HttpStatus.ok,
      'data': {
        'success': true,
        'message': 'Berhasil masuk.',
        'user': {
          'id': user['id'],
          'name': user['name'],
          'email': user['email'],
          'role': user['role'] ?? 'user',
          'isPremium': user['isPremium'] ?? false,
        },
      },
    };
  }

  /// POST /api/register — Pendaftaran pengguna baru ke database
  Map<String, dynamic> handleRegister(Map<String, dynamic> body) {
    final name = (body['name'] as String? ?? '').trim();
    final email = (body['email'] as String? ?? '').trim().toLowerCase();
    final password = (body['password'] as String? ?? '').trim();

    if (name.isEmpty || email.isEmpty || password.isEmpty) {
      return {
        'statusCode': HttpStatus.badRequest,
        'data': {
          'success': false,
          'message': 'Nama lengkap, email, dan password wajib diisi.',
        },
      };
    }

    if (!isValidEmail(email)) {
      return {
        'statusCode': HttpStatus.badRequest,
        'data': {
          'success': false,
          'message': 'Format email tidak valid (contoh: nama@gmail.com).',
        },
      };
    }

    if (password.length < 8) {
      return {
        'statusCode': HttpStatus.badRequest,
        'data': {
          'success': false,
          'message': 'Password minimal harus terdiri dari 8 karakter.',
        },
      };
    }

    final users = dbHelper.getUsers();
    final alreadyExists = users.any(
      (u) => (u['email'] as String? ?? '').toLowerCase() == email,
    );

    if (alreadyExists) {
      return {
        'statusCode': HttpStatus.conflict,
        'data': {
          'success': false,
          'message': 'Email sudah terdaftar. Silakan masuk.',
        },
      };
    }

    final newUser = {
      'id': 'usr-${DateTime.now().millisecondsSinceEpoch}',
      'name': name,
      'email': email,
      'password': PasswordSecurityHelper.hashPassword(password),
      'role': email.contains('admin') ? 'admin' : 'user',
      'isPremium': false,
    };

    users.add(newUser);
    dbHelper.updateTable('users', users);

    return {
      'statusCode': HttpStatus.created,
      'data': {
        'success': true,
        'message': 'Akun berhasil dibuat.',
        'user': {
          'id': newUser['id'],
          'name': newUser['name'],
          'email': newUser['email'],
          'role': newUser['role'],
          'isPremium': newUser['isPremium'],
        },
      },
    };
  }

  /// POST /api/forgot-password — Permintaan reset password
  Map<String, dynamic> handleForgotPassword(Map<String, dynamic> body) {
    final email = (body['email'] as String? ?? '').trim().toLowerCase();

    if (email.isEmpty) {
      return {
        'statusCode': HttpStatus.badRequest,
        'data': {
          'success': false,
          'message': 'Email wajib diisi.',
        },
      };
    }

    if (!isValidEmail(email)) {
      return {
        'statusCode': HttpStatus.badRequest,
        'data': {
          'success': false,
          'message': 'Format email tidak valid (contoh: nama@gmail.com).',
        },
      };
    }

    return {
      'statusCode': HttpStatus.ok,
      'data': {
        'success': true,
        'message':
            'Permintaan reset password untuk $email telah dikirim. Silakan periksa kotak masuk email kamu untuk instruksi pembuatan password baru.',
      },
    };
  }

  /// POST /api/change-password — Mengubah password dengan memverifikasi password lama
  Map<String, dynamic> handleChangePassword(Map<String, dynamic> body) {
    final email = (body['email'] as String? ?? '').trim().toLowerCase();
    final oldPassword = (body['oldPassword'] as String? ?? '').trim();
    final newPassword = (body['newPassword'] as String? ?? '').trim();

    if (email.isEmpty || oldPassword.isEmpty || newPassword.isEmpty) {
      return {
        'statusCode': HttpStatus.badRequest,
        'data': {
          'success': false,
          'message': 'Password lama dan password baru wajib diisi.',
        },
      };
    }

    if (newPassword.length < 8) {
      return {
        'statusCode': HttpStatus.badRequest,
        'data': {
          'success': false,
          'message': 'Password baru minimal 8 karakter.',
        },
      };
    }

    final users = dbHelper.getUsers();
    final idx = users.indexWhere(
      (u) => (u['email'] as String? ?? '').toLowerCase() == email,
    );

    if (idx == -1) {
      return {
        'statusCode': HttpStatus.notFound,
        'data': {
          'success': false,
          'message': 'Akun tidak ditemukan.',
        },
      };
    }

    final storedPassword = users[idx]['password'] as String? ?? '';
    if (!PasswordSecurityHelper.verifyPassword(oldPassword, storedPassword)) {
      return {
        'statusCode': HttpStatus.unauthorized,
        'data': {
          'success': false,
          'message': 'Password lama yang dimasukkan tidak sesuai.',
        },
      };
    }

    if (newPassword == oldPassword) {
      return {
        'statusCode': HttpStatus.badRequest,
        'data': {
          'success': false,
          'message': 'Password baru tidak boleh sama dengan password lama.',
        },
      };
    }

    users[idx]['password'] = PasswordSecurityHelper.hashPassword(newPassword);
    dbHelper.updateTable('users', users);

    return {
      'statusCode': HttpStatus.ok,
      'data': {
        'success': true,
        'message': 'Password berhasil diperbarui.',
      },
    };
  }

  /// DELETE /api/account — Menghapus akun beserta data riwayat terkait
  Map<String, dynamic> handleDeleteAccount(String? emailParam) {
    final email = (emailParam ?? '').trim().toLowerCase();
    if (email.isEmpty) {
      return {
        'statusCode': HttpStatus.badRequest,
        'data': {
          'success': false,
          'message': 'Email akun wajib disertakan.',
        },
      };
    }

    final users = dbHelper.getUsers();
    final exists = users.any(
      (u) => (u['email'] as String? ?? '').toLowerCase() == email,
    );
    if (!exists) {
      return {
        'statusCode': HttpStatus.notFound,
        'data': {
          'success': false,
          'message': 'Akun tidak ditemukan.',
        },
      };
    }

    // 1. Hapus data riwayat analisis milik user agar tidak meninggalkan data orphan
    final history = dbHelper.getHistory();
    history.removeWhere(
      (h) => (h['userEmail'] as String? ?? '').toLowerCase() == email,
    );
    dbHelper.updateTable('analysis_history', history);

    // 2. Hapus akun user
    users.removeWhere(
      (u) => (u['email'] as String? ?? '').toLowerCase() == email,
    );
    dbHelper.updateTable('users', users);

    return {
      'statusCode': HttpStatus.ok,
      'data': {
        'success': true,
        'message': 'Akun dan seluruh data terkait berhasil dihapus.',
      },
    };
  }

  /// PATCH /api/profile — Memperbarui nama dan/atau email akun pengguna
  Map<String, dynamic> handleUpdateProfile(Map<String, dynamic> body) {
    final currentEmail =
        (body['currentEmail'] as String? ?? '').trim().toLowerCase();
    final newName = (body['name'] as String? ?? '').trim();
    final newEmail = (body['email'] as String? ?? '').trim().toLowerCase();

    if (currentEmail.isEmpty || newName.isEmpty || newEmail.isEmpty) {
      return {
        'statusCode': HttpStatus.badRequest,
        'data': {
          'success': false,
          'message': 'Nama dan email wajib diisi.',
        },
      };
    }

    if (!isValidEmail(newEmail)) {
      return {
        'statusCode': HttpStatus.badRequest,
        'data': {
          'success': false,
          'message': 'Format email tidak valid (contoh: nama@gmail.com).',
        },
      };
    }

    final users = dbHelper.getUsers();
    final idx = users.indexWhere(
      (u) => (u['email'] as String? ?? '').toLowerCase() == currentEmail,
    );
    if (idx == -1) {
      return {
        'statusCode': HttpStatus.notFound,
        'data': {
          'success': false,
          'message': 'Akun tidak ditemukan.',
        },
      };
    }

    if (newEmail != currentEmail) {
      final emailTaken = users.any(
        (u) => (u['email'] as String? ?? '').toLowerCase() == newEmail,
      );
      if (emailTaken) {
        return {
          'statusCode': HttpStatus.conflict,
          'data': {
            'success': false,
            'message': 'Email baru sudah digunakan akun lain.',
          },
        };
      }
    }

    users[idx]['name'] = newName;
    users[idx]['email'] = newEmail;
    dbHelper.updateTable('users', users);

    if (newEmail != currentEmail) {
      final history = dbHelper.getHistory();
      for (final h in history) {
        if ((h['userEmail'] as String? ?? '').toLowerCase() == currentEmail) {
          h['userEmail'] = newEmail;
        }
      }
      dbHelper.updateTable('analysis_history', history);
    }

    return {
      'statusCode': HttpStatus.ok,
      'data': {
        'success': true,
        'message': 'Profil berhasil diperbarui.',
        'user': {
          'id': users[idx]['id'],
          'name': newName,
          'email': newEmail,
          'role': users[idx]['role'] ?? 'user',
          'isPremium': users[idx]['isPremium'] ?? false,
        },
      },
    };
  }
}
