import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:path_provider/path_provider.dart';

class OCRService {
  final TextRecognizer _textRecognizer = TextRecognizer();

  // Extract text from file path
  Future<String> extractTextFromFile(String filePath) async {
    try {
      debugPrint('🔍 Starting OCR from file: $filePath');

      final file = File(filePath);
      if (!await file.exists()) {
        return 'Error: File not found';
      }

      // Process image with ML Kit
      final inputImage = InputImage.fromFile(file);
      final RecognizedText recognizedText =
          await _textRecognizer.processImage(inputImage);

      // Extract all text
      String extractedText = '';
      for (TextBlock block in recognizedText.blocks) {
        for (TextLine line in block.lines) {
          extractedText += '${line.text}\n';
        }
      }

      debugPrint(
          '✅ OCR Complete: Found ${recognizedText.blocks.length} text blocks');
      debugPrint('📝 Extracted Text:\n$extractedText');

      return extractedText.trim();
    } catch (e) {
      debugPrint('❌ OCR Error: $e');
      return 'Error: OCR မအောင်မြင်ပါ - $e';
    }
  }

  // Extract text from image bytes
  Future<String> extractTextFromImage(Uint8List imageBytes) async {
    try {
      debugPrint('🔍 Starting OCR...');

      // Save image to temporary file
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/temp_screenshot.png');
      await file.writeAsBytes(imageBytes);

      // Process image with ML Kit
      final inputImage = InputImage.fromFile(file);
      final RecognizedText recognizedText =
          await _textRecognizer.processImage(inputImage);

      // Extract all text
      String extractedText = '';
      for (TextBlock block in recognizedText.blocks) {
        for (TextLine line in block.lines) {
          extractedText += '${line.text}\n';
        }
      }

      // Clean up
      await file.delete();

      debugPrint(
          '✅ OCR Complete: Found ${recognizedText.blocks.length} text blocks');
      debugPrint('📝 Extracted Text:\n$extractedText');

      return extractedText.trim();
    } catch (e) {
      debugPrint('❌ OCR Error: $e');
      return 'Error: OCR မအောင်မြင်ပါ - $e';
    }
  }

  // Capture screenshot of current screen
  Future<Uint8List?> captureScreen(GlobalKey key) async {
    try {
      debugPrint('📸 Capturing screen...');

      RenderRepaintBoundary? boundary =
          key.currentContext?.findRenderObject() as RenderRepaintBoundary?;

      if (boundary == null) {
        debugPrint('❌ Boundary is null');
        return null;
      }

      ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);

      if (byteData == null) {
        debugPrint('❌ ByteData is null');
        return null;
      }

      Uint8List pngBytes = byteData.buffer.asUint8List();
      debugPrint('✅ Screenshot captured: ${pngBytes.length} bytes');

      return pngBytes;
    } catch (e) {
      debugPrint('❌ Screenshot Error: $e');
      return null;
    }
  }

  // Dispose resources
  void dispose() {
    _textRecognizer.close();
  }
}
