import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cocokin/halaman/auth_page.dart';
import 'package:cocokin/halaman/profil_page.dart';
import 'package:cocokin/services/api_service.dart';
import 'package:cocokin/services/premium_access_helper.dart';

void main() {
  group('Step 2 Bagian A — Validasi Email (ApiService)', () {
    test('Email valid diterima oleh ApiService', () {
      const validEmails = [
        'yume@gmail.com',
        'user123@yahoo.com',
        'nama.mahasiswa@itk.ac.id',
      ];
      for (final email in validEmails) {
        expect(ApiService.isValidEmail(email), isTrue, reason: email);
      }
    });

    test('Email tidak valid ditolak oleh ApiService', () {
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
      }
    });
  });

  group('Bagian 1 — Prioritas Sinkronisasi Membership', () {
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

      // Siapkan verifikasi kredensial akun aktif untuk uji tahap konfirmasi identitas
      ApiService.verifyCredentialsOverrideForTest = ({
        required String expectedEmail,
        required String inputEmail,
        required String password,
      }) async {
        if (inputEmail.trim().toLowerCase() !=
            expectedEmail.trim().toLowerCase()) {
          return {
            'success': false,
            'message':
                'Email yang kamu masukkan tidak sesuai dengan akun yang sedang login.',
          };
        }
        if (password != 'Rahasia123!') {
          return {
            'success': false,
            'message':
                'Email atau password yang kamu masukkan salah. Silakan periksa kembali.',
          };
        }
        return {'success': true, 'message': 'Identitas berhasil diverifikasi.'};
      };
      addTearDown(() => ApiService.verifyCredentialsOverrideForTest = null);

      // 3. Tekan Hapus Akun -> Ya, Hapus Akun -> muncul tahap Konfirmasi Identitas (belum menghapus)
      await tester.ensureVisible(find.text('Hapus Akun'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus Akun'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ya, Hapus Akun'));
      await tester.pumpAndSettle();

      expect(find.text('Konfirmasi Identitas'), findsOneWidget);
      expect(deleteCalled, isFalse);
      expect(AccountTierStorage.getAccountType(testEmail), AccountType.premium);

      // 4. Kredensial salah -> akun & membership TIDAK terhapus
      await tester.enterText(find.byType(TextField).at(0), testEmail);
      await tester.enterText(find.byType(TextField).at(1), 'PasswordSalah');
      await tester.tap(find.text('Verifikasi & Hapus'));
      await tester.pumpAndSettle();

      expect(deleteCalled, isFalse);
      expect(AccountTierStorage.getAccountType(testEmail), AccountType.premium);
      expect(
        find.text(
          'Email atau password yang kamu masukkan salah. Silakan periksa kembali.',
        ),
        findsOneWidget,
      );

      // 5. Kredensial benar -> proses penghapusan akun berjalan & tier dihapus
      await tester.enterText(find.byType(TextField).at(1), 'Rahasia123!');
      await tester.tap(find.text('Verifikasi & Hapus'));
      await tester.pumpAndSettle();

      expect(deleteCalled, isTrue);
      expect(AccountTierStorage.getAccountType(testEmail), AccountType.free);
    });

    testWidgets('ProfilPage menampilkan error di dialog jika Hapus Akun gagal di server setelah verifikasi identitas', (tester) async {
      const testEmail = 'gagal_hapus@cocokin.id';
      ApiService.verifyCredentialsOverrideForTest = ({
        required String expectedEmail,
        required String inputEmail,
        required String password,
      }) async =>
          {'success': true, 'message': 'Identitas berhasil diverifikasi.'};
      addTearDown(() => ApiService.verifyCredentialsOverrideForTest = null);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ProfilPage(
                userName: 'Yumna',
                userEmail: testEmail,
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

      await tester.enterText(find.byType(TextField).at(0), testEmail);
      await tester.enterText(find.byType(TextField).at(1), 'Rahasia123!');
      await tester.tap(find.text('Verifikasi & Hapus'));
      await tester.pumpAndSettle();

      expect(find.text('Gagal menghapus akun di server.'), findsOneWidget);
      expect(
        find.text('Akun kamu telah dihapus secara permanen.'),
        findsNothing,
      );
    });

    testWidgets('Keluar Akun (Logout) memerlukan konfirmasi email & password sebelum logout dijalankan', (tester) async {
      const testEmail = 'logout_test@cocokin.id';
      bool logoutCalled = false;

      ApiService.verifyCredentialsOverrideForTest = ({
        required String expectedEmail,
        required String inputEmail,
        required String password,
      }) async {
        if (inputEmail.trim().toLowerCase() !=
            expectedEmail.trim().toLowerCase()) {
          return {
            'success': false,
            'message':
                'Email yang kamu masukkan tidak sesuai dengan akun yang sedang login.',
          };
        }
        if (password != 'PasswordBenar123') {
          return {
            'success': false,
            'message':
                'Email atau password yang kamu masukkan salah. Silakan periksa kembali.',
          };
        }
        return {'success': true, 'message': 'Identitas berhasil diverifikasi.'};
      };
      addTearDown(() => ApiService.verifyCredentialsOverrideForTest = null);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ProfilPage(
                userName: 'Yumna',
                userEmail: testEmail,
                isPremium: false,
                onLogin: () {},
                onLogout: () {
                  logoutCalled = true;
                },
                onOpenRiwayat: () {},
                onOpenCaraKerja: () {},
                onUnlockPremium: () {},
              ),
            ),
          ),
        ),
      );

      // 1. Tekan Keluar Akun -> tampilkan dialog konfirmasi identitas, BELUM logout
      await tester.ensureVisible(find.text('Keluar Akun'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keluar Akun'));
      await tester.pumpAndSettle();

      expect(find.text('Konfirmasi Keluar Akun'), findsOneWidget);
      expect(logoutCalled, isFalse);

      // 2. Batal -> tutup dialog, tetap login
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(find.text('Konfirmasi Keluar Akun'), findsNothing);
      expect(logoutCalled, isFalse);

      // 3. Buka lagi -> Email salah -> logout tidak dijalankan
      await tester.tap(find.text('Keluar Akun'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'email_lain@cocokin.id');
      await tester.enterText(find.byType(TextField).at(1), 'PasswordBenar123');
      await tester.tap(find.text('Konfirmasi Keluar'));
      await tester.pumpAndSettle();

      expect(logoutCalled, isFalse);
      expect(
        find.text(
          'Email yang kamu masukkan tidak sesuai dengan akun yang sedang login.',
        ),
        findsOneWidget,
      );

      // 4. Password salah -> logout tidak dijalankan
      await tester.enterText(find.byType(TextField).at(0), testEmail);
      await tester.enterText(find.byType(TextField).at(1), 'SalahPass');
      await tester.tap(find.text('Konfirmasi Keluar'));
      await tester.pumpAndSettle();

      expect(logoutCalled, isFalse);
      expect(
        find.text(
          'Email atau password yang kamu masukkan salah. Silakan periksa kembali.',
        ),
        findsOneWidget,
      );

      // 5. Email benar & password benar -> logout berhasil
      await tester.enterText(find.byType(TextField).at(1), 'PasswordBenar123');
      await tester.tap(find.text('Konfirmasi Keluar'));
      await tester.pumpAndSettle();

      expect(logoutCalled, isTrue);
    });
  });
}
