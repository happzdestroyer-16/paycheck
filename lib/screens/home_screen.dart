import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/database_helper.dart';
import '../services/ocr_service.dart';
import '../services/tamper_detector.dart';
import 'analysis_result_screen.dart';
import 'camera_capture_screen.dart';
import 'history_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ImagePicker _picker = ImagePicker();
  bool _isPickingImage = false;
  Map<String, int> _stats = {
    'total': 0,
    'verified': 0,
    'suspicious': 0,
    'duplicate': 0,
    'highRisk': 0,
  };
  bool _isLoading = false;
  TamperAnalysisResult? _lastAnalysis;

  @override
  void initState() {
    super.initState();
    _loadStats();
    _initTamperDetector();
  }

  Future<void> _initTamperDetector() async {
    try {
      await TamperDetector.instance.initialize();
    } catch (e) {
      debugPrint('[HomeScreen] TamperDetector initialization skipped: $e');
    }
  }

  Future<void> _loadStats() async {
    try {
      final stats = await DatabaseHelper.instance.getStats();
      if (!mounted) return;
      setState(() {
        _stats = stats;
      });
    } catch (e) {
      debugPrint('[HomeScreen] stats load failed: $e');
    }
  }

  Future<void> _openCameraCapture() async {
    try {
      final XFile? picture = await Navigator.push<XFile>(
        context,
        MaterialPageRoute(builder: (context) => const CameraCaptureScreen()),
      );

      if (picture == null) return;

      setState(() => _isLoading = true);

      final File? imageFile = kIsWeb ? null : File(picture.path);
      final ocrResult = await OcrService.processImageFile(imageFile);

      final analysis = await TamperDetector.analyzeTransaction(
        ocrResult: ocrResult,
        imagePath: picture.path,
      );

      await DatabaseHelper.instance.insertTransaction(analysis.record);
      await _loadStats();

      setState(() {
        _lastAnalysis = analysis;
        _isLoading = false;
      });

      if (!mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => AnalysisResultScreen(
            analysisResult: analysis,
            rawOcrText: ocrResult.rawText,
          ),
        ),
      ).then((_) => _loadStats());
    } catch (e) {
      setState(() => _isLoading = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error capturing camera image: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _pickAndAnalyzeGallery() async {
    if (_isPickingImage) return;
    _isPickingImage = true;

    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
      );

      if (pickedFile == null) return;

      setState(() => _isLoading = true);

      final File? imageFile = kIsWeb ? null : File(pickedFile.path);
      final ocrResult = await OcrService.processImageFile(imageFile);

      final analysis = await TamperDetector.analyzeTransaction(
        ocrResult: ocrResult,
        imagePath: pickedFile.path,
      );

      await DatabaseHelper.instance.insertTransaction(analysis.record);
      await _loadStats();

      setState(() {
        _lastAnalysis = analysis;
        _isLoading = false;
      });

      if (!mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => AnalysisResultScreen(
            analysisResult: analysis,
            rawOcrText: ocrResult.rawText,
          ),
        ),
      ).then((_) => _loadStats());
    } catch (e) {
      setState(() => _isLoading = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error analyzing gallery image: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      _isPickingImage = false;
    }
  }

  void _navigateToHistory(String filterKey) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => HistoryScreen(initialFilter: filterKey),
      ),
    ).then((_) => _loadStats());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A), // Dark slate fintech background
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E293B),
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF6366F1).withOpacity(0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.verified_user_rounded, color: Color(0xFF6366F1), size: 24),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pay Check 2.0',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                ),
                Text(
                  'CIE Fintech Fraud Shield',
                  style: TextStyle(color: Colors.grey.shade400, fontSize: 11),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.history_rounded, color: Colors.white),
            tooltip: 'All Transaction History',
            onPressed: () => _navigateToHistory('ALL'),
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.grey),
            tooltip: 'Refresh Stats',
            onPressed: _loadStats,
          ),
        ],
      ),
      body: _isLoading
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(color: Color(0xFF6366F1)),
                  const SizedBox(height: 20),
                  const Text(
                    'Scanning Screenshot & Extracting OCR...',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Analyzing UTR, Amount, & Tamper Signatures',
                    style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
                  ),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Merchant Security Shield Header Banner
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFF1E293B),
                          const Color(0xFF334155).withOpacity(0.8),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF6366F1).withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        const CircleAvatar(
                          backgroundColor: Color(0xFF10B981),
                          radius: 18,
                          child: Icon(Icons.shield_rounded, color: Colors.white, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Merchant Protection Active',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                'OCR Text + Tamper Detection + Duplicate UTR Guard',
                                style: TextStyle(color: Colors.grey.shade400, fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Scanner Action Buttons
                  const Text(
                    'Scan Payment Screenshot',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF6366F1),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.camera_alt_rounded, color: Colors.white),
                          label: const Text(
                            'Camera Scan',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                          onPressed: _openCameraCapture,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF334155),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(Icons.photo_library_rounded, color: Colors.white),
                          label: const Text(
                            'Upload Gallery',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                          onPressed: _pickAndAnalyzeGallery,
                        ),
                      ),
                    ],
                  ),

                  if (_lastAnalysis?.mlResult != null) ...[
                    const SizedBox(height: 16),
                    _buildLatestTriageCard(_lastAnalysis!),
                  ],

                  const SizedBox(height: 28),

                  // Categories & History Section
                  const Text(
                    '📁 Scan Categories & History',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tap any category to view stored records and history:',
                    style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
                  ),
                  const SizedBox(height: 14),

                  // Category Cards
                  _buildCategoryCard(
                    title: 'Verified Transactions',
                    subtitle: 'Genuine payment proofs approved',
                    count: _stats['verified'] ?? 0,
                    icon: Icons.check_circle_rounded,
                    color: const Color(0xFF10B981),
                    filterKey: 'VERIFIED',
                  ),
                  const SizedBox(height: 10),
                  _buildCategoryCard(
                    title: 'Duplicate Receipts',
                    subtitle: 'Re-submitted UTRs blocked',
                    count: _stats['duplicate'] ?? 0,
                    icon: Icons.copy_rounded,
                    color: const Color(0xFFEF4444),
                    filterKey: 'DUPLICATE',
                  ),
                  const SizedBox(height: 10),
                  _buildCategoryCard(
                    title: 'Fake / Edited Screenshots',
                    subtitle: 'Tampered amounts & font mismatches',
                    count: _stats['suspicious'] ?? 0,
                    icon: Icons.warning_amber_rounded,
                    color: const Color(0xFFF59E0B),
                    filterKey: 'SUSPICIOUS',
                  ),
                  const SizedBox(height: 10),
                  _buildCategoryCard(
                    title: 'AI Generated Receipts',
                    subtitle: 'Spoofed templates & fake APK proofs',
                    count: _stats['highRisk'] ?? 0,
                    icon: Icons.gpp_bad_rounded,
                    color: const Color(0xFFDC2626),
                    filterKey: 'AI_GENERATED',
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
    );
  }

  Widget _buildCategoryCard({
    required String title,
    required String subtitle,
    required int count,
    required IconData icon,
    required Color color,
    required String filterKey,
  }) {
    return InkWell(
      onTap: () => _navigateToHistory(filterKey),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.4)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withOpacity(0.2),
              radius: 24,
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: color.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.arrow_forward_ios_rounded, color: Colors.grey, size: 14),
          ],
        ),
      ),
    );
  }

  Widget _buildLatestTriageCard(TamperAnalysisResult analysis) {
    final ml = analysis.mlResult!;
    final isVerified = ml.isVerifiedLayout;
    final badgeColor =
        isVerified ? const Color(0xFF10B981) : const Color(0xFFF59E0B);
    final confidencePct = (ml.confidence * 100).toStringAsFixed(1);
    final imagePath = analysis.record.imagePath;

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => AnalysisResultScreen(analysisResult: analysis),
          ),
        ).then((_) => _loadStats());
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: badgeColor.withValues(alpha: 0.45)),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: !kIsWeb && imagePath.isNotEmpty && File(imagePath).existsSync()
                  ? Image.file(
                      File(imagePath),
                      width: 52,
                      height: 52,
                      fit: BoxFit.cover,
                    )
                  : Container(
                      width: 52,
                      height: 52,
                      color: const Color(0xFF0F172A),
                      child: Icon(Icons.receipt_long_rounded, color: badgeColor),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: badgeColor.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isVerified
                              ? Icons.verified_rounded
                              : Icons.warning_amber_rounded,
                          color: badgeColor,
                          size: 14,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          ml.triageLabel,
                          style: TextStyle(
                            color: badgeColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Confidence: $confidencePct% • ${ml.predictedClass}',
                    style: TextStyle(
                      color: Colors.grey.shade300,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              color: Colors.grey,
              size: 14,
            ),
          ],
        ),
      ),
    );
  }
}
