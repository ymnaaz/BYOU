import 'package:flutter_test/flutter_test.dart';
import 'package:cocokin/services/api_service.dart';
import 'package:cocokin/services/supabase_config.dart';

void main() {
  group('Fase 2 — SupabaseConfig & Environment Safety', () {
    tearDown(() {
      SupabaseConfig.resetTestOverrides();
    });

    test('Default test environment tidak memiliki kredensial hardcoded', () {
      expect(SupabaseConfig.url, isEmpty);
      expect(SupabaseConfig.anonKey, isEmpty);
      expect(SupabaseConfig.isConfigured, isFalse);
      expect(SupabaseConfig.restBaseUrl, isEmpty);
      expect(SupabaseConfig.clientOrNull, isNull);
      expect(SupabaseConfig.redirectUrl, 'io.cocokin.app://reset-callback');
    });

    test('initializeIfConfigured mengembalikan false dengan aman saat belum dikonfigurasi', () async {
      final ok = await SupabaseConfig.initializeIfConfigured();
      expect(ok, isFalse);
      expect(SupabaseConfig.clientOrNull, isNull);
    });

    test('isConfigured dan restBaseUrl aktif ketika URL dan anonKey tersedia', () {
      SupabaseConfig.setTestOverrides(
        url: 'https://example.supabase.co',
        anonKey: 'anon-test-key',
      );
      expect(SupabaseConfig.isConfigured, isTrue);
      expect(SupabaseConfig.restBaseUrl, 'https://example.supabase.co/rest/v1');
      expect(ApiService.supabaseUrl, 'https://example.supabase.co');
      expect(ApiService.supabaseAnonKey, 'anon-test-key');
    });

    test('ApiService.logoutUser dan getCurrentSupabaseUserProfile aman saat Supabase belum aktif', () async {
      await ApiService.logoutUser();
      final profile = await ApiService.getCurrentSupabaseUserProfile();
      expect(profile, isNull);
    });
  });

  group('Fase 2 — Pemetaan Pesan Error Supabase Auth', () {
    test('Memetakan error kredensial salah ke Bahasa Indonesia', () {
      expect(
        ApiService.mapAuthErrorMessage('Invalid login credentials'),
        contains('Email atau password yang kamu masukkan salah'),
      );
    });

    test('Memetakan error email belum dikonfirmasi', () {
      expect(
        ApiService.mapAuthErrorMessage('Email not confirmed'),
        contains('Email belum dikonfirmasi'),
      );
    });

    test('Memetakan error email sudah terdaftar', () {
      expect(
        ApiService.mapAuthErrorMessage('User already registered'),
        contains('Email sudah terdaftar'),
      );
    });

    test('Memetakan error password terlalu pendek & rate limit', () {
      expect(
        ApiService.mapAuthErrorMessage('Password should be at least 6 characters'),
        contains('minimal 8 karakter'),
      );
      expect(
        ApiService.mapAuthErrorMessage('Email rate limit exceeded'),
        contains('Terlalu banyak percobaan'),
      );
    });
  });
}
