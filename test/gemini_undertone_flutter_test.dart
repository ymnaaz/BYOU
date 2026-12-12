import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cocokin/halaman/hasil_page.dart';
import 'package:cocokin/halaman/rekomendasi_page.dart';
import 'package:cocokin/models/product_model.dart';
import 'package:cocokin/services/premium_access_helper.dart';
import 'package:cocokin/services/product_matching_helper.dart';

void main() {
  group('Gemini Undertone Integration in Flutter BYOU', () {
    testWidgets(
      'HasilPage menampilkan Warm / Cool / Neutral dari Gemini beserta penjelasan tanpa persentase akurasi',
      (tester) async {
        for (final entry in [
          ('warm', 'Warm'),
          ('cool', 'Cool'),
          ('neutral', 'Neutral'),
        ]) {
          final model = AnalysisResultModel.fromAnalyzeApiJson({
            'skin_tone': {'label': 'Medium', 'confidence': 0.80, 'hex': '#A87C64'},
            'personal_color': {'label': 'Autumn', 'confidence': 0.90},
            'undertone': {
              'status': 'completed',
              'label': entry.$1,
              'confidence': 'medium',
              'explanation': 'Estimasi visual menunjukkan kecenderungan ${entry.$1}.',
              'recommendation': 'Gunakan cahaya alami netral.',
            },
          });

          expect(model.hasValidUndertone, isTrue);
          expect(model.undertone, entry.$2);
          expect(model.undertoneStatus, 'completed');

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: HasilPage(
                    analysisResult: model,
                    accountType: AccountType.premium,
                    onGoToRekomendasi: () {},
                  ),
                ),
              ),
            ),
          );

          expect(find.text(entry.$2), findsOneWidget);
          expect(find.text('Undertone'), findsOneWidget);
          expect(find.text('Undertone (medium)'), findsNothing);
          expect(find.text('Catatan Estimasi Undertone'), findsNothing);
          expect(
            find.text('Estimasi visual menunjukkan kecenderungan ${entry.$1}.'),
            findsNothing,
          );
          expect(
            find.text('Saran: Gunakan cahaya alami netral.'),
            findsNothing,
          );
        }
      },
    );

    testWidgets(
      'HasilPage menangani Undertone uncertain dan unavailable tanpa crash dan tetap menampilkan Skin Tone & Personal Color',
      (tester) async {
        final uncertainModel = AnalysisResultModel.fromAnalyzeApiJson({
          'skin_tone': {'label': 'Light', 'confidence': 0.84, 'hex': '#D8B29F'},
          'personal_color': {'label': 'Summer', 'confidence': 0.88},
          'undertone': {
            'status': 'uncertain',
            'label': 'uncertain',
            'confidence': 'low',
            'explanation': 'Bukti visual belum cukup kuat.',
          },
        });

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: HasilPage(
                  analysisResult: uncertainModel,
                  accountType: AccountType.premium,
                  onGoToRekomendasi: () {},
                ),
              ),
            ),
          ),
        );

        expect(find.text('Light'), findsOneWidget);
        expect(find.text('Summer'), findsOneWidget);
        expect(find.text('Belum Pasti'), findsOneWidget);
        expect(find.text('Undertone • Perlu Foto Lain'), findsOneWidget);

        final unavailableModel = AnalysisResultModel.fromAnalyzeApiJson({
          'skin_tone': {'label': 'Deep', 'confidence': 0.76, 'hex': '#54382E'},
          'personal_color': {'label': 'Winter', 'confidence': 0.82},
          'undertone': {
            'status': 'unavailable',
            'label': null,
            'confidence': null,
            'explanation': 'Analisis Undertone sementara tidak tersedia.',
          },
        });

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: HasilPage(
                  analysisResult: unavailableModel,
                  accountType: AccountType.premium,
                  onGoToRekomendasi: () {},
                ),
              ),
            ),
          ),
        );

        expect(find.text('Deep'), findsOneWidget);
        expect(find.text('Winter'), findsOneWidget);
        expect(find.text('Tidak Tersedia'), findsOneWidget);
        expect(find.text('Undertone • Sementara Gangguan'), findsOneWidget);
      },
    );

    test(
      'ProductMatchingHelper memanfaatkan Undertone valid (+2) dan tetap aman saat uncertain/unavailable',
      () {
        final withWarm = AnalysisResultModel.fromAnalyzeApiJson({
          'skin_tone': {'label': 'Medium', 'confidence': 0.8, 'hex': '#A87C64'},
          'personal_color': {'label': 'Autumn', 'confidence': 0.9},
          'undertone': {'status': 'completed', 'label': 'warm', 'confidence': 'medium'},
        });
        final rankedWarm = ProductMatchingHelper.evaluateCatalogProducts(
          kCatalogProducts,
          analysis: withWarm,
        );
        expect(rankedWarm, isNotEmpty);
        expect((rankedWarm.first['matchScore'] as int), greaterThan(0));

        final withUnavailable = AnalysisResultModel.fromAnalyzeApiJson({
          'skin_tone': {'label': 'Medium', 'confidence': 0.8, 'hex': '#A87C64'},
          'personal_color': {'label': 'Autumn', 'confidence': 0.9},
          'undertone': {'status': 'unavailable', 'label': null},
        });
        final rankedFallback = ProductMatchingHelper.evaluateCatalogProducts(
          kCatalogProducts,
          analysis: withUnavailable,
        );
        expect(rankedFallback, isNotEmpty);
        expect((rankedFallback.first['matchScore'] as int), lessThanOrEqualTo(5));
      },
    );

    test(
      'Gemini Personal Color: Spring/Summer/Autumn/Winter, Uncertain, dan Unavailable (label: null) tetap kompatibel & copyWith aman',
      () {
        for (final season in ['Spring', 'Summer', 'Autumn', 'Winter']) {
          final parsed = AnalysisResultModel.fromAnalyzeApiJson({
            'skin_tone': {'label': 'Medium', 'confidence': 0.85, 'hex': '#A87C64'},
            'personal_color': {
              'status': 'completed',
              'label': season,
              'confidence': null,
              'confidence_level': 'medium',
              'explanation': 'Estimasi visual mengarah ke $season.',
              'recommendation': '',
            },
            'undertone': {'status': 'completed', 'label': 'neutral', 'confidence': 'medium'},
          }).copyWith(analysisId: 'test-$season');

          expect(parsed.personalColor, season);
          expect(parsed.personalColorStatus, 'completed');
          expect(parsed.hasValidPersonalColor, isTrue);
          expect(parsed.personalColorConfidence, isNull);
          expect(parsed.personalColorConfidenceLevel, 'medium');
          expect(parsed.personalColorExplanation, contains(season));
        }

        final uncertainPc = AnalysisResultModel.fromAnalyzeApiJson({
          'skin_tone': {'label': 'Deep', 'confidence': 0.81, 'hex': '#54382E'},
          'personal_color': {
            'status': 'uncertain',
            'label': 'Uncertain',
            'confidence': null,
            'confidence_level': 'low',
            'explanation': 'Bukti visual belum cukup kuat.',
            'recommendation': 'Coba foto ulang dengan cahaya netral.',
          },
          'undertone': {'status': 'completed', 'label': 'warm', 'confidence': 'medium'},
        });
        expect(uncertainPc.personalColor, 'Belum Pasti');
        expect(uncertainPc.isPersonalColorUncertain, isTrue);
        expect(uncertainPc.hasValidPersonalColor, isFalse);

        final unavailablePc = AnalysisResultModel.fromAnalyzeApiJson({
          'skin_tone': {'label': 'Light', 'confidence': 0.90, 'hex': '#D9AE94'},
          'personal_color': {
            'status': 'unavailable',
            'label': null,
            'confidence': null,
            'explanation': 'Layanan Personal Color sementara tidak tersedia.',
          },
          'undertone': {'status': 'completed', 'label': 'cool', 'confidence': 'medium'},
        });
        expect(unavailablePc.personalColor, 'Tidak Tersedia');
        expect(unavailablePc.isPersonalColorUnavailable, isTrue);
        expect(unavailablePc.hasValidPersonalColor, isFalse);

        // Recommendations still work via Skin Tone + Undertone even when Personal Color is unavailable
        final ranked = ProductMatchingHelper.evaluateCatalogProducts(
          kCatalogProducts,
          analysis: unavailablePc,
        );
        expect(ranked, isNotEmpty);
        expect((ranked.first['matchScore'] as int), lessThanOrEqualTo(4));
      },
    );

    test(
      'Gemini Skin Tone: Light/Medium/Deep, Uncertain, dan Unavailable (label: null) tetap kompatibel dengan ProductMatchingHelper',
      () {
        for (final tone in ['Light', 'Medium', 'Deep']) {
          final parsed = AnalysisResultModel.fromAnalyzeApiJson({
            'skin_tone': {
              'status': 'completed',
              'label': tone,
              'confidence': null,
              'confidence_level': 'medium',
              'hex': '#8C6258',
              'provider': 'gemini',
            },
            'personal_color': {'status': 'completed', 'label': 'Autumn', 'confidence': null},
            'undertone': {'status': 'completed', 'label': 'warm', 'confidence': 'medium'},
          });
          expect(parsed.skinTone, tone);
          expect(parsed.hasValidSkinTone, isTrue);
        }

        final uncertainSt = AnalysisResultModel.fromAnalyzeApiJson({
          'skin_tone': {'status': 'uncertain', 'label': 'Uncertain', 'hex': '#8C6258'},
          'personal_color': {'status': 'completed', 'label': 'Winter'},
          'undertone': {'status': 'completed', 'label': 'cool'},
        });
        expect(uncertainSt.skinTone, 'Belum Pasti');
        expect(uncertainSt.isSkinToneUncertain, isTrue);
        expect(uncertainSt.hasValidSkinTone, isFalse);

        final unavailableSt = AnalysisResultModel.fromAnalyzeApiJson({
          'skin_tone': {'status': 'unavailable', 'label': null, 'hex': '#8C6258'},
          'personal_color': {'status': 'completed', 'label': 'Spring'},
          'undertone': {'status': 'completed', 'label': 'warm'},
        });
        expect(unavailableSt.skinTone, 'Tidak Tersedia');
        expect(unavailableSt.isSkinToneUnavailable, isTrue);
        expect(unavailableSt.hasValidSkinTone, isFalse);

        final ranked = ProductMatchingHelper.evaluateCatalogProducts(
          kCatalogProducts,
          analysis: unavailableSt,
        );
        expect(ranked, isNotEmpty);
        expect((ranked.first['matchScore'] as int), lessThanOrEqualTo(5));
      },
    );
  });
}
