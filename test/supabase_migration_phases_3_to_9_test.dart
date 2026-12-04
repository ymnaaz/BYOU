import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cocokin/halaman/detail_riwayat_page.dart';
import 'package:cocokin/models/product_model.dart';
import 'package:cocokin/services/analysis_history_store.dart';
import 'package:cocokin/services/api_service.dart';
import 'package:cocokin/services/premium_access_helper.dart';
import 'package:cocokin/services/product_matching_helper.dart';

void main() {
  const sampleProductUuid = '11111111-1111-4111-8111-111111111111';
  const sampleShade1Uuid = '22222222-2222-4222-8222-222222222221';
  const sampleShade2Uuid = '22222222-2222-4222-8222-222222222222';
  const sampleUserUuid = '33333333-3333-4333-8333-333333333333';

  group('Fase 3 — Validasi Update Profil', () {
    test('Menolak nama/email kosong dan format email tidak valid', () async {
      final emptyRes = await ApiService.updateUserProfile(
        currentEmail: 'yumna@gmail.com',
        newName: '',
        newEmail: 'yumna@gmail.com',
      );
      expect(emptyRes['success'], isFalse);

      final badEmailRes = await ApiService.updateUserProfile(
        currentEmail: 'yumna@gmail.com',
        newName: 'Yumna',
        newEmail: 'bukan-email',
      );
      expect(badEmailRes['success'], isFalse);
      expect(badEmailRes['message'], contains('Format email tidak valid'));
    });
  });

  group('Fase 4 — Pemetaan Katalog Produk & Shades UUID + Scoring +3/+2/+2', () {
    test('mapSupabaseProductRow memetakan produk UUID, sort_order shade, hex, dan fallback URL', () {
      final rawRow = {
        'id': sampleProductUuid,
        'legacy_id': 101,
        'name': 'Powerstay Matte Lip Cream',
        'brand': 'Make Over',
        'category': 'Lip Product',
        'product_type': 'lip',
        'description': 'Lip cream matte tahan lama.',
        'price': 95000,
        'shopee_url': '',
        'tokopedia_url': '',
        'image_url': 'lip_101.png',
        'shades': [
          {
            'id': sampleShade2Uuid,
            'name': 'Warm Terracotta',
            'color_hex': '#B6634B',
            'skin_tone': 'Medium, Deep',
            'undertone': 'Warm',
            'personal_color': 'Warm Autumn',
            'sort_order': 2,
          },
          {
            'id': sampleShade1Uuid,
            'name': 'Cool Berry',
            'color_hex': '#9C3D61',
            'skin_tone': 'Light',
            'undertone': 'Cool',
            'personal_color': 'Cool Winter',
            'sort_order': 1,
          },
        ],
      };

      final mapped = ApiService.mapSupabaseProductRow(rawRow);
      expect(mapped['id'], sampleProductUuid);
      expect(mapped['legacyId'], 101);
      expect(mapped['price'], 95000);
      expect(mapped['priceLabel'], 'Rp95.000');
      expect(mapped['type'], 'lip');
      expect(mapped['shade'], 'Cool Berry'); // sort_order 1 duluan
      expect(mapped['shadeId'], sampleShade1Uuid);
      expect(mapped['shadeHex'], 0xFF9C3D61);
      expect(
        (mapped['shopeeUrl'] as String).startsWith('https://shopee.co.id/search'),
        isTrue,
      );
      expect(
        (mapped['tokopediaUrl'] as String).startsWith('https://www.tokopedia.com/search'),
        isTrue,
      );

      // Verifikasi scoring +3/+2/+2 tetap memilih shade terbaik & meneruskan shadeId UUID
      const analysis = AnalysisResultModel(
        skinTone: 'Medium',
        skinToneHex: 0xFF8C6258,
        undertone: 'Warm',
        undertoneHex: 0xFFDEC4A1,
        personalColor: 'Warm Autumn',
      );
      final evaluated = ProductMatchingHelper.evaluateCatalogProducts(
        [mapped],
        analysis: analysis,
      );
      expect(evaluated.first['shade'], 'Warm Terracotta');
      expect(evaluated.first['shadeId'], sampleShade2Uuid);
      expect(evaluated.first['matchScore'], 7);

      final refs = AnalysisHistoryStore.buildRecommendationRefs(
        catalog: [mapped],
        analysis: analysis,
      );
      expect(refs.length, 1);
      expect(refs.first.productId, sampleProductUuid);
      expect(refs.first.shadeId, sampleShade2Uuid);
      expect(refs.first.score, 7);
    });
  });

  group('Fase 5 & 6 — Riwayat Analisis & Rekomendasi Historis (UUID + Legacy)', () {
    test('isValidUuid membedakan UUID valid dari legacy ID', () {
      expect(ApiService.isValidUuid(sampleProductUuid), isTrue);
      expect(ApiService.isValidUuid('prod-101'), isFalse);
      expect(ApiService.isValidUuid(''), isFalse);
    });

    test('mapSupabaseHistoryRow memetakan nested analysis_recommendations terurut ranking ASC + photoPath', () {
      final row = {
        'id': '44444444-4444-4444-8444-444444444444',
        'analysis_id': 'anl_20261130_abcd',
        'user_id': sampleUserUuid,
        'photo_path': '$sampleUserUuid/anl_20261130_abcd.jpg',
        'skin_tone': 'Medium',
        'skin_tone_hex': 0xFF8C6258,
        'undertone': 'Warm',
        'undertone_hex': 0xFFDEC4A1,
        'personal_color': 'Warm Autumn',
        'summary': 'Palet earthy hangat.',
        'palette': [
          {'name': 'Deep Espresso', 'hex': 0xFF6B381B},
        ],
        'created_at': '2026-11-30T06:00:00Z',
        'analysis_recommendations': [
          {
            'product_id': sampleProductUuid,
            'shade_id': sampleShade2Uuid,
            'shade_name': 'Warm Terracotta',
            'shade_hex': 0xFFB6634B,
            'ranking': 2,
            'score': 5,
          },
          {
            'product_id': '55555555-5555-4555-8555-555555555555',
            'shade_id': sampleShade1Uuid,
            'shade_name': 'Peach Sun',
            'shade_hex': 0xFFDE876B,
            'ranking': 1,
            'score': 7,
          },
        ],
      };

      final session = ApiService.mapSupabaseHistoryRow(
        row,
        userEmail: 'yumna@gmail.com',
        signedPhotoUrl: 'https://example.supabase.co/storage/v1/object/sign/analysis-images/signed',
      );

      expect(session.analysisId, 'anl_20261130_abcd');
      expect(session.userId, sampleUserUuid);
      expect(session.photoPath, '$sampleUserUuid/anl_20261130_abcd.jpg');
      expect(session.photoUrl, contains('/sign/analysis-images/'));
      expect(session.recommendations.length, 2);
      expect(session.recommendations.first.ranking, 1);
      expect(session.recommendations.first.shadeName, 'Peach Sun');
      expect(session.recommendations.last.ranking, 2);
      expect(session.recommendations.last.shadeId, sampleShade2Uuid);
    });

    testWidgets('DetailRiwayatPage meresolusi rekomendasi baik berbasis UUID maupun legacyId (prod-101)', (tester) async {
      final catalog = [
        ApiService.mapSupabaseProductRow({
          'id': sampleProductUuid,
          'legacy_id': 101,
          'name': 'Velvet Lip Tint',
          'brand': 'Make Over',
          'category': 'Lip Product',
          'product_type': 'lip',
          'price': 85000,
          'shades': [
            {
              'id': sampleShade2Uuid,
              'name': 'Warm Terracotta',
              'color_hex': '#B6634B',
              'skin_tone': 'Medium',
              'undertone': 'Warm',
              'personal_color': 'Warm Autumn',
              'sort_order': 1,
            },
          ],
        }),
      ];

      const sessionWithLegacyRef = AnalysisHistorySession(
        analysisId: 'anl_legacy_ref',
        userEmail: 'yumna@gmail.com',
        skinTone: 'Medium',
        skinToneHex: 0xFF8C6258,
        undertone: 'Warm',
        undertoneHex: 0xFFDEC4A1,
        personalColor: 'Warm Autumn',
        summary: 'Ringkasan',
        palette: [
          {'name': 'Deep Espresso', 'hex': 0xFF6B381B},
        ],
        createdAt: '2026-11-30 06:30',
        recommendations: [
          AnalysisRecommendationRef(
            productId: 'prod-101',
            shadeName: 'Warm Terracotta',
            shadeHex: 0xFFB6634B,
            ranking: 1,
            score: 7,
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DetailRiwayatPage(
                session: sessionWithLegacyRef,
                accountType: AccountType.premium,
                initialCatalog: catalog,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Make Over • Velvet Lip Tint'), findsOneWidget);
      expect(find.text('Shade: Warm Terracotta • Lip Product'), findsOneWidget);
    });
  });

  group('Fase 7 — Storage Path Privat & Signed URL Safety', () {
    test('Path objek mengikuti struktur RLS {auth.uid()}/...', () {
      expect(
        ApiService.buildAnalysisPhotoPath(
          userId: sampleUserUuid,
          analysisId: 'anl_12345_ab',
        ),
        '$sampleUserUuid/anl_12345_ab.jpg',
      );
      expect(
        ApiService.buildAnalysisPhotoPath(
          userId: sampleUserUuid,
          analysisId: 'anl_12345_ab',
          extension: 'png',
        ),
        '$sampleUserUuid/anl_12345_ab.png',
      );
      expect(
        ApiService.buildProfilePhotoPath(userId: sampleUserUuid),
        '$sampleUserUuid/avatar.jpg',
      );
      expect(
        ApiService.isValidUserStoragePath(
          '$sampleUserUuid/anl_12345_ab.png',
          sampleUserUuid,
        ),
        isTrue,
      );
      expect(
        ApiService.isValidUserStoragePath(
          r'C:\Users\ASUS\photo.jpg',
          sampleUserUuid,
        ),
        isFalse,
      );
      expect(
        ApiService.isValidUserStoragePath(
          '/data/user/0/io.cocokin.app/cache/photo.jpg',
          sampleUserUuid,
        ),
        isFalse,
      );
      expect(
        ApiService.isValidUserStoragePath(
          '99999999-9999-4999-8999-999999999999/anl_1.jpg',
          sampleUserUuid,
        ),
        isFalse,
      );
    });

    test('Konversi warna RGB 24-bit int4 PostgreSQL <-> ARGB 32-bit opaque berjalan lossless tanpa overflow', () {
      const int argbSkin = 0xFF8C6258;
      const int argbShade = 0xFFB6634B;
      final int dbSkin = AnalysisResultModel.toDbRgbInt(argbSkin);
      final int dbShade = AnalysisResultModel.toDbRgbInt(argbShade);

      // Wajib muat pada PostgreSQL signed 32-bit INTEGER (maks 2147483647)
      expect(dbSkin, lessThanOrEqualTo(2147483647));
      expect(dbSkin, greaterThanOrEqualTo(0));
      expect(dbShade, lessThanOrEqualTo(2147483647));

      final session = ApiService.mapSupabaseHistoryRow(
        {
          'id': '44444444-4444-4444-8444-444444444444',
          'analysis_id': 'anl_int4_roundtrip',
          'user_id': sampleUserUuid,
          'photo_path': '$sampleUserUuid/anl_int4_roundtrip.png',
          'skin_tone': 'Medium',
          'skin_tone_hex': dbSkin,
          'undertone': 'Warm',
          'undertone_hex': AnalysisResultModel.toDbRgbInt(0xFFDEC4A1),
          'personal_color': 'Warm Autumn',
          'summary': 'Roundtrip int4.',
          'created_at': '2026-11-30T16:00:00Z',
          'analysis_recommendations': [
            {
              'product_id': sampleProductUuid,
              'shade_id': sampleShade1Uuid,
              'shade_name': 'Warm Terracotta',
              'shade_hex': dbShade,
              'ranking': 1,
              'score': 7,
            },
          ],
        },
        userEmail: 'yumna@gmail.com',
      );

      expect(session.skinToneHex, argbSkin);
      expect(session.undertoneHex, 0xFFDEC4A1);
      expect(session.recommendations.single.shadeHex, argbShade);
    });

    test('Helper Storage mengembalikan null dengan aman saat Supabase belum dikonfigurasi', () async {
      final signed = await ApiService.createSignedPhotoUrl(
        bucket: 'analysis-images',
        path: '$sampleUserUuid/anl_1.jpg',
      );
      expect(signed, isNull);

      final uploadedAnalysis = await ApiService.uploadAnalysisPhotoWithPath(
        userKey: sampleUserUuid,
        analysisId: 'anl_1',
        bytes: Uint8List.fromList([1, 2, 3]),
      );
      expect(uploadedAnalysis, isNull);

      final uploadedProfile = await ApiService.uploadProfilePhoto(
        bytes: Uint8List.fromList([1, 2, 3]),
      );
      expect(uploadedProfile, isNull);

      final profileSigned = await ApiService.fetchProfilePhotoSignedUrl();
      expect(profileSigned, isNull);
    });
  });

  group('Fase 8 & 9 — Premium & Admin Guard saat Tanpa Sesi Supabase', () {
    test('isCurrentUserAdmin false dan operasi admin ditolak tanpa sesi Supabase aktif', () async {
      expect(await ApiService.isCurrentUserAdmin(), isFalse);

      final createRes = await ApiService.adminCreateProduct({'name': 'Test'});
      expect(createRes['success'], isFalse);

      final updateRes = await ApiService.adminUpdateProduct(
        sampleProductUuid,
        {'price': 99000},
      );
      expect(updateRes['success'], isFalse);

      final deleteRes = await ApiService.adminDeleteProduct(sampleProductUuid);
      expect(deleteRes['success'], isFalse);
    });

    test('fetchMembershipStatus mengembalikan null dengan aman saat belum login Supabase', () async {
      expect(await ApiService.fetchMembershipStatus('yumna@gmail.com'), isNull);
    });
  });
}
