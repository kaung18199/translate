class TranslationState {
  final bool isServiceRunning;
  final String sourceText;
  final String translatedText;
  final bool isLoading;
  final String? error;

  const TranslationState({
    this.isServiceRunning = false,
    this.sourceText = '',
    this.translatedText = '',
    this.isLoading = false,
    this.error,
  });

  TranslationState copyWith({
    bool? isServiceRunning,
    String? sourceText,
    String? translatedText,
    bool? isLoading,
    String? error,
  }) {
    return TranslationState(
      isServiceRunning: isServiceRunning ?? this.isServiceRunning,
      sourceText: sourceText ?? this.sourceText,
      translatedText: translatedText ?? this.translatedText,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
    );
  }
}
