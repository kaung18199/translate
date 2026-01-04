import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class RecognizedText {
  final String text;
  final int x;
  final int y;
  final int width;
  final int height;

  RecognizedText({
    required this.text,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  factory RecognizedText.fromJson(Map<String, dynamic> json) {
    return RecognizedText(
      text: json['text'] as String,
      x: json['x'] as int,
      y: json['y'] as int,
      width: json['width'] as int,
      height: json['height'] as int,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'text': text,
      'x': x,
      'y': y,
      'width': width,
      'height': height,
    };
  }
}

class BackendService {
  // TODO: သင့် backend URL ထည့်ပါ
  static const String baseUrl = 'https://your-backend-api.com';

  // Screenshot ပို့ပြီး OCR result ရမယ်
  Future<List<RecognizedText>?> sendScreenshot(String imagePath) async {
    try {
      debugPrint('📤 Sending screenshot to backend...');

      final file = File(imagePath);

      if (!await file.exists()) {
        debugPrint('❌ File not found: $imagePath');
        return null;
      }

      // Multipart request ဆောက်မယ်
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/api/ocr'),
      );

      // Screenshot file ထည့်မယ်
      request.files.add(
        await http.MultipartFile.fromPath(
          'image',
          imagePath,
        ),
      );

      // Headers
      request.headers.addAll({
        'Content-Type': 'multipart/form-data',
      });

      // Send request
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        debugPrint('✅ Backend response received');

        // Parse response
        final jsonData = json.decode(response.body);

        // Backend က array of {text, x, y, width, height} return လုပ်မယ်
        final List<dynamic> textsJson = jsonData['texts'] as List<dynamic>;

        final texts =
            textsJson.map((json) => RecognizedText.fromJson(json)).toList();

        debugPrint('✅ Parsed ${texts.length} recognized texts');
        return texts;
      } else {
        debugPrint('❌ Backend error: ${response.statusCode}');
        debugPrint('Response: ${response.body}');
        return null;
      }
    } catch (e) {
      debugPrint('❌ Error sending to backend: $e');

      // Simulate response for testing (ခုတော့ fake data return လုပ်မယ်)
      debugPrint('⚠️ Using fake data for testing');
      return _getFakeData();
    }
  }

  // Testing အတွက် fake data
  List<RecognizedText> _getFakeData() {
    return [
      RecognizedText(
        text: 'HELLO WORLD',
        x: 100,
        y: 200,
        width: 300,
        height: 50,
      ),
      RecognizedText(
        text: 'GOOD MORNING',
        x: 100,
        y: 300,
        width: 350,
        height: 50,
      ),
      RecognizedText(
        text: 'THANK YOU',
        x: 100,
        y: 400,
        width: 280,
        height: 50,
      ),
    ];
  }

  void dispose() {
    // Cleanup if needed
  }
}

/*
=============================================================================
BACKEND API SPECIFICATION (Myanmar)
=============================================================================

Endpoint: POST /api/ocr

Request:
- Content-Type: multipart/form-data
- Field: image (file)

Response (JSON):
{
  "success": true,
  "texts": [
    {
      "text": "HELLO WORLD",
      "x": 100,         // မူရင် screenshot မှာ text ရဲ့ x position
      "y": 200,         // y position
      "width": 300,     // text box ရဲ့ width
      "height": 50      // text box ရဲ့ height
    },
    {
      "text": "GOOD MORNING",
      "x": 100,
      "y": 300,
      "width": 350,
      "height": 50
    }
  ]
}

Error Response:
{
  "success": false,
  "error": "Error message"
}

=============================================================================
BACKEND တွင် လုပ်ရမည့်အရာများ:
=============================================================================

1. Screenshot image ကို ရယူမယ်
2. OCR library သုံးပြီး text တွေ ဖတ်မယ် (Google Vision API, Tesseract, etc.)
3. Text တစ်ခုချင်းစီရဲ့ position (x, y, width, height) ကို ရှာမယ်
4. JSON format နဲ့ return လုပ်မယ်

Example Python Backend (FastAPI):
```python
from fastapi import FastAPI, File, UploadFile
from google.cloud import vision
import io

app = FastAPI()

@app.post("/api/ocr")
async def ocr_image(image: UploadFile = File(...)):
    # Read image
    content = await image.read()
    
    # Google Vision API
    client = vision.ImageAnnotatorClient()
    image_obj = vision.Image(content=content)
    
    # Detect text with bounds
    response = client.text_detection(image=image_obj)
    texts = response.text_annotations
    
    results = []
    for text in texts[1:]:  # Skip first (full text)
        vertices = text.bounding_poly.vertices
        
        # Get position
        x = vertices[0].x
        y = vertices[0].y
        width = vertices[1].x - vertices[0].x
        height = vertices[2].y - vertices[0].y
        
        results.append({
            "text": text.description,
            "x": x,
            "y": y,
            "width": width,
            "height": height
        })
    
    return {"success": True, "texts": results}
```

=============================================================================
*/
