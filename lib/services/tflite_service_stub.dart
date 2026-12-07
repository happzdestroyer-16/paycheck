import 'dart:typed_data';

class TfliteService {
  static final TfliteService instance = TfliteService();

  bool get isLoaded => false;

  Future<void> initialize({
    required String modelPath,
    required String configPath,
    required String labelsPath,
  }) async {
    // Stub for Web / non-FFI environments
  }

  Future<List<double>> runInference(
    Float32List inputTensorData,
    int numClasses,
  ) async {
    // Stub: return neutral scores on web
    return List.filled(numClasses, 0.0);
  }

  void dispose() {}
}
