import 'dart:io';
import 'package:flutter/foundation.dart';
import '../models/tamper_result.dart';

class TamperDetectionService {
  static ModelStatus _status = ModelStatus.modelNotLoaded;

  static ModelStatus get currentStatus => _status;

  /// Interface for initializing the pretrained TFLite tamper-detection ML model.
  static Future<void> initializeModel() async {
    debugPrint("[TamperDetectionService] Model loading interface ready.");
    _status = ModelStatus.modelNotLoaded;
  }

  /// Accepts the payment screenshot File and runs model inference.
  /// Explicitly returns MODEL_NOT_LOADED until a pretrained ML model file is provided.
  static Future<TamperResult> analyzeImage(File image) async {
    debugPrint("[TamperDetectionService] Analyzing image at: ${image.path}");

    if (_status == ModelStatus.modelNotLoaded) {
      debugPrint("[TamperDetectionService] Return status: MODEL_NOT_LOADED");
      return TamperResult.notLoaded();
    }

    return TamperResult.notLoaded();
  }
}
