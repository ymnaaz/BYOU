import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cocokin/backend/auth_controller.dart';
import 'package:cocokin/backend/database_helper.dart';
import 'package:cocokin/halaman/auth_page.dart';
import 'package:cocokin/halaman/profil_page.dart';
import 'package:cocokin/services/api_service.dart';
import 'package:cocokin/services/password_security_helper.dart';
import 'package:cocokin/services/premium_access_helper.dart';

void main() {
  group('Step 2 Bagian A — Validasi Email (Frontend & Backend Konsisten)', () {
    test('Email valid diterima oleh ApiService dan AuthController', () {
      const validEmails = [
        'yume@gmail.com',
        'user123@yahoo.com',
        'nama.mahasiswa@itk.ac.id',
      ];
      for (final email in validEmails) {
        expect(ApiService.isValidEmail(email), isTrue, reason: email);
        expect(AuthController.isValidEmail(email), isTrue, reason: email);
      }
    });

    test('Email tidak valid ditolak oleh ApiService dan AuthController', () {
      const invalidEmails = [
        'yume',
        'yume@',
        '@gmail.com',
        'yume@gmail',
        'yume.gmail.com',
        '',
        'yume @gmail.com',
      ];
      for (final email in invalidEmails) {
        expect(ApiService.isValidEmail(email), isFalse, reason: email);
        expect(AuthController.isValidEmail(email), isFalse, reason: email);
      }
    });
  });

  group('Step 2 Bagian B, C, D, E — AuthController (Register, Login, Lupa/Ubah Password, Hapus Akun)', () {
    late File tempDbFile;
    late DatabaseHelper dbHelper;
    late AuthController authController;

    setUp(() {
      tempDbFile = File(
        '${Directory.systemTemp.path}/cocokin_test_db_${DateTime.now().microsecondsSinceEpoch}.json',
      );
      tempDbFile.writeAsStringSync(
        '{"users":[],"analysis_history":[],"products":[]}',
      );
      dbHelper = DatabaseHelper(dbPath: tempDbFile.path);
      authController = AuthController(dbHelper);
    });

    tearDown(() {
      if (tempDbFile.existsSync()) {
        tempDbFile.deleteSync();
      }
    });

    test('Register menolak email invalid dan menerima email valid', () {
      final invalidRes = authController.handleRegister({
        'name': 'Yume',
        'email': 'yume@gmail',
        'password': 'password123',
      });
      expect(invalidRes['statusCode'], HttpStatus.badRequest);
      expect((invalidRes['data'] as Map)['success'], isFalse);

      final validRes = authController.handleRegister({
        'name': 'Yume',
        'email': 'yume@gmail.com',
        'password': 'password123',
      });
      expect(validRes['statusCode'], HttpStatus.created);
      expect((validRes['data'] as Map)['success'], isTrue);
    });

    test('Login berhasil dengan password yang benar dan gagal jika password salah', () {
      authController.handleRegister({
        'name': 'Yume',
        'email': 'yume@gmail.com',
        'password': 'password123',
      });

      final wrongPass = authController.handleLogin({
        'email': 'yume@gmail.com',
        'password': 'wrongpassword',
      });
      expect(wrongPass['statusCode'], HttpStatus.unauthorized);

      final okLogin = authController.handleLogin({
        'email': 'yume@gmail.com',
        'password': 'password123',
      });
      expect(okLogin['statusCode'], HttpStatus.ok);
      expect((okLogin['data'] as Map)['success'], isTrue);
    });

    test('Lupa Password memvalidasi format email', () {
      final bad = authController.handleForgotPassword({'email': 'yume@'});
      expect(bad['statusCode'], HttpStatus.badRequest);

      final ok = authController.handleForgotPassword({
        'email': 'yume@gmail.com',
      });
      expect(ok['statusCode'], HttpStatus.ok);
      expect((ok['data'] as Map)['success'], isTrue);
    });

    test('Ubah Password wajib memverifikasi password lama', () {
      authController.handleRegister({
        'name': 'Yume',
        'email': 'yume@gmail.com',
        'password': 'password123',
      });

      // Password lama salah -> ditolak
      final wrongOld = authController.handleChangePassword({
        'email': 'yume@gmail.com',
        'oldPassword': 'salahpassword',
        'newPassword': 'newpassword123',
      });
      expect(wrongOld['statusCode'], HttpStatus.unauthorized);

      // Password lama benar -> berhasil diubah
      final successChange = authController.handleChangePassword({
        'email': 'yume@gmail.com',
        'oldPassword': 'password123',
        'newPassword': 'newpassword123',
      });
      expect(successChange['statusCode'], HttpStatus.ok);

      // Login dengan password baru berhasil
      final loginNew = authController.handleLogin({
        'email': 'yume@gmail.com',
        'password': 'newpassword123',
      });
      expect(loginNew['statusCode'], HttpStatus.ok);
    });

    test('Delete Account menghapus user sekaligus membersihkan data riwayat terkait (tanpa orphan)', () {
      authController.handleRegister({
        'name': 'Yume',
        'email': 'yume@gmail.com',
        'password': 'password123',
      });
      dbHelper.updateTable('analysis_history', [
        {'id': 'hist-1', 'userEmail': 'yume@gmail.com', 'skinTone': 'Medium'},
        {'id': 'hist-2', 'userEmail': 'other@gmail.com', 'skinTone': 'Light'},
      ]);

      final delRes = authController.handleDeleteAccount('yume@gmail.com');
      expect(delRes['statusCode'], HttpStatus.ok);
      expect(dbHelper.getUsers().isEmpty, isTrue);
      expect(dbHelper.getHistory().length, 1);
      expect(dbHelper.getHistory().first['userEmail'], 'other@gmail.com');
    });

    test('Register menyimpan password dalam bentuk hash salted (bukan plaintext) dan login menolak email belum terdaftar', () {
      final unregistered = authController.handleLogin({
        'email': 'belumdaftar@gmail.com',
        'password': 'password123',
      });
      expect(unregistered['statusCode'], HttpStatus.unauthorized);
      expect(dbHelper.getUsers(), isEmpty);

      authController.handleRegister({
        'name': 'Yume',
        'email': 'yume@gmail.com',
        'password': 'password123',
      });
      final stored = dbHelper.getUsers().first['password'] as String;
      expect(stored, isNot('password123'));
      expect(PasswordSecurityHelper.isHashed(stored), isTrue);
      expect(PasswordSecurityHelper.verifyPassword('password123', stored), isTrue);
      expect(PasswordSecurityHelper.verifyPassword('salah', stored), isFalse);
    });

    test('Akun legacy plaintext tetap bisa login dan otomatis di-upgrade ke hash salted', () {
      dbHelper.updateTable('users', [
        {
          'id': 'usr-legacy',
          'name': 'Legacy User',
          'email': 'legacy@gmail.com',
          'password': 'oldplaintextpassword',
          'role': 'user',
          'isPremium': false,
        },
      ]);

      final res = authController.handleLogin({
        'email': 'legacy@gmail.com',
        'password': 'oldplaintextpassword',
      });
      expect(res['statusCode'], HttpStatus.ok);

      final upgraded = dbHelper.getUsers().first['password'] as String;
      expect(upgraded, isNot('oldplaintextpassword'));
      expect(PasswordSecurityHelper.isHashed(upgraded), isTrue);
      expect(
        PasswordSecurityHelper.verifyPassword('oldplaintextpassword', upgraded),
        isTrue,
      );
    });

    test('Ubah Password menolak password baru yang sama dengan lama & Delete Account menolak email tidak ditemukan', () {
      authController.handleRegister({
        'name': 'Yume',
        'email': 'yume@gmail.com',
        'password': 'password123',
      });

      final samePass = authController.handleChangePassword({
        'email': 'yume@gmail.com',
        'oldPassword': 'password123',
        'newPassword': 'password123',
      });
      expect(samePass['statusCode'], HttpStatus.badRequest);

      final missingDel = authController.handleDeleteAccount('tidakada@gmail.com');
      expect(missingDel['statusCode'], HttpStatus.notFound);
    });
  });

  group('Bagian 1 — Keamanan Password & Prioritas Sinkronisasi Membership', () {
    test('Hash password unik per panggilan (salted) dan verifikasi konsisten', () {
      final h1 = PasswordSecurityHelper.hashPassword('Rahasia123');
      final h2 = PasswordSecurityHelper.hashPassword('Rahasia123');
      expect(h1, isNot(h2));
      expect(PasswordSecurityHelper.verifyPassword('Rahasia123', h1), isTrue);
      expect(PasswordSecurityHelper.verifyPassword('Rahasia123', h2), isTrue);
      expect(PasswordSecurityHelper.verifyPassword('Rahasia124', h1), isFalse);
      expect(PasswordSecurityHelper.needsRehash('plaintext'), isTrue);
      expect(PasswordSecurityHelper.needsRehash(h1), isFalse);
    });

    test('Prioritas sinkronisasi membership: Supabase server menang atas cache lokal', () {
      // Server menyatakan false -> tetap free meski cache lokal premium
      expect(
        resolveMembershipAccountType(
          remoteIsPremium: false,
          localTier: AccountType.premium,
          currentSessionType: AccountType.premium,
        ),
        AccountType.free,
      );

      // Server menyatakan true -> premium meski cache lokal free
      expect(
        resolveMembershipAccountType(
          remoteIsPremium: true,
          localTier: AccountType.free,
          currentSessionType: AccountType.free,
        ),
        AccountType.premium,
      );

      // Server tidak terjangkau (null) -> fallback ke cache lokal
      expect(
        resolveMembershipAccountType(
          remoteIsPremium: null,
          localTier: AccountType.premium,
          currentSessionType: AccountType.free,
        ),
        AccountType.premium,
      );
    });
  });

  group('Step 2 Bagian C, D, E, G — Widget UI Tests (AuthPage & ProfilPage)', () {
    testWidgets('AuthPage menampilkan error untuk email invalid dan memiliki dialog Lupa Password', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AuthPage(
                isRegister: false,
                onSwitchMode: (_) {},
                onAuthSuccess: (_) {},
              ),
            ),
          ),
        ),
      );

      // Masukkan email tidak valid 'yume@gmail'
      await tester.enterText(find.byType(TextField).first, 'yume@gmail');
      await tester.enterText(find.byType(TextField).last, 'password123');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk'));
      await tester.pump();

      expect(
        find.text('Format email tidak valid (contoh: nama@gmail.com).'),
        findsOneWidget,
      );

      // Buka dialog Lupa Password
      expect(find.text('Lupa Password?'), findsOneWidget);
      await tester.tap(find.text('Lupa Password?'));
      await tester.pumpAndSettle();

      expect(find.text('Lupa Password'), findsOneWidget);
      expect(find.text('Kirim Reset'), findsOneWidget);
    });

    testWidgets('ProfilPage memiliki Ubah Password serta dialog konfirmasi Hapus Akun (Cancel & Confirm)', (tester) async {
      bool deleteCalled = false;
      const testEmail = 'delete_me@cocokin.id';
      AccountTierStorage.saveAccountType(testEmail, AccountType.premium);
      expect(AccountTierStorage.getAccountType(testEmail), AccountType.premium);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ProfilPage(
                userName: 'Yumna',
                userEmail: testEmail,
                isPremium: true,
                onLogin: () {},
                onLogout: () {},
                onOpenRiwayat: () {},
                onOpenCaraKerja: () {},
                onUnlockPremium: () {},
                onDeleteAccount: () async {
                  deleteCalled = true;
                  AccountTierStorage.removeAccountType(testEmail);
                },
              ),
            ),
          ),
        ),
      );

      expect(find.text('Yumna'), findsOneWidget);
      expect(find.text(testEmail), findsOneWidget);
      expect(find.text('Premium'), findsOneWidget);
      expect(find.text('Ubah Password'), findsOneWidget);
      expect(find.text('Hapus Akun'), findsOneWidget);

      // 1. Tekan Hapus Akun -> Dialog konfirmasi muncul
      await tester.ensureVisible(find.text('Hapus Akun'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus Akun'));
      await tester.pumpAndSettle();
      expect(find.text('Hapus Akun Permanen?'), findsOneWidget);

      // 2. Tekan Batal -> Akun TIDAK terhapus
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(deleteCalled, isFalse);
      expect(AccountTierStorage.getAccountType(testEmail), AccountType.premium);

      // 3. Tekan Hapus Akun lalu konfirmasi Ya, Hapus Akun -> Akun & tier dihapus
      await tester.ensureVisible(find.text('Hapus Akun'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus Akun'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ya, Hapus Akun'));
      await tester.pumpAndSettle();

      expect(deleteCalled, isTrue);
      expect(AccountTierStorage.getAccountType(testEmail), AccountType.free);
    });

    testWidgets('ProfilPage menampilkan error di dialog jika Hapus Akun gagal di server', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ProfilPage(
                userName: 'Yumna',
                userEmail: 'gagal_hapus@cocokin.id',
                isPremium: false,
                onLogin: () {},
                onLogout: () {},
                onOpenRiwayat: () {},
                onOpenCaraKerja: () {},
                onUnlockPremium: () {},
                onDeleteAccount: () async {
                  throw Exception('Gagal menghapus akun di server.');
                },
              ),
            ),
          ),
        ),
      );

      await tester.ensureVisible(find.text('Hapus Akun'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus Akun'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ya, Hapus Akun'));
      await tester.pumpAndSettle();

      expect(find.text('Gagal menghapus akun di server.'), findsOneWidget);
      expect(
        find.text('Akun kamu telah dihapus secara permanen.'),
        findsNothing,
      );
    });
  });
}
