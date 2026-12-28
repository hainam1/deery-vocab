import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' show Offset, Rect;

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/object_area.dart';
import '../utils/random_uuid.dart';
import 'supabase_service.dart';
import '../i18n/tr.dart';

typedef AccessTokenProvider = String? Function();
typedef SupabaseRestUrlProvider = String Function();

const int maxGeminiVocabularyWords = 15;

abstract interface class VisionScanClient {
  Future<GeminiVisionResult> analyzeImageBytes(
    Uint8List compressedImageBytes, {
    required String requestId,
    String? topic,
  });
}

String createScanRequestId() => createRandomUuidV4();

/// Sends an already-compressed local image to the authenticated Vision Edge
/// Function and converts its 0-1000 boxes into normalized coordinates.
class GeminiVisionService implements VisionScanClient {
  GeminiVisionService({
    http.Client? httpClient,
    AccessTokenProvider? accessTokenProvider,
    String? Function()? learningLanguageProvider,
    SupabaseRestUrlProvider? supabaseRestUrlProvider,
    Uri? endpoint,
  })  : _httpClient = httpClient ?? http.Client(),
        _learningLanguageProvider = learningLanguageProvider,
        _endpointOverride = endpoint,
        _supabaseRestUrlProvider = supabaseRestUrlProvider ??
            (() => Supabase.instance.client.rest.url),
        _accessTokenProvider = accessTokenProvider ??
            (() => SupabaseService.auth.currentSession?.accessToken);

  static const Duration requestTimeout = Duration(seconds: 90);

  final http.Client _httpClient;
  final Uri? _endpointOverride;
  final SupabaseRestUrlProvider _supabaseRestUrlProvider;
  final AccessTokenProvider _accessTokenProvider;

  /// Language the scanned words come back in; the server assumes English.
  final String? Function()? _learningLanguageProvider;

  Uri get _endpoint =>
      _endpointOverride ??
      Uri.parse('${_supabaseRestUrlProvider()}/').resolve(
        '../../functions/v1/gemini-vision-scan',
      );

  @override
  Future<GeminiVisionResult> analyzeImageBytes(
    Uint8List compressedImageBytes, {
    required String requestId,
    String? topic,
  }) {
    return analyzeBase64Image(
      base64Encode(compressedImageBytes),
      requestId: requestId,
      topic: topic,
    );
  }

  Future<GeminiVisionResult> analyzeBase64Image(
    String imageBase64, {
    String? requestId,
    String? topic,
  }) async {
    final accessToken = _accessTokenProvider()?.trim();
    if (accessToken == null || accessToken.isEmpty) {
      throw GeminiAuthenticationException(
        tr('Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại.'),
      );
    }

    late final http.Response response;
    try {
      response = await _httpClient
          .post(
            _endpoint,
            headers: {
              'Authorization': 'Bearer $accessToken',
              'Content-Type': 'application/json; charset=utf-8',
            },
            body: jsonEncode({
              'request_id': requestId ?? createScanRequestId(),
              'image_base64': imageBase64,
              if (_learningLanguageProvider?.call() case final language?)
                'learning_language': language,
              if (topic != null) 'scan_topic': topic,
            }),
          )
          .timeout(requestTimeout);
    } on TimeoutException {
      throw GeminiTimeoutException(tr('Quá thời gian chờ, thử lại'));
    } on http.ClientException catch (error) {
      throw GeminiApiException(
        0,
        tr('Đã có lỗi, thử lại'),
        error.toString(),
      );
    }

    return _parseResponse(response);
  }

  GeminiVisionResult _parseResponse(http.Response response) {
    final decodedBody = _decodeResponseBody(response);

    if (response.statusCode == 200) {
      late final GeminiVisionResult result;
      try {
        result = GeminiVisionResult.fromJson(decodedBody);
      } on Object catch (error) {
        throw GeminiInvalidResponseException(
          tr('Không nhận diện được, thử ảnh khác'),
          response.body,
          error,
        );
      }
      if (result.words.isEmpty) {
        throw GeminiRecognitionException(
          tr('Không nhận diện được, thử ảnh khác'),
          errorCode: 'empty_response',
        );
      }
      return result;
    }

    final errorCode = _readErrorCode(decodedBody);
    switch (response.statusCode) {
      case 401:
      case 403:
        throw GeminiAuthenticationException(
          tr('Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại.'),
          statusCode: response.statusCode,
          errorCode: errorCode,
        );
      case 413:
        throw GeminiImageTooLargeException(
          tr('Ảnh quá lớn, vui lòng chọn ảnh khác'),
          errorCode: errorCode,
        );
      case 422:
        throw GeminiRecognitionException(
          tr('Không nhận diện được, thử ảnh khác'),
          errorCode: errorCode,
        );
      case 429:
        throw GeminiQuotaException(
          errorCode == 'scan_daily_limit'
              ? tr('Bạn đã dùng hết lượt quét hôm nay. Mai quét tiếp nhé!')
              : tr('Hệ thống đang bận, thử lại sau'),
          errorCode: errorCode,
        );
      case 504:
        throw GeminiTimeoutException(
          tr('Quá thời gian chờ, thử lại'),
          errorCode: errorCode,
        );
      case 503:
        throw GeminiUnavailableException(
          tr('Dịch vụ Gemini đang tạm thời không khả dụng, vui lòng thử lại sau.'),
          errorCode: errorCode,
          upstreamStatus: decodedBody['upstream_status'] is int
              ? decodedBody['upstream_status'] as int
              : null,
          scanId: decodedBody['scan_id'] is String
              ? decodedBody['scan_id'] as String
              : null,
        );
      case 500:
      case 502:
        throw GeminiApiException(
          response.statusCode,
          tr('Đã có lỗi, thử lại'),
          response.body,
          errorCode: errorCode,
        );
      default:
        throw GeminiApiException(
          response.statusCode,
          tr('Đã có lỗi, thử lại'),
          response.body,
          errorCode: errorCode,
        );
    }
  }

  Map<String, dynamic> _decodeResponseBody(http.Response response) {
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      return decoded is Map<String, dynamic> ? decoded : const {};
    } on FormatException {
      return const {};
    }
  }

  String? _readErrorCode(Map<String, dynamic> body) {
    final error = body['error'];
    if (error is String) return error;
    if (error is Map<String, dynamic>) {
      return error['code']?.toString();
    }
    return null;
  }
}

class GeminiVisionResult {
  const GeminiVisionResult({
    required this.detectedVocabulary,
    this.sceneDetections = const [],
    this.imageLanguage = 'en',
    this.confidence = 0.0,
    this.scanId,
    this.serviceTier,
    this.modelUsed,
    this.rawResponseJson,
  });

  factory GeminiVisionResult.empty() => const GeminiVisionResult(
        detectedVocabulary: [],
        imageLanguage: 'unknown',
      );

  factory GeminiVisionResult.fromJson(Map<String, dynamic> json) {
    final rawWords = json['words'];
    if (rawWords is! List<dynamic>) {
      throw const FormatException('Response field "words" must be a list.');
    }

    final parsedWords = _parseDetectionList(rawWords);
    final rawSceneWords = json['scene_words'];
    final sceneDetections = rawSceneWords is List<dynamic>
        ? _parseDetectionList(rawSceneWords)
        : parsedWords;

    final selectedDetections = rankDetectionsByBoxArea(
      keepLargestDetectionPerWord(parsedWords),
    ).take(maxGeminiVocabularyWords);

    return GeminiVisionResult(
      detectedVocabulary: numberDetectionsSequentially(selectedDetections),
      sceneDetections: sceneDetections,
      scanId: json['scan_id'] is String ? json['scan_id'] as String : null,
      serviceTier: json['service_tier'] is String
          ? json['service_tier'] as String
          : null,
      modelUsed:
          json['model_used'] is String ? json['model_used'] as String : null,
      rawResponseJson: _copyJsonObject(json),
    );
  }

  final List<VocabDetection> detectedVocabulary;
  final List<VocabDetection> sceneDetections;
  final String imageLanguage;
  final double confidence;
  final String? scanId;
  final String? serviceTier;
  final String? modelUsed;

  /// Parsed Edge Function response before client-side ranking/normalization.
  final Map<String, dynamic>? rawResponseJson;

  List<VocabDetection> get words => detectedVocabulary;
  List<VocabDetection> get placementContext =>
      sceneDetections.isEmpty ? detectedVocabulary : sceneDetections;

  Map<String, dynamic> toJson() => {
        if (scanId != null) 'scan_id': scanId,
        if (serviceTier != null) 'service_tier': serviceTier,
        if (modelUsed != null) 'model_used': modelUsed,
        'words': detectedVocabulary.map((word) => word.toJson()).toList(),
        'scene_words': placementContext.map((word) => word.toJson()).toList(),
      };
}

Map<String, dynamic> _copyJsonObject(Map<String, dynamic> source) {
  return jsonDecode(jsonEncode(source)) as Map<String, dynamic>;
}

List<VocabDetection> _parseDetectionList(List<dynamic> rawWords) {
  return rawWords.asMap().entries.map((entry) {
    final rawWord = entry.value;
    if (rawWord is! Map<String, dynamic>) {
      throw const FormatException('Each word must be a JSON object.');
    }
    return VocabDetection.fromJson(
      rawWord,
      fallbackNumber: entry.key + 1,
    );
  }).toList(growable: false);
}

List<VocabDetection> keepLargestDetectionPerWord(
  Iterable<VocabDetection> detections,
) {
  final order = <String>[];
  final largestByWord = <String, VocabDetection>{};

  for (final detection in detections) {
    final normalizedWord = detection.word.trim().toLowerCase();
    final current = largestByWord[normalizedWord];
    if (current == null) {
      order.add(normalizedWord);
      largestByWord[normalizedWord] = detection;
      continue;
    }
    if (detection.w * detection.h > current.w * current.h) {
      largestByWord[normalizedWord] = detection;
    }
  }

  return List.unmodifiable(order.map((word) => largestByWord[word]!));
}

List<VocabDetection> rankDetectionsByBoxArea(
  Iterable<VocabDetection> detections,
) {
  final ranked = detections.toList(growable: false)
    ..sort((first, second) {
      final byArea = (first.w * first.h).compareTo(second.w * second.h);
      if (byArea != 0) return byArea;

      final byWord = first.word
          .trim()
          .toLowerCase()
          .compareTo(second.word.trim().toLowerCase());
      if (byWord != 0) return byWord;
      return first.word.compareTo(second.word);
    });
  return List.unmodifiable(ranked);
}

List<VocabDetection> numberDetectionsSequentially(
  Iterable<VocabDetection> detections,
) {
  var number = 0;
  return List.unmodifiable(
    detections.map((detection) => detection.withNumber(++number)),
  );
}

class VocabDetection {
  const VocabDetection({
    this.number = 1,
    required this.word,
    required this.phonetic,
    required this.meaning,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    this.partOfSpeech = '',
    this.topic,
    this.fullBox,
    this.point,
  });

  factory VocabDetection.fromJson(
    Map<String, dynamic> json, {
    int fallbackNumber = 1,
  }) {
    final rawBox = json['box'];
    if (rawBox is! Map<String, dynamic>) {
      throw const FormatException('Word field "box" must be an object.');
    }

    final word = json['word'];
    final phonetic = json['phonetic'];
    final meaning = json['meaning_vi'];
    final number = json['number'] ?? fallbackNumber;
    if (word is! String || phonetic is! String || meaning is! String) {
      throw const FormatException(
        'word, phonetic, and meaning_vi must be strings.',
      );
    }
    if (number is! int || number < 1) {
      throw const FormatException('number must be a positive integer.');
    }

    final x = _readCoordinate(rawBox, 'x');
    final y = _readCoordinate(rawBox, 'y');
    final width = _readCoordinate(rawBox, 'w');
    final height = _readCoordinate(rawBox, 'h');
    if (x + width > 1000 || y + height > 1000) {
      throw const FormatException(
        'Word box must stay within the 0-1000 image bounds.',
      );
    }

    final fullBox = readScanBox(json['full_box']);
    return VocabDetection(
      number: number,
      word: word,
      phonetic: phonetic,
      meaning: meaning,
      x: x / 1000.0,
      y: y / 1000.0,
      w: width / 1000.0,
      h: height / 1000.0,
      topic: json['topic'] is String ? json['topic'] as String : null,
      fullBox: fullBox,
      point: readScanPoint(json['point'], fullBox),
    );
  }

  final int number;
  final String word;
  final String phonetic;
  final String meaning;
  final String partOfSpeech;

  /// What the album sorts the word by; null from an older server.
  final String? topic;

  /// The middle of the object, 0-1. See [objectBox] for the whole of it.
  final double x;
  final double y;
  final double w;
  final double h;

  /// The whole object, 0-1; null from an older server.
  final Rect? fullBox;

  /// A spot on the object itself, 0-1; null when the scan gave none.
  final Offset? point;

  Rect get objectBox => fullBox ?? estimateObjectBox(Rect.fromLTWH(x, y, w, h));

  /// Where an arrow should end.
  Offset get arrowTarget => point ?? objectBox.center;

  String get meaningVi => meaning;
  String get numberedWord => '$number. $word';

  VocabDetection withNumber(int value) => VocabDetection(
        number: value,
        word: word,
        phonetic: phonetic,
        meaning: meaning,
        x: x,
        y: y,
        w: w,
        h: h,
        partOfSpeech: partOfSpeech,
        topic: topic,
        fullBox: fullBox,
        point: point,
      );

  Map<String, dynamic> toJson() => {
        'number': number,
        'word': word,
        'phonetic': phonetic,
        'meaning_vi': meaning,
        if (topic != null) 'topic': topic,
        'box': {
          'x': (x * 1000).round(),
          'y': (y * 1000).round(),
          'w': (w * 1000).round(),
          'h': (h * 1000).round(),
        },
        if (fullBox case final box?)
          'full_box': {
            'x': (box.left * 1000).round(),
            'y': (box.top * 1000).round(),
            'w': (box.width * 1000).round(),
            'h': (box.height * 1000).round(),
          },
        if (point case final point?)
          'point': {
            'x': (point.dx * 1000).round(),
            'y': (point.dy * 1000).round(),
          },
      };

  static int _readCoordinate(Map<String, dynamic> box, String key) {
    final value = box[key];
    if (value is! int || value < 0 || value > 1000) {
      throw FormatException('box.$key must be an integer from 0 to 1000.');
    }
    return value;
  }
}

abstract interface class GeminiVisionException implements Exception {
  String get message;
}

class GeminiAuthenticationException implements GeminiVisionException {
  const GeminiAuthenticationException(
    this.message, {
    this.statusCode,
    this.errorCode,
  });

  @override
  final String message;
  final int? statusCode;
  final String? errorCode;

  @override
  String toString() => 'GeminiAuthenticationException: $message';
}

class GeminiTimeoutException implements GeminiVisionException {
  const GeminiTimeoutException(this.message, {this.errorCode});

  @override
  final String message;
  final String? errorCode;

  @override
  String toString() => 'GeminiTimeoutException: $message';
}

class GeminiQuotaException implements GeminiVisionException {
  const GeminiQuotaException(this.message, {this.errorCode});

  @override
  final String message;
  final String? errorCode;

  @override
  String toString() => 'GeminiQuotaException: $message';
}

class GeminiUnavailableException implements GeminiVisionException {
  const GeminiUnavailableException(
    this.message, {
    this.errorCode,
    this.upstreamStatus,
    this.scanId,
  });

  @override
  final String message;
  final String? errorCode;
  final int? upstreamStatus;
  final String? scanId;

  @override
  String toString() {
    return 'GeminiUnavailableException['
        'code=$errorCode, upstreamStatus=$upstreamStatus, scanId=$scanId'
        ']: $message';
  }
}

class GeminiRecognitionException implements GeminiVisionException {
  const GeminiRecognitionException(this.message, {this.errorCode});

  @override
  final String message;
  final String? errorCode;

  @override
  String toString() => 'GeminiRecognitionException: $message';
}

class GeminiImageTooLargeException implements GeminiVisionException {
  const GeminiImageTooLargeException(this.message, {this.errorCode});

  @override
  final String message;
  final String? errorCode;

  @override
  String toString() => 'GeminiImageTooLargeException: $message';
}

class GeminiInvalidResponseException implements GeminiVisionException {
  const GeminiInvalidResponseException(
    this.message,
    this.rawBody,
    this.cause,
  );

  @override
  final String message;
  final String rawBody;
  final Object cause;

  @override
  String toString() => 'GeminiInvalidResponseException: $message';
}

class GeminiApiException implements GeminiVisionException {
  const GeminiApiException(
    this.statusCode,
    this.message,
    this.rawBody, {
    this.errorCode,
  });

  final int statusCode;
  @override
  final String message;
  final String rawBody;
  final String? errorCode;

  @override
  String toString() {
    final codeSuffix = errorCode == null ? '' : ', code=$errorCode';
    return 'GeminiApiException[$statusCode$codeSuffix]: $message';
  }
}
