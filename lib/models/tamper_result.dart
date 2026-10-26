enum ModelStatus {
  modelNotLoaded,
  modelReady,
  inferenceSuccess,
  inferenceFailed;

  String get displayName {
    switch (this) {
      case ModelStatus.modelNotLoaded:
        return 'MODEL_NOT_LOADED';
      case ModelStatus.modelReady:
        return 'MODEL_READY';
      case ModelStatus.inferenceSuccess:
        return 'INFERENCE_SUCCESS';
      case ModelStatus.inferenceFailed:
        return 'INFERENCE_FAILED';
    }
  }
}

class TamperResult {
  final bool isSuspicious;
  final double confidence; // 0.0 to 1.0
  final List<String> detectedRegions;
  final ModelStatus modelStatus;
  final String? errorMessage;

  TamperResult({
    required this.isSuspicious,
    required this.confidence,
    required this.detectedRegions,
    required this.modelStatus,
    this.errorMessage,
  });

  factory TamperResult.notLoaded() {
    return TamperResult(
      isSuspicious: false,
      confidence: 0.0,
      detectedRegions: const [],
      modelStatus: ModelStatus.modelNotLoaded,
    );
  }
}
