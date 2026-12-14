import 'dart:convert';
import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cocokin/main.dart';
import 'package:cocokin/services/app_storage_helper.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('byou_cold_start_test_');
    AppStorageHelper.baseDirOverrideForTest = tempDir.path;
  });

  tearDown(() {
    AppStorageHelper.baseDirOverrideForTest = null;
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  void writeLegacySessionFile({required String savedPage}) {
    final sessionFile = File('${tempDir.path}/cocokin_session.json');
    sessionFile.writeAsStringSync(
      jsonEncode({
        'loggedInUser': 'Yumna Tester',
        'loggedInEmail': 'yumna@byou.id',
        'loggedInUserId': 'uid-test-123',
        'accountType': 'premium',
        'isPremiumUser': true,
        'currentPage': savedPage,
        'bottomNavIndex': 1,
        'latestAnalysisResult': {
          'analysisId': 'anl-test-001',
          'skinTone': 'Medium',
          'skinToneHex': '#C6946E',
          'undertone': 'Warm',
          'undertoneHex': '#D9A773',
          'personalColor': 'Autumn',
          'summary': 'Ringkasan analisis tersimpan',
          'palette': ['#8C4A32'],
          'status': 'completed',
        },
      }),
      flush: true,
    );
  }

  group('Cold Start vs Background/Resume Navigation', () {
    for (final legacyPage in ['kamera', 'rekomendasi', 'hasil', 'premium', 'loading']) {
      testWidgets(
        'Cold start selalu membuka Beranda meskipun cocokin_session.json menyimpan currentPage="$legacyPage"',
        (tester) async {
          writeLegacySessionFile(savedPage: legacyPage);

          await tester.pumpWidget(const CocokinApp());
          await tester.pumpAndSettle();

          // Harus mendarat di Beranda (bukan kamera/analisis, hasil, produk, atau premium)
          expect(
            find.text('Kenali warna\nyang paling\ncocok untukmu.'),
            findsOneWidget,
          );
          // Session login tetap terjaga (tidak dianggap logout)
          expect(
            find.text('Akun sudah aktif, siap memulai analisis.'),
            findsOneWidget,
          );
        },
      );
    }

    testWidgets(
      'Background/resume (paused -> resumed) mempertahankan halaman aktif (Produk) tanpa reset ke Beranda, dan tidak menyimpan currentPage ke JSON',
      (tester) async {
        writeLegacySessionFile(savedPage: 'beranda');

        await tester.pumpWidget(const CocokinApp());
        await tester.pumpAndSettle();

        // Buka tab Produk
        await tester.tap(find.text('Produk'));
        await tester.pumpAndSettle();

        // Pastikan berada di halaman Produk / Rekomendasi (bukan Beranda)
        expect(
          find.text('Kenali warna\nyang paling\ncocok untukmu.'),
          findsNothing,
        );

        // Simulasikan tekan tombol Home / pindah ke aplikasi lain lalu kembali (proses tetap hidup)
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();

        // Tetap di halaman Produk, tidak reset ke Beranda
        expect(
          find.text('Kenali warna\nyang paling\ncocok untukmu.'),
          findsNothing,
        );

        // Pastikan cocokin_session.json tidak lagi menyimpan currentPage
        final sessionFile = File('${tempDir.path}/cocokin_session.json');
        expect(sessionFile.existsSync(), isTrue);
        final savedMap =
            jsonDecode(sessionFile.readAsStringSync()) as Map<String, dynamic>;
        expect(savedMap.containsKey('currentPage'), isFalse);
        expect(savedMap['loggedInUser'], 'Yumna Tester');
        expect(savedMap['loggedInEmail'], 'yumna@byou.id');
      },
    );
  });
}
