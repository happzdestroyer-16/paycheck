import 'package:flutter/material.dart';
import '../models/transaction_record.dart';
import '../services/database_helper.dart';
import '../services/tamper_detector.dart';
import 'analysis_result_screen.dart';

class HistoryScreen extends StatefulWidget {
  final String? initialFilter;

  const HistoryScreen({super.key, this.initialFilter});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<TransactionRecord> _records = [];
  List<TransactionRecord> _filteredRecords = [];
  bool _isLoading = true;
  String _searchQuery = '';
  late String _selectedFilter;

  @override
  void initState() {
    super.initState();
    _selectedFilter = widget.initialFilter ?? 'ALL';
    _fetchHistory();
  }

  Future<void> _fetchHistory() async {
    setState(() => _isLoading = true);
    final history = await DatabaseHelper.instance.getAllTransactions();
    setState(() {
      _records = history;
      _applyFilter();
      _isLoading = false;
    });
  }

  void _applyFilter() {
    setState(() {
      _filteredRecords = _records.where((r) {
        final matchesSearch = r.transactionId.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            r.senderName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            r.paymentApp.toLowerCase().contains(_searchQuery.toLowerCase());

        if (!matchesSearch) return false;

        if (_selectedFilter == 'ALL') return true;
        if (_selectedFilter == 'VERIFIED') return r.status == VerificationStatus.verified;
        if (_selectedFilter == 'SUSPICIOUS') return r.status == VerificationStatus.suspicious;
        if (_selectedFilter == 'DUPLICATE') return r.status == VerificationStatus.duplicate;
        if (_selectedFilter == 'AI_GENERATED') return r.status == VerificationStatus.highRisk;

        return true;
      }).toList();
    });
  }

  Future<void> _deleteRecord(int id) async {
    await DatabaseHelper.instance.deleteTransaction(id);
    _fetchHistory();
  }

  Future<void> _clearHistory() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('Clear Transaction History?', style: TextStyle(color: Colors.white)),
        content: const Text('This will delete all saved scan logs from local database.',
            style: TextStyle(color: Colors.grey)),
        actions: [
          TextButton(
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            onPressed: () => Navigator.pop(ctx, false),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            child: const Text('Clear All', style: TextStyle(color: Colors.white)),
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await DatabaseHelper.instance.clearAll();
      _fetchHistory();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E293B),
        elevation: 0,
        title: Text('${_selectedFilter == 'ALL' ? 'All' : _selectedFilter} Scan History',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_sweep_rounded, color: Color(0xFFEF4444)),
            tooltip: 'Clear All History',
            onPressed: _records.isEmpty ? null : _clearHistory,
          ),
        ],
      ),
      body: Column(
        children: [
          // Search & Filter Header
          Container(
            color: const Color(0xFF1E293B),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              children: [
                TextField(
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Search by UTR, Name, or Payment App...',
                    hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
                    prefixIcon: const Icon(Icons.search_rounded, color: Colors.grey),
                    filled: true,
                    fillColor: const Color(0xFF0F172A),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onChanged: (val) {
                    _searchQuery = val;
                    _applyFilter();
                  },
                ),
                const SizedBox(height: 10),

                // Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildFilterChip('ALL', 'All Scans'),
                      const SizedBox(width: 8),
                      _buildFilterChip('VERIFIED', 'Verified'),
                      const SizedBox(width: 8),
                      _buildFilterChip('DUPLICATE', 'Duplicate'),
                      const SizedBox(width: 8),
                      _buildFilterChip('SUSPICIOUS', 'Fake / Edited'),
                      const SizedBox(width: 8),
                      _buildFilterChip('AI_GENERATED', 'AI Generated'),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Transactions List View
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: Color(0xFF6366F1)))
                : _filteredRecords.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.history_toggle_off_rounded, size: 56, color: Colors.grey.shade600),
                            const SizedBox(height: 12),
                            Text(
                              'No Scans Found in this Category',
                              style: TextStyle(color: Colors.grey.shade400, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _filteredRecords.length,
                        separatorBuilder: (context, index) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final item = _filteredRecords[index];
                          Color statusColor;
                          switch (item.status) {
                            case VerificationStatus.verified:
                              statusColor = const Color(0xFF10B981);
                              break;
                            case VerificationStatus.suspicious:
                              statusColor = const Color(0xFFF59E0B);
                              break;
                            case VerificationStatus.pending:
                              statusColor = const Color(0xFFF59E0B);
                              break;
                            case VerificationStatus.duplicate:
                            case VerificationStatus.highRisk:
                              statusColor = const Color(0xFFEF4444);
                              break;
                          }

                          return InkWell(
                            onTap: () {
                              final analysis = TamperAnalysisResult(
                                record: item,
                                isDuplicate: item.status == VerificationStatus.duplicate,
                                riskBreakdown: {},
                              );
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => AnalysisResultScreen(
                                    analysisResult: analysis,
                                  ),
                                ),
                              );
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1E293B),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: statusColor.withOpacity(0.3)),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: statusColor.withOpacity(0.2),
                                    radius: 20,
                                    child: Icon(
                                      item.status == VerificationStatus.verified
                                          ? Icons.check_circle_outline_rounded
                                          : Icons.warning_amber_rounded,
                                      color: statusColor,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Text(
                                              '₹ ${item.amount.toStringAsFixed(2)}',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16,
                                              ),
                                            ),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: statusColor.withOpacity(0.15),
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                item.status.displayName,
                                                style: TextStyle(
                                                  color: statusColor,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'UTR: ${item.transactionId} • ${item.paymentApp}',
                                          style: TextStyle(color: Colors.grey.shade300, fontSize: 12),
                                        ),
                                        Text(
                                          item.date,
                                          style: TextStyle(color: Colors.grey.shade400, fontSize: 11),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (item.id != null)
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline_rounded, color: Colors.grey, size: 18),
                                      onPressed: () => _deleteRecord(item.id!),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String filterKey, String label) {
    final isSelected = _selectedFilter == filterKey;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          color: isSelected ? Colors.white : Colors.grey.shade400,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          fontSize: 12,
        ),
      ),
      selected: isSelected,
      selectedColor: const Color(0xFF6366F1),
      backgroundColor: const Color(0xFF0F172A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      onSelected: (bool selected) {
        if (selected) {
          setState(() {
            _selectedFilter = filterKey;
            _applyFilter();
          });
        }
      },
    );
  }
}
