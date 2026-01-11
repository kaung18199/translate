import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class RecognizedText {
  final String text; // NEW: Myanmar translated text (primary)
  final String original; // Original English/Korean/Japanese text
  final String? translated; // Same as text (for backward compatibility)
  final int x;
  final int y;
  final int width;
  final int height;
  final double confidence;
  final int? lineCount;
  final String? language; // NEW: Detected language
  final String? bubbleType; // NEW: Type of text bubble
  final int? readingOrder; // NEW: Reading sequence

  RecognizedText({
    required this.text,
    required this.original,
    this.translated,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.confidence,
    this.lineCount,
    this.language,
    this.bubbleType,
    this.readingOrder,
  });

  factory RecognizedText.fromJson(Map<String, dynamic> json) {
    // Gemini API returns: text (Myanmar), original (source text)
    final translatedText =
        json['text'] as String? ?? json['translated'] as String? ?? '';
    final originalText =
        json['original'] as String? ?? json['text'] as String? ?? '';

    return RecognizedText(
      text: translatedText, // Myanmar translation
      original: originalText, // Original text
      translated: translatedText, // For backward compatibility
      x: (json['x'] as num?)?.toInt() ?? 0,
      y: (json['y'] as num?)?.toInt() ?? 0,
      width: (json['width'] as num?)?.toInt() ?? 0,
      height: (json['height'] as num?)?.toInt() ?? 0,
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
      lineCount: json['lineCount'] as int?,
      language: json['language'] as String?,
      bubbleType: json['bubbleType'] as String?,
      readingOrder: json['readingOrder'] as int?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'text': text,
      'original': original,
      'translated': translated,
      'x': x,
      'y': y,
      'width': width,
      'height': height,
      'confidence': confidence,
      'lineCount': lineCount,
      'language': language,
      'bubbleType': bubbleType,
      'readingOrder': readingOrder,
    };
  }
}

// Add this NEW class around line 75, right after RecognizedText class
class ImageDimensions {
  final int width;
  final int height;

  ImageDimensions({required this.width, required this.height});

  factory ImageDimensions.fromJson(Map<String, dynamic> json) {
    return ImageDimensions(
      width: (json['width'] as num?)?.toInt() ?? 0,
      height: (json['height'] as num?)?.toInt() ?? 0,
    );
  }
}

// Add this NEW class around line 90
class OcrResponse {
  final List<RecognizedText> texts;
  final ImageDimensions? processedDimensions;

  OcrResponse({
    required this.texts,
    this.processedDimensions,
  });

  factory OcrResponse.fromJson(Map<String, dynamic> json) {
    final textsJson = json['texts'] as List<dynamic>;
    final texts =
        textsJson.map((json) => RecognizedText.fromJson(json)).toList();

    ImageDimensions? processed;

    if (json.containsKey('meta') && json['meta'] != null) {
      final meta = json['meta'];
      if (meta['imageDimensions'] != null &&
          meta['imageDimensions']['processed'] != null) {
        processed =
            ImageDimensions.fromJson(meta['imageDimensions']['processed']);
      }
    }

    return OcrResponse(
      texts: texts,
      processedDimensions: processed,
    );
  }
}

class BackendService {
  // ✅ UPDATE THIS: Find your Mac IP with: ipconfig getifaddr en0
  // Example: 'http://192.168.1.123:8000'
  static const String baseUrl = 'http://192.168.1.14:8000';

  static const Duration uploadTimeout = Duration(seconds: 60);

  // ✅ Set to false to use real backend
  static const bool USE_FAKE_DATA = false;

  Future<List<RecognizedText>?> sendScreenshot(String imagePath) async {
    // Testing mode (optional)
    if (USE_FAKE_DATA) {
      debugPrint('⚠️ TESTING MODE: Using fake data');
      return await _getFakeData();
    }

    try {
      debugPrint('📤 Sending screenshot to Gemini backend...');
      final startTime = DateTime.now();

      final file = File(imagePath);

      if (!await file.exists()) {
        debugPrint('❌ File not found: $imagePath');
        return null;
      }

      final fileSize = await file.length();
      final fileSizeMB = fileSize / (1024 * 1024);
      debugPrint('📊 File size: ${fileSizeMB.toStringAsFixed(2)} MB');

      // Multipart request
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/api/manga-ocr'), // ✅ FIXED: Correct endpoint
      );

      request.files.add(
        await http.MultipartFile.fromPath(
          'image',
          imagePath,
        ),
      );

      request.headers.addAll({
        'Content-Type': 'multipart/form-data',
        'Accept': 'application/json',
      });

      debugPrint('📡 Uploading to: $baseUrl/api/manga-ocr');

      final streamedResponse = await request.send().timeout(
        uploadTimeout,
        onTimeout: () {
          debugPrint('⏱️ Upload timeout!');
          throw TimeoutException('Upload took too long');
        },
      );

      final uploadTime = DateTime.now().difference(startTime);
      debugPrint('⏱️ Upload time: ${uploadTime.inMilliseconds}ms');

      final response = await http.Response.fromStream(streamedResponse);

      debugPrint('📥 Response status: ${response.statusCode}');
      debugPrint(
          '📥 Response body preview: ${response.body.substring(0, response.body.length > 200 ? 200 : response.body.length)}...');

      if (response.statusCode == 200) {
        final parseStart = DateTime.now();
        debugPrint('✅ Backend response received');

        // Parse JSON response
        final jsonData = json.decode(response.body);

        if (jsonData is! Map<String, dynamic>) {
          debugPrint('❌ Invalid response format - not a JSON object');
          return null;
        }

        // Check if request was successful
        if (jsonData['success'] == false) {
          debugPrint('❌ Backend error: ${jsonData['error']}');
          return null;
        }

        if (!jsonData.containsKey('texts')) {
          debugPrint('❌ Response missing "texts" field');
          return null;
        }

        final List<dynamic> textsJson = jsonData['texts'] as List<dynamic>;

        if (textsJson.isEmpty) {
          debugPrint('⚠️ No text detected in image');
          return [];
        }

        final texts =
            textsJson.map((json) => RecognizedText.fromJson(json)).toList();

        final parseTime = DateTime.now().difference(parseStart);
        debugPrint('⏱️ Parse time: ${parseTime.inMilliseconds}ms');

        final totalTime = DateTime.now().difference(startTime);
        debugPrint('✅ Total time: ${totalTime.inMilliseconds}ms');
        debugPrint('✅ Parsed ${texts.length} text bubbles');

        // Log meta information
        if (jsonData.containsKey('meta')) {
          final meta = jsonData['meta'];
          debugPrint(
              '📊 Meta: Engine=${meta['translationEngine']}, Languages=${meta['languages']}');
        }

        // Log each text for debugging
        for (var i = 0; i < texts.length; i++) {
          debugPrint(
              '  [$i] "${texts[i].original}" → "${texts[i].text}" @ (${texts[i].x}, ${texts[i].y}) [${texts[i].language}]');
        }

        return texts;
      } else {
        debugPrint('❌ Backend error: ${response.statusCode}');
        debugPrint('Response: ${response.body}');
        return null;
      }
    } on TimeoutException catch (e) {
      debugPrint('❌ Timeout: $e');
      debugPrint(
          '⚠️ Backend took too long to respond. Try with a smaller image.');
      return null;
    } on FormatException catch (e) {
      debugPrint('❌ JSON Parse Error: $e');
      debugPrint('⚠️ Server returned invalid JSON');
      return null;
    } on SocketException catch (e) {
      debugPrint('❌ Network Error: $e');
      debugPrint('⚠️ Cannot connect to server at $baseUrl');
      debugPrint('💡 Make sure:');
      debugPrint('   1. Backend server is running (npm start)');
      debugPrint('   2. Your Mac IP is correct in baseUrl');
      debugPrint('   3. Both devices are on the same Wi-Fi network');
      return null;
    } catch (e) {
      debugPrint('❌ Unexpected Error: $e');
      return null;
    }
  }

  // Test connection to backend
  Future<bool> testConnection() async {
    try {
      debugPrint('🔍 Testing connection to $baseUrl...');
      final response = await http
          .get(
            Uri.parse('$baseUrl/health'),
          )
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        debugPrint('✅ Backend is online and healthy');
        final data = json.decode(response.body);
        debugPrint('📡 Services: ${data['services']}');
        return true;
      } else {
        debugPrint('❌ Backend returned error: ${response.statusCode}');
        return false;
      }
    } catch (e) {
      debugPrint('❌ Cannot connect to backend: $e');
      debugPrint('💡 Check if backend is running: npm start');
      return false;
    }
  }

  // Fake data for testing (optional)
  Future<List<RecognizedText>> _getFakeData() async {
    debugPrint('🎭 Generating fake OCR data...');
    await Future.delayed(const Duration(milliseconds: 1500));

    return [
      RecognizedText(
        text: 'မင်္ဂလာပါ ကမ္ဘာ',
        original: 'HELLO WORLD',
        translated: 'မင်္ဂလာပါ ကမ္ဘာ',
        x: 100,
        y: 200,
        width: 300,
        height: 50,
        confidence: 0.95,
        language: 'english',
        bubbleType: 'speech',
        readingOrder: 1,
      ),
      RecognizedText(
        text: 'မင်္ဂလာနံနက်ခင်းပါ',
        original: 'GOOD MORNING',
        translated: 'မင်္ဂလာနံနက်ခင်းပါ',
        x: 100,
        y: 300,
        width: 350,
        height: 50,
        confidence: 0.92,
        language: 'english',
        bubbleType: 'speech',
        readingOrder: 2,
      ),
      RecognizedText(
        text: 'ဒီနေ့ရာသီဥတု ဘယ်လိုလဲ?',
        original: 'What is the weather today?',
        translated: 'ဒီနေ့ရာသီဥတု ဘယ်လိုလဲ?',
        x: 100,
        y: 400,
        width: 400,
        height: 60,
        confidence: 0.88,
        language: 'english',
        bubbleType: 'speech',
        readingOrder: 3,
      ),
    ];
  }

  void dispose() {}
}

class TimeoutException implements Exception {
  final String message;
  TimeoutException(this.message);

  @override
  String toString() => message;
}
