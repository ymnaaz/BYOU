import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:cocokin/halaman/rekomendasi_page.dart';
import 'package:cocokin/models/product_model.dart';
import 'package:cocokin/services/api_service.dart';
import 'package:cocokin/services/gemini_config.dart';
import 'package:cocokin/services/gemini_face_analysis_service.dart';
import 'package:cocokin/services/product_matching_helper.dart';

class _CapturedRequest {
  Uri? uri;
  final Map<String, String> headers = {};
  final List<int> bodyBytes = [];

  Map<String, dynamic> get jsonBody =>
      Map<String, dynamic>.from(jsonDecode(utf8.decode(bodyBytes)) as Map);
}

class _MockHttpHeaders implements HttpHeaders {
  final Map<String, String> _map;
  _MockHttpHeaders(this._map);

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _map[name.toLowerCase()] = value.toString();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MockHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> _bytes;

  _MockHttpClientResponse(this.statusCode, String body)
      : _bytes = utf8.encode(body);

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable([_bytes]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MockHttpClientRequest implements HttpClientRequest {
  final _CapturedRequest captured;
  final Future<HttpClientResponse> Function(_CapturedRequest req) responder;
  @override
  late final HttpHeaders headers = _MockHttpHeaders(captured.headers);
  @override
  int contentLength = -1;

  _MockHttpClientRequest(this.captured, this.responder);

  @override
  void add(List<int> data) {
    captured.bodyBytes.addAll(data);
  }

  @override
  Future<HttpClientResponse> close() => responder(captured);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MockHttpClient implements HttpClient {
  final _CapturedRequest captured;
  final Future<HttpClientResponse> Function(_CapturedRequest req) responder;
  @override
  Duration? connectionTimeout;

  _MockHttpClient(this.captured, this.responder);

  @override
  Future<HttpClientRequest> postUrl(Uri url) async {
    captured.uri = url;
    return _MockHttpClientRequest(captured, responder);
  }

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

String _wrapGeminiEnvelope(Map<String, dynamic> structuredJson) {
  return jsonEncode({
    'candidates': [
      {
        'content': {
          'role': 'model',
          'parts': [
            {'text': jsonEncode(structuredJson)},
          ],
        },
      },
    ],
  });
}

Map<String, dynamic> _validGeminiPayload({
  String skinToneLabel = 'Medium',
  String skinToneHex = '#C6946E',
  String undertoneLabel = 'warm',
  String personalColorSeason = 'Autumn',
  String value = 'medium',
  String chroma = 'muted',
  String contrast = 'medium',
  int faceCount = 1,
  bool isUsable = true,
  String rejectReason = 'none',
  List<String> qualityWarnings = const [],
  List<String> qualityConcern = const [],
}) {
  return {
    'face_validation': {
      'face_count': faceCount,
      'is_usable': isUsable,
      'reject_reason': rejectReason,
      'quality_warnings': qualityWarnings,
    },
    'skin_tone': {
      'label': skinToneLabel,
      'hex': skinToneHex,
      'confidence': 'high',
      'explanation': 'Kecerahan kulit alami wajah berada pada kategori $skinToneLabel.',
      'recommendation': 'Pilih shade complexion yang senada dengan tingkat kecerahan kulitmu.',
    },
    'undertone': {
      'label': undertoneLabel,
      'confidence': 'medium',
      'explanation': 'Rona dasar kulit wajah menunjukkan kecenderungan $undertoneLabel.',
      'quality_concern': qualityConcern,
      'recommendation': 'Gunakan pencahayaan alami netral untuk hasil terbaik.',
    },
    'personal_color': {
      'season': personalColorSeason,
      'confidence': 'high',
      'value': value,
      'chroma': chroma,
      'contrast': contrast,
      'explanation': 'Kombinasi rona dasar, value, chroma, dan kontras mengarah ke $personalColorSeason.',
      'recommendation': 'Gunakan palet warna $personalColorSeason sebagai referensi.',
    },
  };
}

void main() {
  final dummyJpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10]);
  final dummyPng = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  final dummyWebp = Uint8List.fromList([
    0x52, 0x49, 0x46, 0x46, 0x24, 0x00, 0x00, 0x00,
    0x57, 0x45, 0x42, 0x50,
  ]);

  setUp(() {
    GeminiConfig.setTestOverrides(
      apiKey: 'test-secret-gemini-key-12345',
      model: 'gemini-2.5-flash',
      fallbackModels: 'gemini-2.5-flash-lite',
    );
    GeminiFaceAnalysisService.httpClientFactoryOverride = null;
  });

  tearDown(() {
    GeminiConfig.resetTestOverrides();
    GeminiFaceAnalysisService.httpClientFactoryOverride = null;
  });

  group('GeminiConfig — Daftar Prioritas Model', () {
    test('modelPriorityList menggabungkan model utama + fallback, menghapus kosong & duplikat, mempertahankan urutan', () {
      GeminiConfig.setTestOverrides(
        model: 'gemini-2.5-flash',
        fallbackModels: ' gemini-2.5-flash-lite , , gemini-2.5-flash, gemini-2.0-flash , gemini-2.5-flash-lite ',
      );
      expect(
        GeminiConfig.modelPriorityList,
        ['gemini-2.5-flash', 'gemini-2.5-flash-lite', 'gemini-2.0-flash'],
      );

      GeminiConfig.setTestOverrides(
        model: 'gemini-2.5-flash',
        fallbackModels: '',
      );
      expect(GeminiConfig.modelPriorityList, ['gemini-2.5-flash']);
    });
  });

  group('GeminiFaceAnalysisService — Parsing Sukses & Integrasi', () {
    test(
      '1. Parsing sukses untuk kombinasi valid (Light/Medium/Deep, warm/cool/neutral, Spring/Summer/Autumn/Winter) & cocok dengan ProductMatchingHelper',
      () async {
        final cases = [
          ('Light', '#E5C3AE', 'cool', 'Cool', 'Summer', 'light', 'muted', 'low', dummyPng, 'image/png'),
          ('Medium', '#C6946E', 'warm', 'Warm', 'Autumn', 'medium', 'muted', 'medium', dummyJpeg, 'image/jpeg'),
          ('Deep', '#6A4435', 'neutral', 'Neutral', 'Winter', 'deep', 'clear', 'high', dummyWebp, 'image/webp'),
          ('Light', '#DFB99B', 'warm', 'Warm', 'Spring', 'light', 'clear', 'low', dummyJpeg, 'image/jpeg'),
        ];

        for (final c in cases) {
          final captured = _CapturedRequest();
          final payload = _validGeminiPayload(
            skinToneLabel: c.$1,
            skinToneHex: c.$2,
            undertoneLabel: c.$3,
            personalColorSeason: c.$5,
            value: c.$6,
            chroma: c.$7,
            contrast: c.$8,
          );

          final result = await GeminiFaceAnalysisService.analyzeFaceBytes(
            c.$9,
            analysisId: 'anl_${c.$1}_${c.$5}',
            httpClientFactory: () => _MockHttpClient(
              captured,
              (_) async => _MockHttpClientResponse(
                200,
                _wrapGeminiEnvelope(payload),
              ),
            ),
          );

          // Verifikasi request Gemini REST API
          expect(
            captured.uri.toString(),
            'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent',
          );
          expect(captured.headers['x-goog-api-key'], 'test-secret-gemini-key-12345');
          expect(captured.headers['content-type'], 'application/json');
          final reqBody = captured.jsonBody;
          expect(reqBody['generationConfig']['temperature'], 0.1);
          expect(reqBody['generationConfig']['responseMimeType'], 'application/json');
          expect(reqBody['generationConfig']['responseSchema'], isA<Map>());
          expect(
            reqBody['generationConfig']['thinkingConfig']['thinkingBudget'],
            0,
          );
          final inlineData = reqBody['contents'][0]['parts'][1]['inline_data'];
          expect(inlineData['mime_type'], c.$10);
          expect(inlineData['data'], base64Encode(c.$9));

          // Verifikasi hasil AnalysisResultModel (selalu completed & tidak pernah Belum Pasti)
          expect(result.analysisId, 'anl_${c.$1}_${c.$5}');
          expect(result.skinTone, c.$1);
          expect(result.skinTone, isNot('Belum Pasti'));
          expect(result.skinToneStatus, 'completed');
          expect(result.hasValidSkinTone, isTrue);
          expect(result.skinToneHex, AnalysisResultModel.parseHexColorString(c.$2));
          expect(result.undertone, c.$4);
          expect(result.undertone, isNot('Belum Pasti'));
          expect(result.undertoneStatus, 'completed');
          expect(result.hasValidUndertone, isTrue);
          expect(result.undertoneConfidence, 'medium');
          expect(result.undertoneExplanation, isNotEmpty);
          expect(result.undertoneRecommendation, isNotEmpty);
          expect(result.personalColor, c.$5);
          expect(result.personalColor, isNot('Belum Pasti'));
          expect(result.personalColorStatus, 'completed');
          expect(result.hasValidPersonalColor, isTrue);
          expect(result.personalColorConfidenceLevel, 'high');
          expect(result.personalColorExplanation, isNotEmpty);
          expect(result.personalColorRecommendation, isNotEmpty);
          expect(result.palette, isNotEmpty);
          expect(result.summary, isNotEmpty);
          expect(result.metrics, {
            'value': c.$6,
            'chroma': c.$7,
            'contrast': c.$8,
            'provider': 'gemini',
            'model': 'gemini-2.5-flash',
            'used_fallback': false,
            'attempted_models': ['gemini-2.5-flash'],
          });

          // Verifikasi kompatibilitas dengan ProductMatchingHelper (+3/+2/+2)
          final ranked = ProductMatchingHelper.evaluateCatalogProducts(
            kCatalogProducts,
            analysis: result,
          );
          expect(ranked, isNotEmpty);
          expect(ranked.first['isPersonalized'], isTrue);
          expect((ranked.first['matchScore'] as int), greaterThan(0));
          expect((ranked.first['matchScore'] as int), lessThanOrEqualTo(7));
        }
      },
    );

    test('ApiService.analyzeFacePhoto memanggil GeminiFaceAnalysisService secara langsung', () async {
      final captured = _CapturedRequest();
      GeminiFaceAnalysisService.httpClientFactoryOverride = () => _MockHttpClient(
            captured,
            (_) async => _MockHttpClientResponse(
              200,
              _wrapGeminiEnvelope(_validGeminiPayload()),
            ),
          );

      final result = await ApiService.analyzeFacePhoto(
        'wajah.jpg',
        imageBytes: dummyJpeg,
        analysisId: 'anl_via_api_service',
      );

      expect(result.analysisId, 'anl_via_api_service');
      expect(result.skinTone, 'Medium');
      expect(result.undertone, 'Warm');
      expect(result.personalColor, 'Autumn');
      expect(result.metrics?['provider'], 'gemini');
      expect(result.metrics?['used_fallback'], isFalse);
      expect(result.metrics?['attempted_models'], ['gemini-2.5-flash']);
    });
  });

  group('GeminiFaceAnalysisService — Validasi Wajah & Penolakan', () {
    test('2a. Penolakan no_face melempar AiAnalysisException(errorCode: no_face)', () async {
      final captured = _CapturedRequest();
      final payload = _validGeminiPayload(
        faceCount: 0,
        isUsable: false,
        rejectReason: 'no_face',
        qualityWarnings: ['Tidak ditemukan wajah yang jelas pada foto.'],
      );

      await expectLater(
        () => GeminiFaceAnalysisService.analyzeFaceBytes(
          dummyJpeg,
          httpClientFactory: () => _MockHttpClient(
            captured,
            (_) async => _MockHttpClientResponse(200, _wrapGeminiEnvelope(payload)),
          ),
        ),
        throwsA(
          isA<AiAnalysisException>()
              .having((e) => e.errorCode, 'errorCode', 'no_face')
              .having((e) => e.statusCode, 'statusCode', 422)
              .having((e) => e.qualityWarnings, 'qualityWarnings', isNotEmpty),
        ),
      );
    });

    test('2b. Penolakan multi_face melempar AiAnalysisException(errorCode: multi_face)', () async {
      final captured = _CapturedRequest();
      final payload = _validGeminiPayload(
        faceCount: 2,
        isUsable: false,
        rejectReason: 'multi_face',
        qualityWarnings: ['Terdeteksi 2 wajah dalam satu bingkai.'],
      );

      await expectLater(
        () => GeminiFaceAnalysisService.analyzeFaceBytes(
          dummyJpeg,
          httpClientFactory: () => _MockHttpClient(
            captured,
            (_) async => _MockHttpClientResponse(200, _wrapGeminiEnvelope(payload)),
          ),
        ),
        throwsA(
          isA<AiAnalysisException>()
              .having((e) => e.errorCode, 'errorCode', 'multi_face')
              .having((e) => e.statusCode, 'statusCode', 422),
        ),
      );
    });

    test('2c. Penolakan quality_failed melempar AiAnalysisException(errorCode: quality_failed)', () async {
      final captured = _CapturedRequest();
      final payload = _validGeminiPayload(
        faceCount: 1,
        isUsable: false,
        rejectReason: 'quality_failed',
        qualityWarnings: ['Foto terlalu gelap dan buram.'],
      );

      await expectLater(
        () => GeminiFaceAnalysisService.analyzeFaceBytes(
          dummyJpeg,
          httpClientFactory: () => _MockHttpClient(
            captured,
            (_) async => _MockHttpClientResponse(200, _wrapGeminiEnvelope(payload)),
          ),
        ),
        throwsA(
          isA<AiAnalysisException>()
              .having((e) => e.errorCode, 'errorCode', 'quality_failed')
              .having((e) => e.statusCode, 'statusCode', 422)
              .having(
                (e) => e.qualityWarnings,
                'qualityWarnings',
                contains('Foto terlalu gelap dan buram.'),
              ),
        ),
      );
    });
  });

  group('GeminiFaceAnalysisService — Penolakan Uncertain & Schema Ketat', () {
    test('3a. responseSchema tidak mengandung opsi Uncertain/uncertain', () {
      final props = GeminiFaceAnalysisService.responseSchema['properties'] as Map;
      final skinEnum = ((props['skin_tone'] as Map)['properties'] as Map)['label']['enum'] as List;
      final utEnum = ((props['undertone'] as Map)['properties'] as Map)['label']['enum'] as List;
      final pcProps = (props['personal_color'] as Map)['properties'] as Map;

      expect(skinEnum, ['Light', 'Medium', 'Deep']);
      expect(utEnum, ['warm', 'cool', 'neutral']);
      expect(pcProps['season']['enum'], ['Spring', 'Summer', 'Autumn', 'Winter']);
      expect(pcProps['value']['enum'], ['light', 'medium', 'deep']);
      expect(pcProps['chroma']['enum'], ['muted', 'medium', 'clear']);
      expect(pcProps['contrast']['enum'], ['low', 'medium', 'high']);
    });

    test('3b. Respons yang masih menyelipkan Uncertain/uncertain ditolak validator sebagai invalid_response', () async {
      GeminiConfig.setTestOverrides(
        apiKey: 'test-secret-gemini-key-12345',
        model: 'gemini-2.5-flash',
        fallbackModels: '',
      );

      final invalidPayloads = [
        _validGeminiPayload(skinToneLabel: 'Uncertain'),
        _validGeminiPayload(undertoneLabel: 'uncertain'),
        _validGeminiPayload(personalColorSeason: 'Uncertain'),
        _validGeminiPayload(value: 'uncertain'),
        _validGeminiPayload(chroma: 'uncertain'),
        _validGeminiPayload(contrast: 'uncertain'),
      ];

      for (final payload in invalidPayloads) {
        await expectLater(
          () => GeminiFaceAnalysisService.analyzeFaceBytes(
            dummyJpeg,
            httpClientFactory: () => _MockHttpClient(
              _CapturedRequest(),
              (_) async => _MockHttpClientResponse(200, _wrapGeminiEnvelope(payload)),
            ),
          ),
          throwsA(
            isA<AiAnalysisException>()
                .having((e) => e.errorCode, 'errorCode', 'invalid_response'),
          ),
        );
      }
    });

    test('3c. Model 1 menyelipkan uncertain -> ditolak dan otomatis fallback ke Model 2 hingga sukses', () async {
      final calledUris = <String>[];
      final invalidPayload = _validGeminiPayload(
        undertoneLabel: 'uncertain',
        personalColorSeason: 'Uncertain',
      );
      final validPayload = _validGeminiPayload(
        skinToneLabel: 'Deep',
        skinToneHex: '#6A4435',
        undertoneLabel: 'cool',
        personalColorSeason: 'Winter',
        value: 'deep',
        chroma: 'clear',
        contrast: 'high',
      );

      final result = await GeminiFaceAnalysisService.analyzeFaceBytes(
        dummyJpeg,
        analysisId: 'anl_uncertain_fallback',
        httpClientFactory: () => _MockHttpClient(
          _CapturedRequest(),
          (req) async {
            calledUris.add(req.uri.toString());
            if (calledUris.length == 1) {
              return _MockHttpClientResponse(200, _wrapGeminiEnvelope(invalidPayload));
            }
            return _MockHttpClientResponse(200, _wrapGeminiEnvelope(validPayload));
          },
        ),
      );

      expect(calledUris.length, 2);
      expect(calledUris[0], contains('gemini-2.5-flash:generateContent'));
      expect(calledUris[1], contains('gemini-2.5-flash-lite:generateContent'));
      expect(result.skinTone, 'Deep');
      expect(result.skinToneStatus, 'completed');
      expect(result.undertone, 'Cool');
      expect(result.undertoneStatus, 'completed');
      expect(result.personalColor, 'Winter');
      expect(result.personalColorStatus, 'completed');
      expect(result.metrics?['model'], 'gemini-2.5-flash-lite');
      expect(result.metrics?['used_fallback'], isTrue);
      expect(
        result.metrics?['attempted_models'],
        ['gemini-2.5-flash', 'gemini-2.5-flash-lite'],
      );
    });
  });

  group('GeminiFaceAnalysisService — Penanganan Error Dasar', () {
    test('4a. api_key_missing saat GEMINI_API_KEY kosong', () async {
      GeminiConfig.setTestOverrides(apiKey: '');

      await expectLater(
        () => GeminiFaceAnalysisService.analyzeFaceBytes(dummyJpeg),
        throwsA(
          isA<AiAnalysisException>()
              .having((e) => e.errorCode, 'errorCode', 'api_key_missing'),
        ),
      );
    });

    test('4b. HTTP 429 pada satu-satunya model melempar rate_limited dan tidak membocorkan API key', () async {
      GeminiConfig.setTestOverrides(
        apiKey: 'test-secret-gemini-key-12345',
        model: 'gemini-2.5-flash',
        fallbackModels: '',
      );

      await expectLater(
        () => GeminiFaceAnalysisService.analyzeFaceBytes(
          dummyJpeg,
          httpClientFactory: () => _MockHttpClient(
            _CapturedRequest(),
            (_) async => _MockHttpClientResponse(429, '{"error":{"message":"Quota exceeded"}}'),
          ),
        ),
        throwsA(
          isA<AiAnalysisException>()
              .having((e) => e.errorCode, 'errorCode', 'rate_limited')
              .having((e) => e.statusCode, 'statusCode', 429)
              .having(
                (e) => e.message.contains('test-secret-gemini-key-12345'),
                'doesNotLeakApiKey',
                isFalse,
              ),
        ),
      );
    });

    test('4c. Timeout pada satu-satunya model melempar timeout', () async {
      GeminiConfig.setTestOverrides(
        apiKey: 'test-secret-gemini-key-12345',
        model: 'gemini-2.5-flash',
        fallbackModels: '',
      );

      await expectLater(
        () => GeminiFaceAnalysisService.analyzeFaceBytes(
          dummyJpeg,
          requestTimeout: const Duration(milliseconds: 50),
          perModelTimeout: const Duration(milliseconds: 50),
          httpClientFactory: () => _MockHttpClient(
            _CapturedRequest(),
            (_) async {
              await Future<void>.delayed(const Duration(milliseconds: 250));
              return _MockHttpClientResponse(200, '{}');
            },
          ),
        ),
        throwsA(
          isA<AiAnalysisException>()
              .having((e) => e.errorCode, 'errorCode', 'timeout'),
        ),
      );
    });

    test('4d. JSON tidak valid atau enum melanggar skema (mis. Dark) melempar invalid_response', () async {
      GeminiConfig.setTestOverrides(
        apiKey: 'test-secret-gemini-key-12345',
        model: 'gemini-2.5-flash',
        fallbackModels: '',
      );

      // Kasus 1: Raw body bukan JSON valid
      await expectLater(
        () => GeminiFaceAnalysisService.analyzeFaceBytes(
          dummyJpeg,
          httpClientFactory: () => _MockHttpClient(
            _CapturedRequest(),
            (_) async => _MockHttpClientResponse(200, 'NOT_JSON_AT_ALL'),
          ),
        ),
        throwsA(
          isA<AiAnalysisException>()
              .having((e) => e.errorCode, 'errorCode', 'invalid_response'),
        ),
      );

      // Kasus 2: Teks candidate bukan JSON valid
      await expectLater(
        () => GeminiFaceAnalysisService.analyzeFaceBytes(
          dummyJpeg,
          httpClientFactory: () => _MockHttpClient(
            _CapturedRequest(),
            (_) async => _MockHttpClientResponse(
              200,
              jsonEncode({
                'candidates': [
                  {
                    'content': {
                      'parts': [
                        {'text': '{broken json'},
                      ],
                    },
                  },
                ],
              }),
            ),
          ),
        ),
        throwsA(
          isA<AiAnalysisException>()
              .having((e) => e.errorCode, 'errorCode', 'invalid_response'),
        ),
      );

      // Kasus 3: Label terlarang "Dark" pada skin_tone ditolak ketat
      final invalidEnumPayload = _validGeminiPayload(skinToneLabel: 'Dark');
      await expectLater(
        () => GeminiFaceAnalysisService.analyzeFaceBytes(
          dummyJpeg,
          httpClientFactory: () => _MockHttpClient(
            _CapturedRequest(),
            (_) async => _MockHttpClientResponse(
              200,
              _wrapGeminiEnvelope(invalidEnumPayload),
            ),
          ),
        ),
        throwsA(
          isA<AiAnalysisException>()
              .having((e) => e.errorCode, 'errorCode', 'invalid_response'),
        ),
      );
    });

    test('4e. Gangguan jaringan (SocketException) melempar network_error dan HTTP 503 melempar service_unavailable', () async {
      GeminiConfig.setTestOverrides(
        apiKey: 'test-secret-gemini-key-12345',
        model: 'gemini-2.5-flash',
        fallbackModels: '',
      );

      await expectLater(
        () => GeminiFaceAnalysisService.analyzeFaceBytes(
          dummyJpeg,
          httpClientFactory: () => _MockHttpClient(
            _CapturedRequest(),
            (_) => throw const SocketException('No internet'),
          ),
        ),
        throwsA(
          isA<AiAnalysisException>()
              .having((e) => e.errorCode, 'errorCode', 'network_error'),
        ),
      );

      await expectLater(
        () => GeminiFaceAnalysisService.analyzeFaceBytes(
          dummyJpeg,
          httpClientFactory: () => _MockHttpClient(
            _CapturedRequest(),
            (_) async => _MockHttpClientResponse(503, '{"error":"Service unavailable"}'),
          ),
        ),
        throwsA(
          isA<AiAnalysisException>()
              .having((e) => e.errorCode, 'errorCode', 'service_unavailable')
              .having((e) => e.statusCode, 'statusCode', 503),
        ),
      );
    });
  });

  group('GeminiFaceAnalysisService — Automatic Model Fallback', () {
    test('Fallback 1: Model 1 gagal HTTP 429 (rate_limited) -> pindah ke Model 2 dan sukses', () async {
      GeminiConfig.setTestOverrides(
        apiKey: 'test-secret-gemini-key-12345',
        model: 'gemini-2.5-flash',
        fallbackModels: 'gemini-2.5-flash-lite',
      );
      final calledUris = <String>[];

      final result = await GeminiFaceAnalysisService.analyzeFaceBytes(
        dummyJpeg,
        analysisId: 'anl_fb_429',
        httpClientFactory: () => _MockHttpClient(
          _CapturedRequest(),
          (req) async {
            calledUris.add(req.uri.toString());
            if (calledUris.length == 1) {
              return _MockHttpClientResponse(
                429,
                '{"error":{"message":"Quota exceeded"}}',
              );
            }
            return _MockHttpClientResponse(
              200,
              _wrapGeminiEnvelope(_validGeminiPayload()),
            );
          },
        ),
      );

      expect(calledUris.length, 2);
      expect(calledUris[0], contains('gemini-2.5-flash:generateContent'));
      expect(calledUris[1], contains('gemini-2.5-flash-lite:generateContent'));
      expect(result.metrics?['provider'], 'gemini');
      expect(result.metrics?['model'], 'gemini-2.5-flash-lite');
      expect(result.metrics?['used_fallback'], isTrue);
      expect(
        result.metrics?['attempted_models'],
        ['gemini-2.5-flash', 'gemini-2.5-flash-lite'],
      );
    });

    test('Fallback 2a: Model 1 gagal HTTP 503 -> pindah ke Model 2 dan sukses', () async {
      final calledUris = <String>[];

      final result = await GeminiFaceAnalysisService.analyzeFaceBytes(
        dummyJpeg,
        analysisId: 'anl_fb_503',
        httpClientFactory: () => _MockHttpClient(
          _CapturedRequest(),
          (req) async {
            calledUris.add(req.uri.toString());
            if (calledUris.length == 1) {
              return _MockHttpClientResponse(503, '{"error":{"message":"Overloaded"}}');
            }
            return _MockHttpClientResponse(
              200,
              _wrapGeminiEnvelope(_validGeminiPayload(skinToneLabel: 'Light', personalColorSeason: 'Spring')),
            );
          },
        ),
      );

      expect(calledUris.length, 2);
      expect(result.skinTone, 'Light');
      expect(result.personalColor, 'Spring');
      expect(result.metrics?['model'], 'gemini-2.5-flash-lite');
      expect(result.metrics?['used_fallback'], isTrue);
      expect(
        result.metrics?['attempted_models'],
        ['gemini-2.5-flash', 'gemini-2.5-flash-lite'],
      );
    });

    test('Fallback 2b: Model 1 timeout -> pindah ke Model 2 dan sukses', () async {
      final calledUris = <String>[];

      final result = await GeminiFaceAnalysisService.analyzeFaceBytes(
        dummyJpeg,
        analysisId: 'anl_fb_timeout',
        requestTimeout: const Duration(seconds: 2),
        perModelTimeout: const Duration(milliseconds: 60),
        httpClientFactory: () => _MockHttpClient(
          _CapturedRequest(),
          (req) async {
            calledUris.add(req.uri.toString());
            if (calledUris.length == 1) {
              await Future<void>.delayed(const Duration(milliseconds: 200));
              return _MockHttpClientResponse(200, '{}');
            }
            return _MockHttpClientResponse(
              200,
              _wrapGeminiEnvelope(_validGeminiPayload()),
            );
          },
        ),
      );

      expect(calledUris.length, 2);
      expect(calledUris[0], contains('gemini-2.5-flash:generateContent'));
      expect(calledUris[1], contains('gemini-2.5-flash-lite:generateContent'));
      expect(result.metrics?['model'], 'gemini-2.5-flash-lite');
      expect(result.metrics?['used_fallback'], isTrue);
      expect(
        result.metrics?['attempted_models'],
        ['gemini-2.5-flash', 'gemini-2.5-flash-lite'],
      );
    });

    test('Fallback 2c: Model 1 JSON rusak -> pindah ke Model 2 dan sukses', () async {
      final calledUris = <String>[];

      final result = await GeminiFaceAnalysisService.analyzeFaceBytes(
        dummyJpeg,
        analysisId: 'anl_fb_bad_json',
        httpClientFactory: () => _MockHttpClient(
          _CapturedRequest(),
          (req) async {
            calledUris.add(req.uri.toString());
            if (calledUris.length == 1) {
              return _MockHttpClientResponse(200, 'BROKEN_JSON');
            }
            return _MockHttpClientResponse(
              200,
              _wrapGeminiEnvelope(_validGeminiPayload()),
            );
          },
        ),
      );

      expect(calledUris.length, 2);
      expect(result.metrics?['model'], 'gemini-2.5-flash-lite');
      expect(result.metrics?['used_fallback'], isTrue);
      expect(
        result.metrics?['attempted_models'],
        ['gemini-2.5-flash', 'gemini-2.5-flash-lite'],
      );
    });

    test('Fallback 3: Model 1 gagal HTTP 401/403 (auth_error) -> TIDAK memanggil Model 2', () async {
      for (final statusCode in [401, 403]) {
        final calledUris = <String>[];

        await expectLater(
          () => GeminiFaceAnalysisService.analyzeFaceBytes(
            dummyJpeg,
            httpClientFactory: () => _MockHttpClient(
              _CapturedRequest(),
              (req) async {
                calledUris.add(req.uri.toString());
                return _MockHttpClientResponse(
                  statusCode,
                  '{"error":{"message":"API key invalid"}}',
                );
              },
            ),
          ),
          throwsA(
            isA<AiAnalysisException>()
                .having((e) => e.errorCode, 'errorCode', 'auth_error')
                .having((e) => e.statusCode, 'statusCode', statusCode),
          ),
        );

        expect(calledUris.length, 1);
        expect(calledUris.first, contains('gemini-2.5-flash:generateContent'));
      }
    });

    test('Fallback 4: Model 1 mengembalikan no_face / multi_face -> TIDAK memanggil Model 2', () async {
      for (final rejectCase in [('no_face', 0), ('multi_face', 2)]) {
        final calledUris = <String>[];
        final payload = _validGeminiPayload(
          faceCount: rejectCase.$2,
          isUsable: false,
          rejectReason: rejectCase.$1,
          qualityWarnings: ['Validasi wajah gagal: ${rejectCase.$1}'],
        );

        await expectLater(
          () => GeminiFaceAnalysisService.analyzeFaceBytes(
            dummyJpeg,
            httpClientFactory: () => _MockHttpClient(
              _CapturedRequest(),
              (req) async {
                calledUris.add(req.uri.toString());
                return _MockHttpClientResponse(200, _wrapGeminiEnvelope(payload));
              },
            ),
          ),
          throwsA(
            isA<AiAnalysisException>()
                .having((e) => e.errorCode, 'errorCode', rejectCase.$1),
          ),
        );

        expect(calledUris.length, 1);
        expect(calledUris.first, contains('gemini-2.5-flash:generateContent'));
      }
    });

    test('Fallback 5: Semua model dalam modelPriorityList gagal -> lempar AiAnalysisException setelah mencoba semua model', () async {
      GeminiConfig.setTestOverrides(
        apiKey: 'test-secret-gemini-key-12345',
        model: 'gemini-2.5-flash',
        fallbackModels: 'gemini-2.5-flash-lite,gemini-2.0-flash',
      );
      final calledUris = <String>[];

      await expectLater(
        () => GeminiFaceAnalysisService.analyzeFaceBytes(
          dummyJpeg,
          httpClientFactory: () => _MockHttpClient(
            _CapturedRequest(),
            (req) async {
              calledUris.add(req.uri.toString());
              if (calledUris.length == 1) {
                return _MockHttpClientResponse(429, '{"error":"Rate limited"}');
              }
              if (calledUris.length == 2) {
                return _MockHttpClientResponse(404, '{"error":"Model not found"}');
              }
              return _MockHttpClientResponse(503, '{"error":"Service unavailable"}');
            },
          ),
        ),
        throwsA(
          isA<AiAnalysisException>()
              .having((e) => e.errorCode, 'errorCode', 'service_unavailable')
              .having((e) => e.statusCode, 'statusCode', 503),
        ),
      );

      expect(calledUris.length, 3);
      expect(calledUris[0], contains('gemini-2.5-flash:generateContent'));
      expect(calledUris[1], contains('gemini-2.5-flash-lite:generateContent'));
      expect(calledUris[2], contains('gemini-2.0-flash:generateContent'));
    });
  });
}
