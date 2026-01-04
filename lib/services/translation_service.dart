import 'package:flutter/foundation.dart';
import 'package:mtrans_overlay/services/ocr_service.dart';

class TranslationService {
  final OCRService _ocrService = OCRService();

  // Extract text using OCR
  Future<String> extractTextFromScreen(Uint8List? imageBytes) async {
    if (imageBytes == null) {
      debugPrint('❌ No image bytes provided');
      return 'Error: Screenshot ယူ၍ မရပါ';
    }

    debugPrint('🔍 Extracting text from screen...');
    final text = await _ocrService.extractTextFromImage(imageBytes);

    if (text.isEmpty) {
      return 'စာသား မတွေ့ပါ။ Screen မှာ စာသား ရှိကြောင်း သိရှိပါစေ။';
    }

    return text;
  }

  // Simulate Translation API call
  Future<String> translateText(String text) async {
    debugPrint('📤 Translating: $text');
    await Future.delayed(const Duration(seconds: 2));

    // Simulate translation
    final translations = {
      'WHAT IS MY NAME?': 'ကျွန်တော့်နာမည် ဘာလဲ?',
      'HELLO': 'မင်္ဂလာပါ',
      'THANK YOU': 'ကျေးဇူးတင်ပါတယ်',
      'GOOD MORNING': 'မင်္ဂလာနံနက်ခင်းပါ',
      'HOW ARE YOU': 'နေကောင်းလား',
    };

    // Check if exact match exists
    final upperText = text.toUpperCase();
    if (translations.containsKey(upperText)) {
      return translations[upperText]!;
    }

    // Otherwise return a default message
    return 'ဘာသာပြန်ရန် Backend API လိုအပ်ပါသည်။\n\nမူရင်း: $text';
  }

  void dispose() {
    _ocrService.dispose();
  }
}
