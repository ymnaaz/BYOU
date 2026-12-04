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
