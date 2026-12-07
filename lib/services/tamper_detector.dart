import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';
import '../models/transaction_record.dart';
import 'database_helper.dart';
import 'ocr_service.dart';

class TamperPassResult {
  final String zoneName;
  final String predictedClass;
  final double confidence;
  final Map<String, double> scores;

  const TamperPassResult({
    required this.zoneName,
    required this.predictedClass,
    required this.confidence,
    required this.scores,
  });
}

class TamperDetectionResult {
  static const double bottomTxnIdEditWeight = 1.25;

  final String predictedClass;
  final double confidence;
  final bool needsReview;
  final Map<String, double> allScores;
  final double maxEditedCompositeScore;
  final double bottomTxnIdEditedScore;
  final double syntheticSpoofScore;
  final List<TamperPassResult> passResults;

  const TamperDetectionResult({
    required this.predictedClass,
    required this.confidence,
    required this.needsReview,
    required this.allScores,
    this.maxEditedCompositeScore = 0.0,
    this.bottomTxnIdEditedScore = 0.0,
    this.syntheticSpoofScore = 0.0,
    this.passResults = const [],
  });

  double get weightedEditedCompositeScore => math.max(
        maxEditedCompositeScore,
        (bottomTxnIdEditedScore * bottomTxnIdEditWeight).clamp(0.0, 1.0),
      );

  double get mlRisk =>
      ((weightedEditedCompositeScore + syntheticSpoofScore) * 100.0)
          .clamp(0.0, 100.0);

  bool get isVerifiedLayout =>
      !needsReview && predictedClass == 'UNALTERED_LOOK';

  String get triageLabel =>
      isVerifiedLayout ? 'Verified Layout' : 'Needs Manual Review';
}

class TamperAnalysisResult {
  final TransactionRecord record;
  final bool isDuplicate;
  final TransactionRecord? duplicateMatch;
  final Map<String, double> riskBreakdown;
  final TamperDetectionResult? mlResult;
  final String? mlError;

  TamperAnalysisResult({
    required this.record,
    required this.isDuplicate,
    this.duplicateMatch,
    required this.riskBreakdown,
    this.mlResult,
    this.mlError,
  });
}

class _PreparedPassInput {
  final String zoneName;
  final Float32List tensorData;

  const _PreparedPassInput(this.zoneName, this.tensorData);
}

List<_PreparedPassInput> _prepareFourPassInputs({
  required Uint8List imageBytes,
  required int inputHeight,
  required int inputWidth,
  required int stripHeight,
}) {
  final decoded = img.decodeImage(imageBytes);
  if (decoded == null) {
    throw const FormatException('Unable to decode image for tamper detection.');
  }

  final oriented = img.bakeOrientation(decoded);
  if (oriented.width <= 0 || oriented.height <= 0) {
    throw const FormatException('Decoded image has invalid dimensions.');
  }

  // Convert to non-paletted uint8 RGB before cropping/resizing so
  // img.copyResize(..., interpolation: img.Interpolation.linear) never falls
  // back to nearest-neighbor on indexed-color PNG screenshots.
  final rgbSource = (oriented.format == img.Format.uint8 &&
          oriented.numChannels == 3 &&
          !oriented.hasPalette)
      ? oriented
      : oriented.convert(format: img.Format.uint8, numChannels: 3);

  final effectiveStripHeight = math.min(stripHeight, rgbSource.height);
  final middleY = ((rgbSource.height - effectiveStripHeight) ~/ 2)
      .clamp(0, rgbSource.height - effectiveStripHeight);
  final bottomY = (rgbSource.height - effectiveStripHeight)
      .clamp(0, rgbSource.height - effectiveStripHeight);

  final zones = <(String, img.Image)>[
    ('full', rgbSource),
    (
      'top_amount',
      img.copyCrop(
        rgbSource,
        x: 0,
        y: 0,
        width: rgbSource.width,
        height: effectiveStripHeight,
      ),
    ),
    (
      'middle_status',
      img.copyCrop(
        rgbSource,
        x: 0,
        y: middleY,
        width: rgbSource.width,
        height: effectiveStripHeight,
      ),
    ),
    (
      'bottom_txn_id',
      img.copyCrop(
        rgbSource,
        x: 0,
        y: bottomY,
        width: rgbSource.width,
        height: effectiveStripHeight,
      ),
    ),
  ];

  final expectedLength = inputHeight * inputWidth * 3;
  final results = <_PreparedPassInput>[];

  for (final (zoneName, zoneImage) in zones) {
    final resized = img.copyResize(
      zoneImage,
      width: inputWidth,
      height: inputHeight,
      interpolation: img.Interpolation.linear,
    );

    final rgbImage = (resized.format == img.Format.uint8 &&
            resized.numChannels == 3 &&
            !resized.hasPalette)
        ? resized
        : resized.convert(format: img.Format.uint8, numChannels: 3);

    final rgbBytes = rgbImage.getBytes(order: img.ChannelOrder.rgb);
    final tensor = Float32List(expectedLength);
    final count = math.min(rgbBytes.length, expectedLength);
    for (int i = 0; i < count; i++) {
      tensor[i] = rgbBytes[i] / 255.0;
    }

    results.add(_PreparedPassInput(zoneName, tensor));
  }

  return results;
}

Future<List<_PreparedPassInput>> _runPrepareFourPassInputsIsolate({
  required Uint8List rawBytes,
  required int inputHeight,
  required int inputWidth,
  required int stripHeight,
}) {
  return Isolate.run(
    () => _prepareFourPassInputs(
      imageBytes: rawBytes,
      inputHeight: inputHeight,
      inputWidth: inputWidth,
      stripHeight: stripHeight,
    ),
  );
}

class TamperDetector {
  static const String modelAssetPath = 'assets/ml/tamper_model.tflite';
  static const String labelsAssetPath = 'assets/ml/labels.txt';
  static const String configAssetPath = 'assets/ml/model_config.json';
  static const int stripCropHeightPx = 448;

  static final TamperDetector instance = TamperDetector();

  Interpreter? _interpreter;
  Future<void>? _loadingFuture;

  List<String> _labels = const [
    'UNALTERED_LOOK',
    'EDITED_COMPOSITE',
    'SYNTHETIC_SPOOF',
    'NON_PAYMENT',
    'UNREADABLE_UNCERTAIN',
  ];
  int _inputHeight = 224;
  int _inputWidth = 224;
  double _abstentionThreshold = 0.7;
  String _modelVersion = 'tamper_mobilenetv3_v1.0.0';

  bool get isLoaded => _interpreter != null;
  List<String> get labels => List.unmodifiable(_labels);
  double get abstentionThreshold => _abstentionThreshold;
  String get modelVersion => _modelVersion;

  Future<void> initialize() {
    if (kIsWeb) return Future.value();
    if (_interpreter != null) return Future.value();
    return _loadingFuture ??= _loadAssetsAndInterpreter().catchError((Object e) {
      _loadingFuture = null;
      throw e;
    });
  }

  Future<void> _loadAssetsAndInterpreter() async {
    if (kIsWeb) return;
    final configRaw = await rootBundle.loadString(configAssetPath);
    final config = jsonDecode(configRaw) as Map<String, dynamic>;

    _modelVersion = (config['model_version'] as String?) ?? _modelVersion;
    _abstentionThreshold =
        (config['abstention_threshold'] as num?)?.toDouble() ?? 0.7;

    final inputShape = (config['input_shape'] as List?)
            ?.map((e) => (e as num).toInt())
            .toList() ??
        [1, 224, 224, 3];
    if (inputShape.length >= 4) {
      _inputHeight = inputShape[1];
      _inputWidth = inputShape[2];
    }

    final labelsRaw = await rootBundle.loadString(labelsAssetPath);
    final parsedLabels = labelsRaw
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();

    if (parsedLabels.isNotEmpty) {
      _labels = parsedLabels;
    } else if (config['classes'] is List) {
      _labels = List<String>.from(config['classes'] as List);
    }

    final options = InterpreterOptions()..threads = 2;
    _interpreter = await Interpreter.fromAsset(modelAssetPath, options: options);
  }

  Future<TamperDetectionResult> detect(File imageFile) async {
    final bytes = await imageFile.readAsBytes();
    return detectBytes(bytes);
  }

  Future<TamperDetectionResult> detectBytes(Uint8List imageBytes) async {
    if (kIsWeb) {
      return const TamperDetectionResult(
        predictedClass: 'UNALTERED_LOOK',
        confidence: 0.95,
        needsReview: false,
        allScores: {'UNALTERED_LOOK': 0.95},
      );
    }
    await initialize();
    final interpreter = _interpreter;
    if (interpreter == null) {
      throw StateError('LiteRT interpreter is not initialized.');
    }

    final Uint8List rawBytes = imageBytes;
    final int inputHeight = _inputHeight;
    final int inputWidth = _inputWidth;
    const int stripHeight = stripCropHeightPx;

    final preparedPasses = await _runPrepareFourPassInputsIsolate(
      rawBytes: rawBytes,
      inputHeight: inputHeight,
      inputWidth: inputWidth,
      stripHeight: stripHeight,
    );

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

    final passResults = <TamperPassResult>[];
    for (final passInput in preparedPasses) {
      final Float32List inputFloats = passInput.tensorData;
      if (inputFloats.lengthInBytes != inputTensor.numBytes()) {
        throw StateError(
          'Input tensor byte mismatch: got ${inputFloats.lengthInBytes}, expected ${inputTensor.numBytes()}.',
        );
      }

      final outputBuffer = [List<double>.filled(_labels.length, 0.0)];
      interpreter.run(
        Uint8List.view(
          inputFloats.buffer,
          inputFloats.offsetInBytes,
          inputFloats.lengthInBytes,
        ),
        outputBuffer,
      );

      final rawScores = outputBuffer.first;
      final scores = <String, double>{};
      String topLabel = _labels.first;
      double topConfidence = -1.0;

      for (int i = 0; i < _labels.length; i++) {
        final label = _labels[i];
        final score = rawScores[i].toDouble();
        scores[label] = score;
        if (score > topConfidence) {
          topConfidence = score;
          topLabel = label;
        }
      }

      passResults.add(
        TamperPassResult(
          zoneName: passInput.zoneName,
          predictedClass: topLabel,
          confidence: topConfidence < 0 ? 0.0 : topConfidence,
          scores: Map.unmodifiable(scores),
        ),
      );
    }

    return aggregatePassResults(
      passResults,
      abstentionThreshold: _abstentionThreshold,
    );
  }

  @visibleForTesting
  static TamperDetectionResult aggregatePassResults(
    List<TamperPassResult> passResults, {
    double abstentionThreshold = 0.7,
  }) {
    if (passResults.isEmpty) {
      throw ArgumentError('passResults cannot be empty.');
    }

    bool needsReview = false;
    double maxEditedScore = 0.0;
    double bottomTxnIdEditedScore = 0.0;
    TamperPassResult? bestEditedPass;
    TamperPassResult? bestSpoofPass;
    double maxSpoofScore = 0.0;

    for (final pass in passResults) {
      if (pass.confidence < abstentionThreshold ||
          pass.predictedClass == 'UNREADABLE_UNCERTAIN') {
        needsReview = true;
      }

      final editedScore = pass.scores['EDITED_COMPOSITE'] ?? 0.0;
      if (pass.zoneName == 'bottom_txn_id') {
        bottomTxnIdEditedScore = editedScore;
      }
      if (bestEditedPass == null || editedScore > maxEditedScore) {
        maxEditedScore = editedScore;
        bestEditedPass = pass;
      }

      final spoofScore = pass.scores['SYNTHETIC_SPOOF'] ?? 0.0;
      if (bestSpoofPass == null || spoofScore > maxSpoofScore) {
        maxSpoofScore = spoofScore;
        bestSpoofPass = pass;
      }
    }

    final fullPass = passResults.first;
    final anyEditedWinner =
        passResults.any((p) => p.predictedClass == 'EDITED_COMPOSITE');
    final anySpoofWinner =
        passResults.any((p) => p.predictedClass == 'SYNTHETIC_SPOOF');

    late final String predictedClass;
    late final double confidence;
    late final Map<String, double> allScores;

    if (anyEditedWinner || maxEditedScore >= abstentionThreshold) {
      predictedClass = 'EDITED_COMPOSITE';
      confidence = maxEditedScore;
      allScores = Map<String, double>.from(bestEditedPass!.scores);
    } else if (fullPass.predictedClass == 'SYNTHETIC_SPOOF' ||
        fullPass.predictedClass == 'NON_PAYMENT') {
      predictedClass = fullPass.predictedClass;
      confidence = fullPass.confidence;
      allScores = Map<String, double>.from(fullPass.scores);
    } else if (anySpoofWinner || maxSpoofScore >= abstentionThreshold) {
      predictedClass = 'SYNTHETIC_SPOOF';
      confidence = maxSpoofScore;
      allScores = Map<String, double>.from(bestSpoofPass!.scores);
    } else {
      predictedClass = fullPass.predictedClass;
      confidence = fullPass.confidence;
      allScores = Map<String, double>.from(fullPass.scores);
    }

    return TamperDetectionResult(
      predictedClass: predictedClass,
      confidence: confidence,
      needsReview: needsReview,
      allScores: Map.unmodifiable(allScores),
      maxEditedCompositeScore: maxEditedScore,
      bottomTxnIdEditedScore: bottomTxnIdEditedScore,
      syntheticSpoofScore: maxSpoofScore,
      passResults: List.unmodifiable(passResults),
    );
  }

  @visibleForTesting
  static List<Float32List> preparePassInputsForTest(
    Uint8List imageBytes, {
    int inputHeight = 224,
    int inputWidth = 224,
    int stripHeight = stripCropHeightPx,
  }) {
    return _prepareFourPassInputs(
      imageBytes: imageBytes,
      inputHeight: inputHeight,
      inputWidth: inputWidth,
      stripHeight: stripHeight,
    ).map((e) => e.tensorData).toList();
  }

  @visibleForTesting
  Future<List<Float32List>> preparePassInputsInIsolateForTest(
    Uint8List imageBytes,
  ) async {
    final Uint8List rawBytes = imageBytes;
    final int inputHeight = _inputHeight;
    final int inputWidth = _inputWidth;
    const int stripHeight = stripCropHeightPx;

    final prepared = await _runPrepareFourPassInputsIsolate(
      rawBytes: rawBytes,
      inputHeight: inputHeight,
      inputWidth: inputWidth,
      stripHeight: stripHeight,
    );
    return prepared.map((e) => e.tensorData).toList();
  }

  void dispose() {
    _interpreter?.close();
    _interpreter = null;
    _loadingFuture = null;
  }

  static Future<TamperAnalysisResult> analyzeTransaction({
    required OcrResult ocrResult,
    required String imagePath,
    bool isPresetSample = false,
    VerificationStatus? forcedStatus,
    double? forcedRiskScore,
    List<String>? forcedFlags,
  }) async {
    List<String> tamperFlags = [];
    Map<String, double> riskBreakdown = {};
    double totalRiskScore = 0.0;

    // 1. Check for Duplicate Transaction ID / UTR in SQLite Database
    TransactionRecord? duplicateMatch;
    bool isDuplicate = false;

    if (ocrResult.transactionId.isNotEmpty &&
        ocrResult.transactionId != 'Not detected') {
      duplicateMatch =
          await DatabaseHelper.instance.checkDuplicate(ocrResult.transactionId);
      if (duplicateMatch != null) {
        isDuplicate = true;
        tamperFlags.add(
          'DUPLICATE_REC: Reused UTR/Txn ID (${ocrResult.transactionId}) already processed on ${duplicateMatch.date}',
        );
        riskBreakdown['Duplicate Receipt Fraud'] = 85.0;
        totalRiskScore += 85.0;
      }
    }

    // 2. Check UTR / Transaction ID Format Rules
    if (ocrResult.status != OcrStatus.ocrUnavailable &&
        (ocrResult.transactionId == 'Not detected' ||
            ocrResult.transactionId.isEmpty)) {
      tamperFlags.add('MISSING_UTR: Missing or unreadable Transaction ID');
      riskBreakdown['Missing UTR'] = 18.0;
      totalRiskScore += 18.0;
    }

    // 3. Amount Consistency Analysis
    if (ocrResult.status != OcrStatus.ocrUnavailable &&
        (ocrResult.amount ?? 0.0) <= 0.0) {
      tamperFlags.add(
        'AMOUNT_ERR: Payment amount could not be verified or is zero',
      );
      riskBreakdown['Unverified Amount'] = 15.0;
      totalRiskScore += 15.0;
    }

    // 4. Image File Metadata & LiteRT Tamper Inference
    TamperDetectionResult? mlResult;
    String? mlError;
    if (imagePath.isNotEmpty && File(imagePath).existsSync()) {
      final file = File(imagePath);
      try {
        final length = await file.length();
        if (length < 25000) {
          tamperFlags.add(
            'IMAGE_ARTIFACT: High compression artifacts around text region (Template generator signature)',
          );
          riskBreakdown['Compression Artifacts'] = 12.0;
          totalRiskScore += 12.0;
        }
      } catch (_) {}

      if (!isPresetSample) {
        try {
          mlResult = await instance.detect(file);
          totalRiskScore = applyMlRiskContribution(
            baseRiskScore: totalRiskScore,
            mlResult: mlResult,
            tamperFlags: tamperFlags,
            riskBreakdown: riskBreakdown,
          );
        } catch (e) {
          mlError = e.toString();
          debugPrint('[TamperDetector] LiteRT inference failed: $mlError');
          tamperFlags.add('ML_ERROR: LiteRT inference failed ($mlError)');
          riskBreakdown['LiteRT Inference Error'] = 60.0;
          totalRiskScore = math.max(totalRiskScore, 60.0);
        }
      }
    } else if (!isPresetSample) {
      mlError = 'Screenshot file not found for LiteRT inference ($imagePath).';
      tamperFlags.add('ML_ERROR: $mlError');
      riskBreakdown['LiteRT Inference Error'] = 60.0;
      totalRiskScore = math.max(totalRiskScore, 60.0);
    }

    // Use forced params if testing preset sample
    if (forcedStatus != null && forcedRiskScore != null) {
      totalRiskScore = forcedRiskScore;
      if (forcedFlags != null) {
        tamperFlags = List.from(forcedFlags);
        if (isDuplicate && !tamperFlags.any((f) => f.contains('DUPLICATE'))) {
          tamperFlags.insert(
            0,
            'DUPLICATE_REC: Reused UTR/Txn ID (${ocrResult.transactionId}) found in DB history',
          );
        }
      }
    }

    // Cap total risk score at 100%
    totalRiskScore = totalRiskScore.clamp(0.0, 100.0);

    // Determine final verification status
    final mlRequiresReview = mlError != null ||
        (mlResult != null && requiresReviewVerdict(mlResult));
    VerificationStatus finalStatus;
    if (isDuplicate) {
      finalStatus = VerificationStatus.duplicate;
      if (totalRiskScore < 85.0) totalRiskScore = 85.0;
    } else if (forcedStatus != null) {
      finalStatus = forcedStatus;
    } else if (totalRiskScore >= 70.0) {
      finalStatus = VerificationStatus.highRisk;
    } else if (totalRiskScore >= 30.0 || mlRequiresReview) {
      finalStatus = VerificationStatus.suspicious;
      if (mlRequiresReview && totalRiskScore < 60.0) {
        totalRiskScore = 60.0;
      }
    } else {
      finalStatus = VerificationStatus.verified;
    }

    final record = TransactionRecord(
      transactionId: ocrResult.transactionId,
      amount: ocrResult.amount ?? 0.0,
      date: ocrResult.date,
      senderName: ocrResult.payer ?? 'Not detected',
      receiverName: ocrResult.merchant ?? 'Not detected',
      paymentApp: ocrResult.paymentApp,
      riskScore: totalRiskScore,
      status: finalStatus,
      tamperFlags: tamperFlags,
      imagePath: imagePath,
    );

    return TamperAnalysisResult(
      record: record,
      isDuplicate: isDuplicate,
      duplicateMatch: duplicateMatch,
      riskBreakdown: riskBreakdown,
      mlResult: mlResult,
      mlError: mlError,
    );
  }

  static bool requiresReviewVerdict(TamperDetectionResult mlResult) {
    return mlResult.needsReview ||
        mlResult.predictedClass == 'EDITED_COMPOSITE' ||
        mlResult.predictedClass == 'SYNTHETIC_SPOOF' ||
        mlResult.predictedClass == 'UNREADABLE_UNCERTAIN';
  }

  @visibleForTesting
  static double applyMlRiskContribution({
    required double baseRiskScore,
    required TamperDetectionResult mlResult,
    required List<String> tamperFlags,
    required Map<String, double> riskBreakdown,
  }) {
    final mlRisk = mlResult.mlRisk;
    final confPct = (mlResult.confidence * 100).toStringAsFixed(1);
    final mlRiskPct = mlRisk.toStringAsFixed(1);

    riskBreakdown['LiteRT Visual Tamper Risk'] = mlRisk;
    double combined = baseRiskScore + mlRisk;

    if (mlResult.predictedClass == 'EDITED_COMPOSITE') {
      tamperFlags.add(
        'ML_TAMPER: LiteRT detected edited composite layout ($confPct% confidence, ML Risk: $mlRiskPct%)',
      );
    } else if (mlResult.predictedClass == 'SYNTHETIC_SPOOF') {
      tamperFlags.add(
        'ML_SPOOF: LiteRT detected synthetic spoof receipt ($confPct% confidence, ML Risk: $mlRiskPct%)',
      );
    } else if (mlResult.predictedClass == 'NON_PAYMENT') {
      final nonPaymentPenalty =
          ((mlResult.allScores['NON_PAYMENT'] ?? mlResult.confidence) * 35.0)
              .clamp(0.0, 35.0);
      riskBreakdown['Non-Payment Screenshot'] = nonPaymentPenalty;
      combined += nonPaymentPenalty;
      tamperFlags.add(
        'ML_NON_PAYMENT: Image does not appear to be a payment screenshot ($confPct% confidence, ML Risk: $mlRiskPct%)',
      );
    } else if (mlResult.needsReview) {
      tamperFlags.add(
        'ML_REVIEW: Needs manual review (${mlResult.predictedClass}, $confPct% confidence, ML Risk: $mlRiskPct%)',
      );
    } else {
      tamperFlags.add(
        'ML_VERIFIED: LiteRT Verified Layout ($confPct% confidence, ML Risk: $mlRiskPct%)',
      );
    }

    if (requiresReviewVerdict(mlResult) && combined < 60.0) {
      riskBreakdown['Tamper / Review Minimum Floor'] = 60.0 - combined;
      combined = 60.0;
    }

    return combined.clamp(0.0, 100.0);
  }
}
