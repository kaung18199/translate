import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/backend_service.dart';
import '../services/native_overlay_service.dart';
import '../models/translation_state.dart';

// Provider
final translationProvider =
    StateNotifierProvider<TranslationNotifier, TranslationState>(
  (ref) => TranslationNotifier(),
);

class TranslationNotifier extends StateNotifier<TranslationState> {
  final BackendService _backendService = BackendService();

  TranslationNotifier() : super(const TranslationState());

  Future<void> startService() async {
    // Request overlay permission
    final hasPermission = await NativeOverlayService.checkPermission();

    if (!hasPermission) {
      await NativeOverlayService.requestPermission();
      await Future.delayed(const Duration(seconds: 2));

      final granted = await NativeOverlayService.checkPermission();
      if (!granted) {
        state = state.copyWith(
          error: 'Overlay permission လိုအပ်ပါတယ်',
        );
        return;
      }
    }

    // Request screenshot permission
    await NativeOverlayService.requestScreenshotPermission();
    await Future.delayed(const Duration(seconds: 2));

    // Start overlay service
    await NativeOverlayService.startService();

    state = state.copyWith(isServiceRunning: true);
    debugPrint('✅ Service started');
  }

  Future<void> stopService() async {
    await NativeOverlayService.stopService();

    state = state.copyWith(
      isServiceRunning: false,
      sourceText: '',
      translatedText: '',
    );
    debugPrint('⏹️ Service stopped');
  }

  // Screenshot ယူပြီး backend ပို့မယ် (ခုတော့ demo data သုံးမယ်)
  Future<void> processScreenshot(String screenshotPath) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      debugPrint('📤 Processing screenshot: $screenshotPath');

      final startTime = DateTime.now();

      // Backend ပို့မယ်
      final response = await _backendService.sendScreenshot(screenshotPath);

      final endTime = DateTime.now();
      final duration = endTime.difference(startTime);
      debugPrint('⏱️ Backend response time: ${duration.inMilliseconds}ms');

      if (response != null) {
        debugPrint('✅ Received ${response.length} texts from backend');

        // ✅ FIRST: Hide loading spinner on floating button
        await NativeOverlayService.hideLoadingSpinner();
        debugPrint('✅ Loading spinner hidden');

        // ✅ THEN: Show overlay with results
        await NativeOverlayService.updateOverlay(response, screenshotPath);

        state = state.copyWith(
          isLoading: false,
          sourceText: response.map((e) => 'success').join('\n'),
        );
      } else {
        // ✅ Error case - also hide spinner
        await NativeOverlayService.hideLoadingSpinner();

        state = state.copyWith(
          isLoading: false,
          error: 'Backend က response မရပါ',
        );
      }
    } catch (e) {
      // ✅ Exception case - also hide spinner
      await NativeOverlayService.hideLoadingSpinner();

      state = state.copyWith(
        isLoading: false,
        error: 'Backend Error: $e',
      );
      debugPrint('❌ Backend Error: $e');
    }
  }

  @override
  void dispose() {
    _backendService.dispose();
    super.dispose();
  }
}

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  // Event channel for screenshot events
  static const EventChannel ocrEventChannel =
      EventChannel('mtrans.overlay/ocr_events');

  @override
  void initState() {
    super.initState();
    _lockOrientation();
    _setupScreenshotListener(); // Start listening immediately
  }

  // Horizontal orientation ပိတ်မယ်
  void _lockOrientation() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }

  void _setupScreenshotListener() {
    debugPrint('🎧 Setting up screenshot listener...');

    // Listen immediately when app starts
    ocrEventChannel.receiveBroadcastStream().listen(
      (event) async {
        debugPrint('📨 Event received: $event');

        if (event is Map) {
          final type = event['type'];

          if (type == 'screenshot_permission_granted') {
            debugPrint('✅ Screenshot permission granted');
          } else if (type == 'screenshot_ready') {
            final path = event['path'] as String?;
            if (path != null) {
              debugPrint('📸 Screenshot ready: $path');
              // Screenshot ကို backend ပို့မယ်
              final notifier = ref.read(translationProvider.notifier);
              await notifier.processScreenshot(path);
            }
          } else if (type == 'service_stopped') {
            debugPrint('🛑 Services stopped by user (close zone)');
            // Update app state - service stopped
            final notifier = ref.read(translationProvider.notifier);
            await notifier.stopService();
          }
        }
      },
      onError: (error) {
        debugPrint('❌ EventChannel error: $error');
      },
      onDone: () {
        debugPrint('⚠️ EventChannel closed');
      },
    );

    debugPrint('✅ Screenshot listener setup complete');
  }

  @override
  void dispose() {
    // Restore orientation
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(translationProvider);
    final notifier = ref.read(translationProvider.notifier);

    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Text(
                'မင်္ဂလာပါ',
                style: GoogleFonts.notoSansMyanmar(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'MTrans - Screenshot Translation',
                style: GoogleFonts.notoSansMyanmar(
                  fontSize: 16,
                  color: Colors.grey[600],
                ),
              ),

              const SizedBox(height: 32),

              // Status
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: state.isServiceRunning
                        ? [Colors.green.shade400, Colors.green.shade600]
                        : [Colors.grey.shade300, Colors.grey.shade400],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Icon(
                      state.isServiceRunning
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      color: Colors.white,
                      size: 32,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        state.isServiceRunning
                            ? 'Overlay အဆင်သင့်'
                            : 'ရပ်နားနေသည်',
                        style: GoogleFonts.notoSansMyanmar(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Instructions
              Text(
                'အသုံးပြုနည်း:',
                style: GoogleFonts.notoSansMyanmar(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              _buildStep('1', 'Start နှိပ်ပါ'),
              _buildStep('2', 'Home → 🔵 Floating Button ပေါ်မယ်'),
              _buildStep('3', 'Button နှိပ်ပါ → Screenshot ယူမယ်'),
              _buildStep('4', 'Backend ပို့ → Text + Position ပြန်ရမယ်'),
              _buildStep('5', 'Gray Overlay မှာ text တွေ ပေါ်မယ်'),
              _buildStep(
                  '6', 'Button ကို ဆွဲချ → Close zone မှာ ချရင် ပိတ်မယ်'),

              const SizedBox(height: 20),

              // Flow diagram
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '📋 Flow:',
                      style: GoogleFonts.notoSansMyanmar(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue.shade900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildFlowItem('Button Click'),
                    _buildFlowItem('→ Screenshot ယူမယ်'),
                    _buildFlowItem('→ Backend ပို့မယ် (OCR + Position)'),
                    _buildFlowItem('→ Response: Text[] + Position[]'),
                    _buildFlowItem('→ Overlay မှာ ပြမယ်'),
                  ],
                ),
              ),

              const Spacer(),

              // Loading indicator
              if (state.isLoading)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.orange),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Backend ကို ပို့နေသည်...',
                        style: GoogleFonts.notoSansMyanmar(
                          color: Colors.orange.shade900,
                        ),
                      ),
                    ],
                  ),
                ),

              // Error message
              if (state.error != null && !state.isLoading)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red),
                  ),
                  child: Text(
                    state.error!,
                    style: GoogleFonts.notoSansMyanmar(
                      color: Colors.red.shade900,
                    ),
                  ),
                ),

              // Start/Stop Button
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton(
                  onPressed: () {
                    if (state.isServiceRunning) {
                      notifier.stopService();
                    } else {
                      notifier.startService();
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        state.isServiceRunning ? Colors.red : Colors.green,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    state.isServiceRunning ? 'Stop Service' : 'Start Service',
                    style: GoogleFonts.notoSansMyanmar(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStep(String number, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: Colors.blue,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Center(
              child: Text(
                number,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.notoSansMyanmar(fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFlowItem(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 8, top: 4),
      child: Text(
        text,
        style: GoogleFonts.notoSansMyanmar(
          fontSize: 12,
          color: Colors.blue.shade700,
        ),
      ),
    );
  }
}
