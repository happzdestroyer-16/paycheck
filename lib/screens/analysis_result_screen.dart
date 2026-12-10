import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/transaction_record.dart';
import '../services/tamper_detector.dart';

class AnalysisResultScreen extends StatelessWidget {
  final TamperAnalysisResult analysisResult;
  final String rawOcrText;

  const AnalysisResultScreen({
    super.key,
    required this.analysisResult,
    this.rawOcrText = '',
  });

  @override
  Widget build(BuildContext context) {
    final record = analysisResult.record;
    final isDuplicate = analysisResult.isDuplicate;
    final mlResult = analysisResult.mlResult;
    final mlError = analysisResult.mlError;

    final mlRequiresReview = mlError != null ||
        (mlResult != null && TamperDetector.requiresReviewVerdict(mlResult));
    final displayRiskScore =
        mlRequiresReview ? math.max(record.riskScore, 60.0) : record.riskScore;

    Color statusColor;
    IconData statusIcon;
    String statusTitle;

    if (isDuplicate || record.status == VerificationStatus.duplicate) {
      statusColor = const Color(0xFFEF4444); // Crimson Red
      statusIcon = Icons.copy_rounded;
      statusTitle = 'DUPLICATE RECEIPT FRAUD DETECTED';
    } else if (mlRequiresReview) {
      statusColor = displayRiskScore >= 70.0
          ? const Color(0xFFEF4444)
          : const Color(0xFFF59E0B);
      statusIcon = displayRiskScore >= 70.0
          ? Icons.gpp_bad_rounded
          : Icons.warning_amber_rounded;
      statusTitle = 'SUSPICIOUS / NEEDS REVIEW';
    } else {
      switch (record.status) {
        case VerificationStatus.verified:
          statusColor = const Color(0xFF10B981); // Emerald Green
          statusIcon = Icons.verified_rounded;
          statusTitle = 'GENUINE PAYMENT RECEIPT';
          break;
        case VerificationStatus.suspicious:
          statusColor = const Color(0xFFF59E0B); // Amber
          statusIcon = Icons.warning_amber_rounded;
          statusTitle = 'SUSPICIOUS / NEEDS REVIEW';
          break;
        case VerificationStatus.duplicate:
          statusColor = const Color(0xFFEF4444); // Crimson Red
          statusIcon = Icons.copy_rounded;
          statusTitle = 'DUPLICATE RECEIPT FRAUD DETECTED';
          break;
        case VerificationStatus.highRisk:
          statusColor = const Color(0xFFEF4444); // Crimson Red
          statusIcon = Icons.gpp_bad_rounded;
          statusTitle = 'HIGH RISK / AI GENERATED FAKE';
          break;
        case VerificationStatus.pending:
          statusColor = const Color(0xFFF59E0B); // Amber / Yellow
          statusIcon = Icons.hourglass_top_rounded;
          statusTitle = 'PENDING (AWAITING BANK EVIDENCE)';
          break;
      }
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E293B),
        elevation: 0,
        title: const Text('Fraud Analysis Result', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status Banner Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: statusColor, width: 2),
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    backgroundColor: statusColor,
                    radius: 30,
                    child: Icon(statusIcon, color: Colors.white, size: 36),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    statusTitle,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Risk Score: ${displayRiskScore.toStringAsFixed(1)}%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (mlResult != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'ML Prediction: ${mlResult.predictedClass} (${(mlResult.confidence * 100).toStringAsFixed(1)}% confidence)',
                      style: TextStyle(
                        color: Colors.grey.shade200,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ] else if (mlError != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'ML Error: $mlError',
                      style: const TextStyle(
                        color: Color(0xFFFCA5A5),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 10),

                  // Linear Risk Gauge Bar
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: (displayRiskScore / 100.0).clamp(0.0, 1.0),
                      minHeight: 10,
                      backgroundColor: Colors.grey.shade800,
                      valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                    ),
                  ),
                ],
              ),
            ),

            if (mlError != null) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFEF4444)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: Color(0xFFEF4444),
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'LiteRT model error: $mlError',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (mlResult != null) ...[
              const SizedBox(height: 20),
              _buildMlTriageSection(mlResult),
            ],

            const SizedBox(height: 20),

            // Temporary RAW OCR TEXT Debugging Section
            const Text(
              'RAW OCR TEXT (DEBUG)',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.indigoAccent),
              ),
              child: SelectableText(
                rawOcrText.isNotEmpty ? rawOcrText : '[NO RAW OCR TEXT RETURNED]',
                style: TextStyle(
                  color: Colors.grey.shade300,
                  fontSize: 12,
                  fontFamily: 'monospace',
                  height: 1.4,
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Duplicate Reused Fraud Warning Banner (if duplicate)
            if (isDuplicate && analysisResult.duplicateMatch != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFEF4444)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.report_problem_rounded, color: Color(0xFFEF4444)),
                        SizedBox(width: 8),
                        Text(
                          'DUPLICATE TRANSACTION ID DETECTED',
                          style: TextStyle(
                            color: Color(0xFFEF4444),
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'This UTR (${record.transactionId}) was previously scanned and saved on ${analysisResult.duplicateMatch!.date}.',
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],

            // Visual Tamper Heatmap Overlay Card
            const Text(
              'Visual Tamper Analysis',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              height: 180,
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade800),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (!kIsWeb && record.imagePath.isNotEmpty && File(record.imagePath).existsSync())
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.file(
                        File(record.imagePath),
                        width: double.infinity,
                        height: 180,
                        fit: BoxFit.cover,
                      ),
                    )
                  else
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          record.status == VerificationStatus.verified
                              ? Icons.verified_user_rounded
                              : Icons.image_not_supported_rounded,
                          color: statusColor,
                          size: 48,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${record.paymentApp} Payment Receipt View',
                          style: TextStyle(color: Colors.grey.shade300, fontSize: 13),
                        ),
                      ],
                    ),

                  // Overlay ML Zone Highlight only when LiteRT flags an issue
                  if (analysisResult.mlResult != null &&
                      !analysisResult.mlResult!.isVerifiedLayout)
                    Positioned(
                      bottom: 12,
                      left: 16,
                      right: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 12,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A).withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: statusColor, width: 1.5),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.analytics_outlined,
                              color: statusColor,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _buildOverlaySummary(analysisResult.mlResult!),
                                style: TextStyle(
                                  color: statusColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Extracted OCR Details Card
            const Text(
              'Extracted Payment Details (OCR)',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade800),
              ),
              child: Column(
                children: [
                  _buildDetailRow('Amount Paid', record.amount > 0 ? '₹ ${record.amount.toStringAsFixed(2)}' : 'Not detected', isHighlight: record.amount > 0),
                  const Divider(color: Colors.grey),
                  _buildDetailRow('Transaction ID / UTR', record.transactionId),
                  const Divider(color: Colors.grey),
                  _buildDetailRow('Payment App', record.paymentApp),
                  const Divider(color: Colors.grey),
                  _buildDetailRow('Date & Time', record.date),
                  const Divider(color: Colors.grey),
                  _buildDetailRow('Payer / Sender', record.senderName),
                  const Divider(color: Colors.grey),
                  _buildDetailRow('Merchant Name', record.receiverName),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Risk & Tamper Flags Checklist
            const Text(
              'Risk Flags & Rule Inspection',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade800),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: record.tamperFlags.map((flag) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          flag.startsWith('CLEAN') ||
                                  flag.startsWith('UNIFORM') ||
                                  flag.startsWith('VALID') ||
                                  flag.startsWith('ML_VERIFIED')
                              ? Icons.check_circle_outline_rounded
                              : Icons.error_outline_rounded,
                          color: flag.startsWith('CLEAN') ||
                                  flag.startsWith('UNIFORM') ||
                                  flag.startsWith('VALID') ||
                                  flag.startsWith('ML_VERIFIED')
                              ? const Color(0xFF10B981)
                              : statusColor,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            flag,
                            style: TextStyle(
                              color: Colors.grey.shade200,
                              fontSize: 12,
                              height: 1.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 30),

            // Action Buttons
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6366F1),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Return to Scanner', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildMlTriageSection(TamperDetectionResult mlResult) {
    final isVerified = mlResult.isVerifiedLayout;
    final badgeColor =
        isVerified ? const Color(0xFF10B981) : const Color(0xFFF59E0B);
    final confidencePct = (mlResult.confidence * 100).toStringAsFixed(1);
    final maxEditedPct =
        (mlResult.maxEditedCompositeScore * 100).toStringAsFixed(1);
    final bottomEditedPct =
        (mlResult.bottomTxnIdEditedScore * 100).toStringAsFixed(1);
    final mlRiskPct = mlResult.mlRisk.toStringAsFixed(1);

    final sortedScores = mlResult.allScores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: badgeColor.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'LiteRT Layout Triage',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: badgeColor),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isVerified
                          ? Icons.verified_rounded
                          : Icons.warning_amber_rounded,
                      color: badgeColor,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      mlResult.triageLabel,
                      style: TextStyle(
                        color: badgeColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildMlMetricTile(
                  label: 'Confidence',
                  value: '$confidencePct%',
                  accentColor: badgeColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMlMetricTile(
                  label: 'ML Visual Risk',
                  value: '$mlRiskPct%',
                  accentColor: badgeColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMlMetricTile(
                  label: 'Predicted Class',
                  value: mlResult.predictedClass,
                  accentColor: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Max Edited: $maxEditedPct% • Bottom Txn-ID Crop Edited: $bottomEditedPct%',
            style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
          ),
          if (sortedScores.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(color: Colors.white12),
            const SizedBox(height: 8),
            ...sortedScores.map((entry) {
              final pct = (entry.value * 100).clamp(0.0, 100.0);
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          entry.key,
                          style: TextStyle(
                            color: Colors.grey.shade300,
                            fontSize: 11,
                          ),
                        ),
                        Text(
                          '${pct.toStringAsFixed(1)}%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: entry.value.clamp(0.0, 1.0),
                        minHeight: 5,
                        backgroundColor: Colors.grey.shade800,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          entry.key == mlResult.predictedClass
                              ? badgeColor
                              : const Color(0xFF6366F1),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildMlMetricTile({
    required String label,
    required String value,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(color: Colors.grey.shade400, fontSize: 11),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: accentColor,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  String _buildOverlaySummary(TamperDetectionResult mlResult) {
    final mlRiskPct = mlResult.mlRisk.toStringAsFixed(1);
    if (mlResult.passResults.isNotEmpty) {
      final highestEditPass = mlResult.passResults.reduce((a, b) {
        final aScore = (a.scores['EDITED_COMPOSITE'] ?? 0.0) +
            (a.scores['SYNTHETIC_SPOOF'] ?? 0.0);
        final bScore = (b.scores['EDITED_COMPOSITE'] ?? 0.0) +
            (b.scores['SYNTHETIC_SPOOF'] ?? 0.0);
        return aScore >= bScore ? a : b;
      });
      final zoneLabel = switch (highestEditPass.zoneName) {
        'top_amount' => 'Top Amount Zone',
        'middle_status' => 'Middle Status Zone',
        'bottom_txn_id' => 'Bottom Txn-ID Zone',
        _ => 'Full Receipt',
      };
      return '${mlResult.triageLabel}: $zoneLabel (ML Risk: $mlRiskPct%)';
    }
    return '${mlResult.triageLabel} (ML Risk: $mlRiskPct%)';
  }

  Widget _buildDetailRow(String label, String value, {bool isHighlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey.shade400, fontSize: 13)),
          Text(
            value,
            style: TextStyle(
              color: isHighlight ? const Color(0xFF10B981) : Colors.white,
              fontWeight: isHighlight ? FontWeight.w800 : FontWeight.bold,
              fontSize: isHighlight ? 18 : 13,
            ),
          ),
        ],
      ),
    );
  }
}
