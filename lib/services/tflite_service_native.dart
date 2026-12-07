import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

class TfliteService {
  static final TfliteService instance = TfliteService();

  Interpreter? _interpreter;

  bool get isLoaded => _interpreter != null;

  Future<void> initialize({
    required String modelPath,
    required String configPath,
    required String labelsPath,
  }) async {
    if (_interpreter != null) return;
    final options = InterpreterOptions()..threads = 2;
    _interpreter = await Interpreter.fromAsset(modelPath, options: options);
  }

  Future<List<double>> runInference(
    Float32List inputTensorData,
    int numClasses,
  ) async {
    final interpreter = _interpreter;
    if (interpreter == null) {
      throw StateError('LiteRT interpreter is not initialized.');
    }

    const inputHeight = 224;
    const inputWidth = 224;
    final expectedShape = [1, inputHeight, inputWidth, 3];

    var inputTensor = interpreter.getInputTensor(0);
    if (!listEquals(inputTensor.shape, expectedShape)) {
      interpreter.resizeInputTensor(0, expectedShape);
      interpreter.allocateTensors();
      inputTensor = interpreter.getInputTensor(0);
    }

    if (inputTensor.type != TensorType.float32) {
      throw StateError(
        'Unexpected LiteRT input tensor type: ${inputTensor.type} (expected float32).',
      );
    }

    if (inputTensorData.lengthInBytes != inputTensor.numBytes()) {
      throw StateError(
        'Input tensor byte mismatch: got ${inputTensorData.lengthInBytes}, expected ${inputTensor.numBytes()}.',
      );
    }

    final outputBuffer = [List<double>.filled(numClasses, 0.0)];
    interpreter.run(
      Uint8List.view(
        inputTensorData.buffer,
        inputTensorData.offsetInBytes,
        inputTensorData.lengthInBytes,
      ),
      outputBuffer,
    );

    return outputBuffer.first;
  }

  void dispose() {
    _interpreter?.close();
    _interpreter = null;
  }
}
