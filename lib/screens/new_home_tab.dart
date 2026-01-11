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
          error: 'Overlay permission required',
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

  Future<void> processScreenshot(String screenshotPath) async {
    state = state.copyWith(isLoading: true);

    try {
      debugPrint('📤 Processing screenshot: $screenshotPath');

      final response = await _backendService.sendScreenshot(screenshotPath);

      if (response != null) {
        debugPrint('✅ Received ${response.length} texts from backend');

        await NativeOverlayService.updateOverlay(response, screenshotPath);

        state = state.copyWith(
          isLoading: false,
          sourceText: response.map((e) => "success").join('\n'),
        );
      } else {
        state = state.copyWith(
          isLoading: false,
          error: 'No response from backend',
        );
      }
    } catch (e) {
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

class NewHomeTab extends ConsumerStatefulWidget {
  const NewHomeTab({super.key});

  @override
  ConsumerState<NewHomeTab> createState() => _NewHomeTabState();
}

class _NewHomeTabState extends ConsumerState<NewHomeTab> {
  // Event channel for screenshot events
  static const EventChannel ocrEventChannel =
      EventChannel('mtrans.overlay/ocr_events');

  // UI only - fake data for usage stats
  final int _todayUsage = 15;
  final int _limitCount = 50;

  @override
  void initState() {
    super.initState();
    _setupScreenshotListener();
  }

  void _setupScreenshotListener() {
    debugPrint('🎧 Setting up screenshot listener...');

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
              final notifier = ref.read(translationProvider.notifier);
              await notifier.processScreenshot(path);
            }
          } else if (type == 'service_stopped') {
            debugPrint('🛑 Services stopped by user (close zone)');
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
  Widget build(BuildContext context) {
    final state = ref.watch(translationProvider);
    final notifier = ref.read(translationProvider.notifier);
    final usagePercentage = (_todayUsage / _limitCount).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Text(
                'MTrans',
                style: GoogleFonts.poppins(
                  fontSize: 32,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Screenshot Translation Service',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: Colors.white.withOpacity(0.5),
                  letterSpacing: 0.2,
                ),
              ),

              const SizedBox(height: 48),

              // Big Start/Stop Button - CONNECTED TO REAL SERVICE
              Center(
                child: GestureDetector(
                  onTap: () {
                    if (state.isServiceRunning) {
                      notifier.stopService();
                    } else {
                      notifier.startService();
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: state.isServiceRunning
                          ? Colors.white
                          : Colors.white.withOpacity(0.1),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.2),
                        width: 2,
                      ),
                      boxShadow: state.isServiceRunning
                          ? [
                              BoxShadow(
                                color: Colors.white.withOpacity(0.2),
                                blurRadius: 30,
                                spreadRadius: 5,
                              ),
                            ]
                          : [],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          state.isServiceRunning
                              ? Icons.stop_rounded
                              : Icons.play_arrow_rounded,
                          size: 64,
                          color: state.isServiceRunning
                              ? Colors.black
                              : Colors.white,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          state.isServiceRunning ? 'STOP' : 'START',
                          style: GoogleFonts.poppins(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: state.isServiceRunning
                                ? Colors.black
                                : Colors.white,
                            letterSpacing: 2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 32),

              // Status text
              Center(
                child: Text(
                  state.isServiceRunning
                      ? 'Service is Running'
                      : 'Tap to Start Service',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withOpacity(0.6),
                    letterSpacing: 0.2,
                  ),
                ),
              ),

              // Loading indicator
              if (state.isLoading)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Center(
                    child: Column(
                      children: [
                        const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Processing screenshot...',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                            color: Colors.white.withOpacity(0.6),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Error message
              if (state.error != null && !state.isLoading)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.red.withOpacity(0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.error_outline,
                          color: Colors.red.shade400,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            state.error!,
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                              color: Colors.red.shade400,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              const SizedBox(height: 56),

              // Usage Stats Section (UI only)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.1),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Section title
                    Row(
                      children: [
                        Icon(
                          Icons.analytics_outlined,
                          color: Colors.white.withOpacity(0.7),
                          size: 24,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Usage Statistics',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // Today's usage
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Today\'s Usage',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Colors.white.withOpacity(0.7),
                          ),
                        ),
                        Text(
                          '$_todayUsage / $_limitCount',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // Progress bar
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: usagePercentage,
                        minHeight: 8,
                        backgroundColor: Colors.white.withOpacity(0.1),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          usagePercentage > 0.8
                              ? Colors.red.shade400
                              : usagePercentage > 0.5
                                  ? Colors.orange.shade400
                                  : Colors.green.shade400,
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Stats grid
                    Row(
                      children: [
                        Expanded(
                          child: _buildStatCard(
                            label: 'Remaining',
                            value: '${_limitCount - _todayUsage}',
                            icon: Icons.timer_outlined,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildStatCard(
                            label: 'Total Limit',
                            value: '$_limitCount',
                            icon: Icons.bar_chart_outlined,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Quick actions
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.1),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Quick Actions',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildQuickAction(
                      icon: Icons.history,
                      title: 'Translation History',
                      subtitle: 'View past translations',
                      onTap: () {},
                    ),
                    const SizedBox(height: 12),
                    _buildQuickAction(
                      icon: Icons.upgrade,
                      title: 'Upgrade Plan',
                      subtitle: 'Get unlimited translations',
                      onTap: () {},
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Instructions card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.03),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.08),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.lightbulb_outline,
                          color: Colors.white.withOpacity(0.6),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'How to use',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withOpacity(0.8),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '1. Tap START to activate the service\n'
                      '2. A floating button will appear\n'
                      '3. Tap it to capture and translate\n'
                      '4. Drag to bottom to close service',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: Colors.white.withOpacity(0.5),
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withOpacity(0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: Colors.white.withOpacity(0.5),
            size: 20,
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 24,
              fontWeight: FontWeight.w600,
              color: Colors.white,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w400,
              color: Colors.white.withOpacity(0.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickAction({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.02),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Colors.white.withOpacity(0.05),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: Colors.white.withOpacity(0.5),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: Colors.white.withOpacity(0.3),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
