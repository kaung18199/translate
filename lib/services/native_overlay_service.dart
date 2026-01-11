import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'backend_service.dart';

class NativeOverlayService {
  static const platform = MethodChannel('mtrans.overlay/native');

  // Request screenshot permission
  static Future<void> requestScreenshotPermission() async {
    try {
      await platform.invokeMethod('requestScreenshotPermission');
      debugPrint('✅ Screenshot permission requested');
    } catch (e) {
      debugPrint('❌ Error requesting screenshot permission: $e');
    }
  }

  // Capture screen
  static Future<void> captureScreen() async {
    try {
      await platform.invokeMethod('captureScreen');
      debugPrint('✅ Screen capture initiated');
    } catch (e) {
      debugPrint('❌ Error capturing screen: $e');
    }
  }

  // Check if overlay permission is granted
  static Future<bool> checkPermission() async {
    try {
      final bool result = await platform.invokeMethod('checkOverlayPermission');
      return result;
    } catch (e) {
      debugPrint('Error checking permission: $e');
      return false;
    }
  }

  // Request overlay permission
  static Future<void> requestPermission() async {
    try {
      await platform.invokeMethod('requestOverlayPermission');
    } catch (e) {
      debugPrint('Error requesting permission: $e');
    }
  }

  // Start overlay service (show floating button)
  static Future<void> startService() async {
    try {
      await platform.invokeMethod('startOverlayService');
      debugPrint('✅ Overlay service started');
    } catch (e) {
      debugPrint('❌ Error starting service: $e');
    }
  }

  // ✅ NEW: Hide loading spinner on floating button
  static Future<void> hideLoadingSpinner() async {
    try {
      await platform.invokeMethod('hideLoadingSpinner');
      debugPrint('✅ Command sent: hide loading spinner');
    } catch (e) {
      debugPrint('❌ Error hiding spinner: $e');
    }
  }

  // Stop overlay service
  static Future<void> stopService() async {
    try {
      await platform.invokeMethod('stopOverlayService');
      debugPrint('✅ Overlay service stopped');
    } catch (e) {
      debugPrint('❌ Error stopping service: $e');
    }
  }

  // Update overlay with backend response (text + positions + screenshot)
  static Future<void> updateOverlay(
    List<RecognizedText> texts,
    String screenshotPath,
  ) async {
    try {
      // Convert to JSON
      final textsJson = jsonEncode(
        texts.map((text) => text.toJson()).toList(),
      );

      await platform.invokeMethod('updateOverlay', {
        'recognizedTexts': textsJson,
        'screenshotPath': screenshotPath,
      });

      debugPrint('✅ Overlay updated with ${texts.length} texts + screenshot');
    } catch (e) {
      debugPrint('❌ Error updating overlay: $e');
    }
  }
}
