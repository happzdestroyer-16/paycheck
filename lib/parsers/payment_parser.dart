class ParsedPaymentData {
  final double? amount;
  final String transactionId;
  final String date;
  final String time;
  final String? payer;
  final String? merchant;
  final String paymentApp;
  final List<String> warnings;

  ParsedPaymentData({
    required this.amount,
    required this.transactionId,
    required this.date,
    required this.time,
    required this.payer,
    required this.merchant,
    required this.paymentApp,
    required this.warnings,
  });
}

class PaymentParser {
  static ParsedPaymentData parse(String text) {
    final lines = text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    final List<String> warnings = [];

    double? amount;
    String transactionId = "Not detected";
    String paymentApp = "Not detected";
    String date = "Not detected";
    String time = "Not detected";
    String? payer;
    String? merchant;

    // 1. Payment App Detection
    final lowerText = text.toLowerCase();
    if (lowerText.contains("phonepe")) {
      paymentApp = lowerText.contains("wallet") ? "PhonePe Wallet" : "PhonePe";
    } else if (lowerText.contains("google pay") || lowerText.contains("gpay")) {
      paymentApp = "Google Pay";
    } else if (lowerText.contains("paytm")) {
      paymentApp = "Paytm";
    } else if (lowerText.contains("bhim") || lowerText.contains("upi")) {
      paymentApp = "BHIM UPI";
    } else if (lowerText.contains("amazon pay")) {
      paymentApp = "Amazon Pay";
    } else {
      warnings.add("Payment App could not be confidently identified from text.");
    }

    // 2. Amount Parser (₹1000, ₹ 1000, ₹1,000, ₹1,000.00, Rs 1000, Rs. 1000, INR 1000)
    final amountRegex = RegExp(r'(?:₹|Rs\.?|INR)\s*([\d,]+\.?\d*)', caseSensitive: false);
    for (final line in lines) {
      final match = amountRegex.firstMatch(line);
      if (match != null) {
        final clean = match.group(1)?.replaceAll(',', '') ?? '';
        final parsed = double.tryParse(clean);
        if (parsed != null && parsed > 0.0) {
          amount = parsed;
          break;
        }
      }
    }

    if (amount == null) {
      // Check lines near keywords Amount, Paid, Payment, Total, Transferred, Transaction Successful
      for (int i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (line.toLowerCase().contains('amount') ||
            line.toLowerCase().contains('paid') ||
            line.toLowerCase().contains('payment') ||
            line.toLowerCase().contains('total') ||
            line.toLowerCase().contains('transferred') ||
            line.toLowerCase().contains('successful')) {
          final numMatch = RegExp(r'\b\d{1,7}(?:\.\d{2})?\b').firstMatch(line);
          if (numMatch != null) {
            final parsed = double.tryParse(numMatch.group(0) ?? '');
            if (parsed != null && parsed > 0.0) {
              amount = parsed;
              break;
            }
          } else if (i + 1 < lines.length) {
            final nextNumMatch = RegExp(r'\b\d{1,7}(?:\.\d{2})?\b').firstMatch(lines[i + 1]);
            if (nextNumMatch != null) {
              final parsed = double.tryParse(nextNumMatch.group(0) ?? '');
              if (parsed != null && parsed > 0.0) {
                amount = parsed;
                break;
              }
            }
          }
        }
      }
    }

    if (amount == null) {
      warnings.add("Payment amount could not be verified or is not detected.");
    }

    // 3. Transaction ID / UTR Parser (Same line or Next line lookahead)
    final txnIdKeywordRegex = RegExp(
      r'(?:Transaction ID|Transaction Id|Transaction reference|Reference ID|Reference number|Ref No|Ref\. No\.|UTR|UPI transaction ID|Transaction number|Txn ID)[\s:]*([A-Za-z0-9]{10,28})',
      caseSensitive: false,
    );

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final match = txnIdKeywordRegex.firstMatch(line);
      if (match != null && match.group(1) != null && match.group(1)!.trim().isNotEmpty) {
        transactionId = match.group(1)!.trim();
        break;
      }

      // Next line lookahead if label exists on current line
      final lowerLine = line.toLowerCase();
      if (lowerLine.contains('transaction id') ||
          lowerLine.contains('transaction reference') ||
          lowerLine.contains('reference id') ||
          lowerLine.contains('ref no') ||
          lowerLine.contains('utr')) {
        if (i + 1 < lines.length) {
          final nextLine = lines[i + 1].trim();
          final alphaMatch = RegExp(r'^[A-Za-z0-9]{10,28}$').firstMatch(nextLine);
          if (alphaMatch != null) {
            transactionId = nextLine;
            break;
          }
        }
      }
    }

    if (transactionId == 'Not detected') {
      final alphaIdRegex = RegExp(r'\b[A-Z0-9]{12,24}\b');
      for (final line in lines) {
        final match = alphaIdRegex.firstMatch(line);
        if (match != null) {
          transactionId = match.group(0) ?? 'Not detected';
          break;
        }
      }
    }

    if (transactionId == 'Not detected') {
      warnings.add("Transaction ID / UTR / Reference ID could not be detected.");
    }

    // 4. Date and Time Parser
    final timeRegex = RegExp(r'\b\d{1,2}:\d{2}\s*(?:AM|PM)?\b', caseSensitive: false);
    final dateRegex = RegExp(r'\b(?:\d{1,2}[\/\-\s][A-Za-z]{3,9}[\/\-\s]\d{2,4}|[A-Za-z]{3,9}\s+\d{1,2},?\s+\d{2,4})\b', caseSensitive: false);

    for (final line in lines) {
      if (time == 'Not detected') {
        final match = timeRegex.firstMatch(line);
        if (match != null) time = match.group(0) ?? 'Not detected';
      }
      if (date == 'Not detected') {
        final match = dateRegex.firstMatch(line);
        if (match != null) date = match.group(0) ?? 'Not detected';
      }
    }

    if (date == 'Not detected') warnings.add("Payment date could not be detected.");
    if (time == 'Not detected') warnings.add("Payment time could not be detected.");

    // 5. Payer and Merchant Extraction (Do not invent if absent)
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.toLowerCase().contains('withdrawal from') || line.toLowerCase().contains('paid by') || line.toLowerCase().contains('from:')) {
        if (i + 1 < lines.length) payer = lines[i + 1];
      } else if (line.toLowerCase().contains('credited to') || line.toLowerCase().contains('paid to') || line.toLowerCase().contains('to:')) {
        if (i + 1 < lines.length) merchant = lines[i + 1];
      }
    }

    return ParsedPaymentData(
      amount: amount,
      transactionId: transactionId,
      date: date,
      time: time,
      payer: payer,
      merchant: merchant,
      paymentApp: paymentApp,
      warnings: warnings,
    );
  }
}
