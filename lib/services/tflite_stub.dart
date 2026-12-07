// Stub definitions for Flutter Web where dart:ffi (and thus tflite_flutter) is unavailable.

class Interpreter {
  bool get isLoaded => false;
  static Future<Interpreter> fromAsset(String assetPath, {InterpreterOptions? options}) async {
    return Interpreter();
  }
  void run(Object input, Object output) {}
  void close() {}
  DummyTensor getInputTensor(int index) => DummyTensor();
  void resizeInputTensor(int index, List<int> shape) {}
  void allocateTensors() {}
}

class InterpreterOptions {
  int threads = 1;
}

class TensorType {
  static const int float32 = 0;
}

class DummyTensor {
  List<int> get shape => [1, 224, 224, 3];
  int get type => 0;
  int numBytes() => 224 * 224 * 3 * 4;
}
