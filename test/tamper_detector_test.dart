import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:paycheck/models/transaction_record.dart';
import 'package:paycheck/screens/analysis_result_screen.dart';
import 'package:paycheck/services/tamper_detector.dart';

void main() {
  group('TamperDetector preprocessing', () {
    test('generates 4 float32 RGB [224, 224, 3] inputs normalized to [0, 1]', () {
      // Create a synthetic 1080x2400 receipt-sized image with distinct zone colors:
      // top strip: red (255, 0, 0), middle strip: green (0, 255, 0), bottom strip: blue (0, 0, 255)
      final image = img.Image(width: 1080, height: 2400);
      img.fill(image, color: img.ColorRgb8(128, 128, 128));
      img.fillRect(
        image,
        x1: 0,
        y1: 0,
        x2: 1080,
        y2: 448,
        color: img.ColorRgb8(255, 0, 0),
      );
      img.fillRect(
        image,
        x1: 0,
        y1: 976,
        x2: 1080,
        y2: 1424,
        color: img.ColorRgb8(0, 255, 0),
      );
      img.fillRect(
        image,
        x1: 0,
        y1: 1952,
        x2: 1080,
        y2: 2400,
        color: img.ColorRgb8(0, 0, 255),
      );

      final encoded = Uint8List.fromList(img.encodePng(image));
      final passes = TamperDetector.preparePassInputsForTest(encoded);

      expect(passes.length, 4);
      for (final tensor in passes) {
        expect(tensor.length, 224 * 224 * 3);
        expect(tensor.every((v) => v >= 0.0 && v <= 1.0), isTrue);
      }

      // Top strip (pass 1) center pixel should be pure red [1.0, 0.0, 0.0]
      final centerOffset = (112 * 224 + 112) * 3;
      expect(passes[1][centerOffset], closeTo(1.0, 0.01));
      expect(passes[1][centerOffset + 1], closeTo(0.0, 0.01));
      expect(passes[1][centerOffset + 2], closeTo(0.0, 0.01));

      // Middle strip (pass 2) center pixel should be pure green [0.0, 1.0, 0.0]
      expect(passes[2][centerOffset], closeTo(0.0, 0.01));
      expect(passes[2][centerOffset + 1], closeTo(1.0, 0.01));
      expect(passes[2][centerOffset + 2], closeTo(0.0, 0.01));

      // Bottom strip (pass 3) center pixel should be pure blue [0.0, 0.0, 1.0]
      expect(passes[3][centerOffset], closeTo(0.0, 0.01));
      expect(passes[3][centerOffset + 1], closeTo(0.0, 0.01));
      expect(passes[3][centerOffset + 2], closeTo(1.0, 0.01));
    });

    test('converts indexed-color palette PNGs before bilinear resizing', () {
      final paletted = img.Image(
        width: 450,
        height: 450,
        numChannels: 3,
        withPalette: true,
      );
      paletted.palette!.setRgb(0, 255, 0, 0);
      paletted.palette!.setRgb(1, 0, 0, 255);
      for (int y = 0; y < 450; y++) {
        for (int x = 0; x < 450; x++) {
          paletted.setPixelIndex(x, y, x.isEven ? 0 : 1);
        }
      }

      final encoded = Uint8List.fromList(img.encodePng(paletted));
      final passes = TamperDetector.preparePassInputsForTest(encoded);

      expect(passes.length, 4);
      // Linear interpolation of alternating red & blue vertical stripes blends
      // channels on fractional coordinates (impossible with nearest-neighbor).
      bool hasBlendedPixel = false;
      for (int x = 100; x <= 124; x++) {
        final offset = (112 * 224 + x) * 3;
        final r = passes.first[offset];
        final b = passes.first[offset + 2];
        if (r > 0.05 && b > 0.05) {
          hasBlendedPixel = true;
          break;
        }
      }
      expect(hasBlendedPixel, isTrue);
    });

    test('runs 4-pass preprocessing inside Isolate.run without capturing unsendable fields', () async {
      final image = img.Image(width: 600, height: 1200);
      img.fill(image, color: img.ColorRgb8(64, 128, 192));
      final encoded = Uint8List.fromList(img.encodePng(image));

      final detector = TamperDetector();
      final passes = await detector.preparePassInputsInIsolateForTest(encoded);

      expect(passes.length, 4);
      for (final tensor in passes) {
        expect(tensor.length, 224 * 224 * 3);
      }
    });
  });

  group('TamperDetector aggregation & verdict rules', () {
    Map<String, double> makeScores({
      double unaltered = 0.0,
      double edited = 0.0,
      double spoof = 0.0,
      double nonPayment = 0.0,
      double uncertain = 0.0,
    }) {
      return {
        'UNALTERED_LOOK': unaltered,
        'EDITED_COMPOSITE': edited,
        'SYNTHETIC_SPOOF': spoof,
        'NON_PAYMENT': nonPayment,
        'UNREADABLE_UNCERTAIN': uncertain,
      };
    }

    test('returns Verified Layout when all passes are UNALTERED_LOOK >= 0.7', () {
      final result = TamperDetector.aggregatePassResults([
        TamperPassResult(
          zoneName: 'full',
          predictedClass: 'UNALTERED_LOOK',
          confidence: 0.92,
          scores: makeScores(unaltered: 0.92, edited: 0.04, spoof: 0.02, nonPayment: 0.01, uncertain: 0.01),
        ),
        TamperPassResult(
          zoneName: 'top_amount',
          predictedClass: 'UNALTERED_LOOK',
          confidence: 0.88,
          scores: makeScores(unaltered: 0.88, edited: 0.08, spoof: 0.02, nonPayment: 0.01, uncertain: 0.01),
        ),
        TamperPassResult(
          zoneName: 'middle_status',
          predictedClass: 'UNALTERED_LOOK',
          confidence: 0.90,
          scores: makeScores(unaltered: 0.90, edited: 0.05, spoof: 0.03, nonPayment: 0.01, uncertain: 0.01),
        ),
        TamperPassResult(
          zoneName: 'bottom_txn_id',
          predictedClass: 'UNALTERED_LOOK',
          confidence: 0.85,
          scores: makeScores(unaltered: 0.85, edited: 0.10, spoof: 0.02, nonPayment: 0.02, uncertain: 0.01),
        ),
      ]);

      expect(result.predictedClass, 'UNALTERED_LOOK');
      expect(result.confidence, closeTo(0.92, 1e-6));
      expect(result.needsReview, isFalse);
      expect(result.isVerifiedLayout, isTrue);
      expect(result.triageLabel, 'Verified Layout');
      expect(result.maxEditedCompositeScore, closeTo(0.10, 1e-6));
      expect(TamperDetector.requiresReviewVerdict(result), isFalse);
    });

    test('surfaces EDITED_COMPOSITE when detected in a strip pass', () {
      final result = TamperDetector.aggregatePassResults([
        TamperPassResult(
          zoneName: 'full',
          predictedClass: 'UNALTERED_LOOK',
          confidence: 0.86,
          scores: makeScores(unaltered: 0.86, edited: 0.08, spoof: 0.03, nonPayment: 0.02, uncertain: 0.01),
        ),
        TamperPassResult(
          zoneName: 'top_amount',
          predictedClass: 'EDITED_COMPOSITE',
          confidence: 0.91,
          scores: makeScores(unaltered: 0.05, edited: 0.91, spoof: 0.02, nonPayment: 0.01, uncertain: 0.01),
        ),
        TamperPassResult(
          zoneName: 'middle_status',
          predictedClass: 'UNALTERED_LOOK',
          confidence: 0.89,
          scores: makeScores(unaltered: 0.89, edited: 0.06, spoof: 0.03, nonPayment: 0.01, uncertain: 0.01),
        ),
        TamperPassResult(
          zoneName: 'bottom_txn_id',
          predictedClass: 'UNALTERED_LOOK',
          confidence: 0.84,
          scores: makeScores(unaltered: 0.84, edited: 0.11, spoof: 0.02, nonPayment: 0.02, uncertain: 0.01),
        ),
      ]);

      expect(result.predictedClass, 'EDITED_COMPOSITE');
      expect(result.confidence, closeTo(0.91, 1e-6));
      expect(result.maxEditedCompositeScore, closeTo(0.91, 1e-6));
      expect(result.isVerifiedLayout, isFalse);
      expect(result.triageLabel, 'Needs Manual Review');
      expect(TamperDetector.requiresReviewVerdict(result), isTrue);
    });

    test('surfaces SYNTHETIC_SPOOF when detected in a strip pass', () {
      final result = TamperDetector.aggregatePassResults([
        TamperPassResult(
          zoneName: 'full',
          predictedClass: 'UNALTERED_LOOK',
          confidence: 0.78,
          scores: makeScores(unaltered: 0.78, edited: 0.05, spoof: 0.12, nonPayment: 0.03, uncertain: 0.02),
        ),
        TamperPassResult(
          zoneName: 'middle_status',
          predictedClass: 'SYNTHETIC_SPOOF',
          confidence: 0.62,
          scores: makeScores(unaltered: 0.25, edited: 0.08, spoof: 0.62, nonPayment: 0.03, uncertain: 0.02),
        ),
      ]);

      expect(result.predictedClass, 'SYNTHETIC_SPOOF');
      expect(result.confidence, closeTo(0.62, 1e-6));
      expect(result.needsReview, isTrue);
      expect(TamperDetector.requiresReviewVerdict(result), isTrue);
    });

    test('sets needsReview=true when any pass has confidence < threshold or UNREADABLE_UNCERTAIN', () {
      final lowConfResult = TamperDetector.aggregatePassResults([
        TamperPassResult(
          zoneName: 'full',
          predictedClass: 'UNALTERED_LOOK',
          confidence: 0.88,
          scores: makeScores(unaltered: 0.88, edited: 0.06, spoof: 0.03, nonPayment: 0.02, uncertain: 0.01),
        ),
        TamperPassResult(
          zoneName: 'top_amount',
          predictedClass: 'UNALTERED_LOOK',
          confidence: 0.65,
          scores: makeScores(unaltered: 0.65, edited: 0.25, spoof: 0.05, nonPayment: 0.03, uncertain: 0.02),
        ),
      ]);

      expect(lowConfResult.needsReview, isTrue);
      expect(lowConfResult.isVerifiedLayout, isFalse);
      expect(lowConfResult.triageLabel, 'Needs Manual Review');
      expect(TamperDetector.requiresReviewVerdict(lowConfResult), isTrue);

      final uncertainResult = TamperDetector.aggregatePassResults([
        TamperPassResult(
          zoneName: 'full',
          predictedClass: 'UNALTERED_LOOK',
          confidence: 0.88,
          scores: makeScores(unaltered: 0.88, edited: 0.06, spoof: 0.03, nonPayment: 0.02, uncertain: 0.01),
        ),
        TamperPassResult(
          zoneName: 'bottom_txn_id',
          predictedClass: 'UNREADABLE_UNCERTAIN',
          confidence: 0.81,
          scores: makeScores(unaltered: 0.10, edited: 0.05, spoof: 0.02, nonPayment: 0.02, uncertain: 0.81),
        ),
      ]);

      expect(uncertainResult.needsReview, isTrue);
      expect(uncertainResult.isVerifiedLayout, isFalse);
      expect(uncertainResult.triageLabel, 'Needs Manual Review');
      expect(TamperDetector.requiresReviewVerdict(uncertainResult), isTrue);
    });

    test('requiresReviewVerdict covers EDITED_COMPOSITE, SYNTHETIC_SPOOF, UNREADABLE_UNCERTAIN, and needsReview', () {
      for (final label in [
        'EDITED_COMPOSITE',
        'SYNTHETIC_SPOOF',
        'UNREADABLE_UNCERTAIN',
      ]) {
        final result = TamperDetectionResult(
          predictedClass: label,
          confidence: 0.90,
          needsReview: false,
          allScores: makeScores(),
        );
        expect(TamperDetector.requiresReviewVerdict(result), isTrue);
      }

      const reviewOnly = TamperDetectionResult(
        predictedClass: 'UNALTERED_LOOK',
        confidence: 0.65,
        needsReview: true,
        allScores: {'UNALTERED_LOOK': 0.65},
      );
      expect(TamperDetector.requiresReviewVerdict(reviewOnly), isTrue);

      const clean = TamperDetectionResult(
        predictedClass: 'UNALTERED_LOOK',
        confidence: 0.92,
        needsReview: false,
        allScores: {'UNALTERED_LOOK': 0.92},
      );
      expect(TamperDetector.requiresReviewVerdict(clean), isFalse);
    });

    test('computes dynamic mlRisk and enforces >= 60% floor when tamper or review is flagged', () {
      final cleanResult = TamperDetector.aggregatePassResults([
        TamperPassResult(
          zoneName: 'full',
          predictedClass: 'UNALTERED_LOOK',
          confidence: 0.94,
          scores: makeScores(unaltered: 0.94, edited: 0.03, spoof: 0.02, nonPayment: 0.01),
        ),
        TamperPassResult(
          zoneName: 'bottom_txn_id',
          predictedClass: 'UNALTERED_LOOK',
          confidence: 0.91,
          scores: makeScores(unaltered: 0.91, edited: 0.04, spoof: 0.01, nonPayment: 0.01, uncertain: 0.03),
        ),
      ]);

      // bottom_txn_id edited = 0.04 -> weighted 0.04 * 1.25 = 0.05; spoof = 0.02 -> mlRisk = 7.0%
      expect(cleanResult.bottomTxnIdEditedScore, closeTo(0.04, 1e-6));
      expect(cleanResult.mlRisk, closeTo(7.0, 1e-6));

      final bottomTamperResult = TamperDetector.aggregatePassResults([
        TamperPassResult(
          zoneName: 'full',
          predictedClass: 'UNALTERED_LOOK',
          confidence: 0.72,
          scores: makeScores(unaltered: 0.72, edited: 0.18, spoof: 0.05, nonPayment: 0.03, uncertain: 0.02),
        ),
        TamperPassResult(
          zoneName: 'bottom_txn_id',
          predictedClass: 'EDITED_COMPOSITE',
          confidence: 0.56,
          scores: makeScores(unaltered: 0.30, edited: 0.56, spoof: 0.08, nonPayment: 0.03, uncertain: 0.03),
        ),
      ]);

      // bottom_txn_id edited = 0.56 -> weighted 0.56 * 1.25 = 0.70; spoof = 0.08 -> mlRisk = 78.0%
      expect(bottomTamperResult.mlRisk, closeTo(78.0, 1e-6));

      final uncertainLowMlRisk = TamperDetector.aggregatePassResults([
        TamperPassResult(
          zoneName: 'full',
          predictedClass: 'UNREADABLE_UNCERTAIN',
          confidence: 0.61,
          scores: makeScores(unaltered: 0.25, edited: 0.08, spoof: 0.04, nonPayment: 0.02, uncertain: 0.61),
        ),
        TamperPassResult(
          zoneName: 'bottom_txn_id',
          predictedClass: 'UNREADABLE_UNCERTAIN',
          confidence: 0.58,
          scores: makeScores(unaltered: 0.28, edited: 0.06, spoof: 0.03, nonPayment: 0.05, uncertain: 0.58),
        ),
      ]);

      final flags = <String>[];
      final breakdown = <String, double>{};
      final combinedUncertain = TamperDetector.applyMlRiskContribution(
        baseRiskScore: 0.0,
        mlResult: uncertainLowMlRisk,
        tamperFlags: flags,
        riskBreakdown: breakdown,
      );

      // Continuous mlRisk is preserved in breakdown (12.0%), and floor lifts combined risk to 60.0%
      expect(uncertainLowMlRisk.needsReview, isTrue);
      expect(breakdown['LiteRT Visual Tamper Risk'], closeTo(12.0, 1e-6));
      expect(breakdown['Tamper / Review Minimum Floor'], closeTo(48.0, 1e-6));
      expect(combinedUncertain, closeTo(60.0, 1e-6));
      expect(flags.any((f) => f.startsWith('ML_REVIEW:')), isTrue);
    });
  });

  group('AnalysisResultScreen ML verdict rendering', () {
    testWidgets('shows SUSPICIOUS / NEEDS REVIEW, >=60% score, and predictedClass/confidence for tampered ML output',
        (tester) async {
      final analysisResult = TamperAnalysisResult(
        record: TransactionRecord(
          transactionId: '123456789012',
          amount: 500.0,
          date: '04 Dec 2026',
          senderName: 'Alice',
          receiverName: 'Merchant',
          paymentApp: 'GPay',
          riskScore: 60.0,
          status: VerificationStatus.suspicious,
          tamperFlags: const ['ML_TAMPER: edited composite layout'],
          imagePath: '',
        ),
        isDuplicate: false,
        riskBreakdown: const {'LiteRT Visual Tamper Risk': 60.0},
        mlResult: const TamperDetectionResult(
          predictedClass: 'EDITED_COMPOSITE',
          confidence: 0.84,
          needsReview: false,
          allScores: {
            'EDITED_COMPOSITE': 0.84,
            'UNALTERED_LOOK': 0.16,
          },
          maxEditedCompositeScore: 0.84,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: AnalysisResultScreen(analysisResult: analysisResult),
        ),
      );

      expect(find.text('SUSPICIOUS / NEEDS REVIEW'), findsOneWidget);
      expect(find.text('GENUINE PAYMENT RECEIPT'), findsNothing);
      expect(find.text('Risk Score: 60.0%'), findsOneWidget);
      expect(
        find.text('ML Prediction: EDITED_COMPOSITE (84.0% confidence)'),
        findsOneWidget,
      );
    });

    testWidgets('surfaces LiteRT error in top card and error banner without showing GENUINE',
        (tester) async {
      final analysisResult = TamperAnalysisResult(
        record: TransactionRecord(
          transactionId: '123456789012',
          amount: 500.0,
          date: '04 Dec 2026',
          senderName: 'Alice',
          receiverName: 'Merchant',
          paymentApp: 'GPay',
          riskScore: 10.0,
          status: VerificationStatus.verified,
          tamperFlags: const ['ML_ERROR: Interpreter failed'],
          imagePath: '',
        ),
        isDuplicate: false,
        riskBreakdown: const {'LiteRT Inference Error': 60.0},
        mlResult: null,
        mlError: 'Interpreter failed',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: AnalysisResultScreen(analysisResult: analysisResult),
        ),
      );

      expect(find.text('SUSPICIOUS / NEEDS REVIEW'), findsOneWidget);
      expect(find.text('GENUINE PAYMENT RECEIPT'), findsNothing);
      expect(find.text('Risk Score: 60.0%'), findsOneWidget);
      expect(find.text('ML Error: Interpreter failed'), findsOneWidget);
      expect(find.text('LiteRT model error: Interpreter failed'), findsOneWidget);
    });
  });
}

