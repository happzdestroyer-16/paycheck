import 'dart:io';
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

    Color statusColor;
    IconData statusIcon;
    String statusTitle;

    switch (record.status) {
      case VerificationStatus.verified:
        statusColor = const Color(0xFF10B981); // Emerald Green
        statusIcon = Icons.verified_rounded;
        statusTitle = 'GENUINE PAYMENT RECEIPT';
        break;
      case VerificationStatus.suspicious:
        statusColor = const Color(0xFFF59E0B); // Amber
        statusIcon = Icons.warning_amber_rounded;
        statusTitle = 'SUSPICIOUS / EDITED SCREENSHOT';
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
                    'Risk Score: ${record.riskScore.toStringAsFixed(1)}%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Linear Risk Gauge Bar
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: record.riskScore / 100.0,
                      minHeight: 10,
                      backgroundColor: Colors.grey.shade800,
                      valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                    ),
                  ),
                ],
              ),
            ),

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
                  if (record.imagePath.isNotEmpty && File(record.imagePath).existsSync())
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

                  // Overlay Tamper Bounding Highlights
                  if (record.status != VerificationStatus.verified)
                    Positioned(
                      top: 40,
                      left: 60,
                      right: 60,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: statusColor, width: 2),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.zoom_in_rounded, color: statusColor, size: 18),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Detected Editing Noise Around ₹${record.amount.toStringAsFixed(0)}',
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
                          flag.startsWith('CLEAN') || flag.startsWith('UNIFORM') || flag.startsWith('VALID')
                              ? Icons.check_circle_outline_rounded
                              : Icons.error_outline_rounded,
                          color: flag.startsWith('CLEAN') || flag.startsWith('UNIFORM') || flag.startsWith('VALID')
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
