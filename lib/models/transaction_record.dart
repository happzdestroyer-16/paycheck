import 'dart:convert';

enum VerificationStatus {
  verified,
  suspicious,
  pending,
  duplicate,
  highRisk;

  String get displayName {
    switch (this) {
      case VerificationStatus.verified:
        return 'VERIFIED';
      case VerificationStatus.suspicious:
        return 'SUSPICIOUS';
      case VerificationStatus.pending:
        return 'PENDING';
      case VerificationStatus.duplicate:
        return 'DUPLICATE';
      case VerificationStatus.highRisk:
        return 'AI GENERATED / FAKE';
    }
  }

  static VerificationStatus fromString(String value) {
    switch (value.toUpperCase()) {
      case 'VERIFIED':
        return VerificationStatus.verified;
      case 'SUSPICIOUS':
        return VerificationStatus.suspicious;
      case 'PENDING':
        return VerificationStatus.pending;
      case 'DUPLICATE':
        return VerificationStatus.duplicate;
      case 'AI GENERATED / FAKE':
      case 'HIGH_RISK':
        return VerificationStatus.highRisk;
      default:
        return VerificationStatus.suspicious;
    }
  }
}

class TransactionRecord {
  final int? id;
  final String transactionId;
  final double amount;
  final String date;
  final String senderName;
  final String receiverName;
  final String paymentApp;
  final double riskScore; // 0 to 100
  final VerificationStatus status;
  final List<String> tamperFlags;
  final String imagePath;
  final DateTime timestamp;

  TransactionRecord({
    this.id,
    required this.transactionId,
    required this.amount,
    required this.date,
    required this.senderName,
    required this.receiverName,
    required this.paymentApp,
    required this.riskScore,
    required this.status,
    required this.tamperFlags,
    required this.imagePath,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'transactionId': transactionId,
      'amount': amount,
      'date': date,
      'senderName': senderName,
      'receiverName': receiverName,
      'paymentApp': paymentApp,
      'riskScore': riskScore,
      'status': status.displayName,
      'tamperFlags': jsonEncode(tamperFlags),
      'imagePath': imagePath,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory TransactionRecord.fromMap(Map<String, dynamic> map) {
    List<String> parsedFlags = [];
    if (map['tamperFlags'] != null) {
      try {
        parsedFlags = List<String>.from(jsonDecode(map['tamperFlags']));
      } catch (_) {
        parsedFlags = [];
      }
    }

    return TransactionRecord(
      id: map['id'] as int?,
      transactionId: map['transactionId'] ?? 'NOT_DETECTED',
      amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
      date: map['date'] ?? 'Not Detected',
      senderName: map['senderName'] ?? 'Unknown Customer',
      receiverName: map['receiverName'] ?? 'Merchant Store',
      paymentApp: map['paymentApp'] ?? 'UPI',
      riskScore: (map['riskScore'] as num?)?.toDouble() ?? 0.0,
      status: VerificationStatus.fromString(map['status'] ?? 'SUSPICIOUS'),
      tamperFlags: parsedFlags,
      imagePath: map['imagePath'] ?? '',
      timestamp: map['timestamp'] != null
          ? DateTime.tryParse(map['timestamp']) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
