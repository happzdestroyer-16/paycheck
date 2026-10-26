import '../models/transaction_record.dart';

class SampleScamScenario {
  final String title;
  final String subtitle;
  final String description;
  final TransactionRecord record;
  final String iconAsset;

  SampleScamScenario({
    required this.title,
    required this.subtitle,
    required this.description,
    required this.record,
    required this.iconAsset,
  });
}

class SampleData {
  static List<SampleScamScenario> getScenarios() {
    return [
      SampleScamScenario(
        title: 'Authentic GPay Receipt',
        subtitle: 'Genuine ₹450 Payment',
        description: 'Valid 12-digit bank UTR, clean font rendering, consistent metadata.',
        iconAsset: 'assets/gpay.png',
        record: TransactionRecord(
          transactionId: '412389012345',
          amount: 450.0,
          date: '29 Mar 2026, 02:30 PM',
          senderName: 'Rahul Kumar',
          receiverName: 'Ganesh Kirana Store',
          paymentApp: 'Google Pay',
          riskScore: 5.0,
          status: VerificationStatus.verified,
          tamperFlags: [
            'CLEAN_METADATA: Authentic Android screenshot EXIF header',
            'VALID_UTR: Standard 12-digit Bank UTR (412389012345)',
            'UNIFORM_FONT: Clean text alignment and pixel noise distribution',
          ],
          imagePath: 'sample_gpay_authentic.png',
        ),
      ),
      SampleScamScenario(
        title: 'Edited Paytm Screenshot',
        subtitle: 'Tampered Amount (₹50 → ₹5,000)',
        description: 'Photoshop text overlay on payment amount with font & contrast mismatch.',
        iconAsset: 'assets/paytm.png',
        record: TransactionRecord(
          transactionId: '429182374910',
          amount: 5000.0,
          date: '29 Mar 2026, 01:15 PM',
          senderName: 'Vikas Sharma',
          receiverName: 'Ganesh Kirana Store',
          paymentApp: 'Paytm',
          riskScore: 68.0,
          status: VerificationStatus.suspicious,
          tamperFlags: [
            'FONT_MISMATCH: Inconsistent font weight and anti-aliasing on "₹5,000" digits',
            'BACKGROUND_NOISE: High uneven pixel noise surrounding the amount region',
            'CONTRAST_ANOMALY: Text outline gradient differs from Paytm header standard',
          ],
          imagePath: 'sample_paytm_edited.png',
        ),
      ),
      SampleScamScenario(
        title: 'Duplicate Reused Screenshot',
        subtitle: 'Re-submitted Old UTR (₹1,200)',
        description: 'Customer re-sent an old payment receipt that was already claimed.',
        iconAsset: 'assets/phonepe.png',
        record: TransactionRecord(
          transactionId: '412389012345', // Matches Sample 1 UTR
          amount: 1200.0,
          date: '29 Mar 2026, 03:10 PM',
          senderName: 'Amit Verma',
          receiverName: 'Ganesh Kirana Store',
          paymentApp: 'PhonePe',
          riskScore: 92.0,
          status: VerificationStatus.duplicate,
          tamperFlags: [
            'DUPLICATE_REC: Reused UTR (412389012345) already recorded in DB history',
            'TIMESTAMP_MISMATCH: Payment timestamp differs from initial scan log',
            'REUSED_CLAIM: Customer attempting duplicate payment verification',
          ],
          imagePath: 'sample_phonepe_duplicate.png',
        ),
      ),
      SampleScamScenario(
        title: 'AI Generated Fake Receipt',
        subtitle: 'Spoofed Fake APK Template (₹12,500)',
        description: 'Generated via fake payment APK with invalid 5-digit UTR and synthetic background.',
        iconAsset: 'assets/bhim.png',
        record: TransactionRecord(
          transactionId: '98765',
          amount: 12500.0,
          date: '29 Mar 2026, 04:00 PM',
          senderName: 'Unknown User',
          receiverName: 'Ganesh Kirana Store',
          paymentApp: 'BHIM UPI',
          riskScore: 96.0,
          status: VerificationStatus.highRisk,
          tamperFlags: [
            'AI_TEMPLATE: Synthetic background pattern and logo layout mismatch',
            'INVALID_UTR: 5-digit UTR violates 12-digit Indian Bank standard',
            'MISSING_EXIF: Missing mobile hardware signature and display DPI metadata',
            'SYNTHETIC_FONT: Computer generated vector font rendering detected',
          ],
          imagePath: 'sample_bhim_fake.png',
        ),
      ),
    ];
  }
}
