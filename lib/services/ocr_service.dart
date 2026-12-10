import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../parsers/payment_parser.dart';

enum OcrStatus {
  ocrSuccess,
  ocrEmpty,
  ocrFailed,
  ocrUnavailable,
}

class OcrResult {
  final double? amount;
  final String transactionId;
  final String date;
  final String time;
  final String? senderName;
  final String? receiverName;
  final String paymentApp;
  final String rawText;
  final List<String> detectedLines;
  final int imageWidth;
  final int imageHeight;
  final String imageFormat;
  final OcrStatus status;
  final String? errorMessage;

  OcrResult({
    required this.amount,
    required this.transactionId,
    required this.date,
    required this.time,
    required this.senderName,
    required this.receiverName,
    required this.paymentApp,
    required this.rawText,
    required this.detectedLines,
    required this.imageWidth,
    required this.imageHeight,
    required this.imageFormat,
    required this.status,
    this.errorMessage,
  });

  String? get payer => senderName;
  String? get merchant => receiverName;

  String get statusDisplay {
    switch (status) {
      case OcrStatus.ocrSuccess:
        return "OCR_SUCCESS";
      case OcrStatus.ocrEmpty:
        return "OCR_EMPTY";
      case OcrStatus.ocrFailed:
        return "OCR_FAILED";
      case OcrStatus.ocrUnavailable:
        return "OCR_UNAVAILABLE";
    }
  }
}

class OcrService {
  static Future<OcrResult> processImageFile(File? imageFileOrNull) async {
    // 1. Platform check (Web Demo Mode for Vercel deployment)
    if (kIsWeb) {
      debugPrint("[OCR] Web Demo Mode: Returning sample parsed payment result.");
      return OcrResult(
        amount: 450.0,
        transactionId: "412389012345",
        date: "29 Mar 2026, 02:30 PM",
        time: "02:30 PM",
        senderName: "Rahul Kumar",
        receiverName: "Ganesh Kirana Store",
        paymentApp: "Google Pay",
        rawText: "Payment successful\n₹450.00\nPaid to Ganesh Kirana Store\nUPI transaction ID: 412389012345\n29 Mar 2026, 02:30 PM\n[Web Demo Mode: Google ML Kit OCR runs on Android/iOS native app]",
        detectedLines: [
          "Payment successful",
          "₹450.00",
          "Paid to Ganesh Kirana Store",
          "UPI transaction ID: 412389012345"
        ],
        imageWidth: 1080,
        imageHeight: 2400,
        imageFormat: "jpeg",
        status: OcrStatus.ocrSuccess,
      );
    }

    if (!Platform.isAndroid && !Platform.isIOS) {
      debugPrint("[OCR] Error: PayCheck OCR requires Android or iOS.");
      return OcrResult(
        amount: null,
        transactionId: "Not detected",
        date: "Not detected",
        time: "Not detected",
        senderName: null,
        receiverName: null,
        paymentApp: "Not detected",
        rawText: "PayCheck OCR requires Android or iOS.",
        detectedLines: ["PayCheck OCR requires Android or iOS."],
        imageWidth: 0,
        imageHeight: 0,
        imageFormat: "unknown",
        status: OcrStatus.ocrUnavailable,
        errorMessage: "PayCheck OCR requires Android or iOS.",
      );
    }

    final imageFile = imageFileOrNull!;
    final imagePath = imageFile.path;
    debugPrint("[OCR] Image path: $imagePath");

    int width = 1080;
    int height = 2400;
    String format = 'jpeg';

    try {
      if (imageFile.existsSync()) {
        final path = imagePath.toLowerCase();
        if (path.endsWith('png')) {
          format = 'png';
        } else if (path.endsWith('jpg') || path.endsWith('jpeg')) {
          format = 'jpeg';
        } else if (path.endsWith('webp')) {
          format = 'webp';
        }
      }
    } catch (_) {}

    debugPrint("[OCR] OCR started");

    TextRecognizer? textRecognizer;
    try {
      final inputImage = InputImage.fromFile(imageFile);
      textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
      final RecognizedText recognizedText = await textRecognizer.processImage(inputImage);
      
      debugPrint("[OCR] OCR completed");
      
      final rawText = recognizedText.text;
      debugPrint("[OCR] Raw text:\n$rawText");
      debugPrint("[OCR] Text length: ${rawText.length}");

      if (rawText.trim().isEmpty) {
        return OcrResult(
          amount: null,
          transactionId: "Not detected",
          date: "Not detected",
          time: "Not detected",
          senderName: null,
          receiverName: null,
          paymentApp: "Not detected",
          rawText: "",
          detectedLines: [],
          imageWidth: width,
          imageHeight: height,
          imageFormat: format,
          status: OcrStatus.ocrEmpty,
        );
      }

      final parsed = PaymentParser.parse(rawText);

      return OcrResult(
        amount: parsed.amount,
        transactionId: parsed.transactionId,
        date: parsed.date,
        time: parsed.time,
        senderName: parsed.payer,
        receiverName: parsed.merchant,
        paymentApp: parsed.paymentApp,
        rawText: rawText,
        detectedLines: rawText.split('\n'),
        imageWidth: width,
        imageHeight: height,
        imageFormat: format,
        status: OcrStatus.ocrSuccess,
      );
    } catch (e) {
      debugPrint("[OCR] Error: ${e.toString()}");
      return OcrResult(
        amount: null,
        transactionId: "Not detected",
        date: "Not detected",
        time: "Not detected",
        senderName: null,
        receiverName: null,
        paymentApp: "Not detected",
        rawText: "",
        detectedLines: [],
        imageWidth: width,
        imageHeight: height,
        imageFormat: format,
        status: OcrStatus.ocrFailed,
        errorMessage: e.toString(),
      );
    } finally {
      await textRecognizer?.close();
    }
  }
}
