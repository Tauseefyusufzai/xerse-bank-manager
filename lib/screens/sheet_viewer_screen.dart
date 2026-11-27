import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/transaction.dart';
import '../services/spreadsheet_service.dart';
import '../widgets/group_modal.dart';

class SheetViewerScreen extends StatefulWidget {
  final List<ParsedTransaction> transactions;
  final VoidCallback onRefresh;
  final bool isScanning;
  final Function(ParsedTransaction)? onDeleteTransaction;
  final Function(ParsedTransaction)? onUpdateTransaction;

  const SheetViewerScreen({
    super.key,
    required this.transactions,
    required this.onRefresh,
    this.isScanning = false,
    this.onDeleteTransaction,
    this.onUpdateTransaction,
  });

  @override
  State<SheetViewerScreen> createState() => _SheetViewerScreenState();
}

class _SheetViewerScreenState extends State<SheetViewerScreen> {
  String _searchQuery = '';
  String _selectedBank = 'All';
  String _selectedType = 'All'; // 'All', 'Debit', 'Credit'
  bool _sortNewestFirst = true;
  bool _isExporting = false;

  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<ParsedTransaction> get _filteredTransactions {
    return widget.transactions.where((tx) {
      // Bank filter
      if (_selectedBank != 'All') {
        if (!tx.bankName.toLowerCase().contains(_selectedBank.toLowerCase())) {
          return false;
        }
      }

      // Type filter
      if (_selectedType != 'All') {
        if (tx.type.toLowerCase() != _selectedType.toLowerCase()) {
          return false;
        }
      }

      // Search query
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final match = tx.merchant.toLowerCase().contains(q) ||
            tx.bankName.toLowerCase().contains(q) ||
            tx.accountNumber.toLowerCase().contains(q) ||
            tx.sender.toLowerCase().contains(q) ||
            tx.amount.toString().contains(q) ||
            tx.rawBody.toLowerCase().contains(q);
        if (!match) return false;
      }

      return true;
    }).toList()
      ..sort((a, b) => _sortNewestFirst
          ? b.timestamp.compareTo(a.timestamp)
          : a.timestamp.compareTo(b.timestamp));
  }

  List<String> get _availableBanks {
    final banks = widget.transactions.map((t) => t.bankName).toSet().toList();
    banks.sort();
    return ['All', ...banks];
  }

  Future<void> _handleExport() async {
    final listToExport = _filteredTransactions;
    if (listToExport.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No transactions to export in the current view.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isExporting = true);

    try {
      final box = context.findRenderObject() as RenderBox?;
      final origin = box != null ? box.localToGlobal(Offset.zero) & box.size : null;

      await SpreadsheetService.exportAndShare(
        listToExport,
        sharePositionOrigin: origin,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Exported ${listToExport.length} transactions to CSV spreadsheet!',
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Export error: $e'),
            backgroundColor: const Color(0xFFE11D48),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  void _showRowDetail(ParsedTransaction tx, int index) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 14,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF312E81).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Row #$index',
                    style: const TextStyle(
                      color: Color(0xFF312E81),
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: tx.type.toLowerCase() == 'debit'
                        ? const Color(0xFFFFE4E6)
                        : const Color(0xFFD1FAE5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    tx.type.toUpperCase(),
                    style: TextStyle(
                      color: tx.type.toLowerCase() == 'debit'
                          ? const Color(0xFFE11D48)
                          : const Color(0xFF059669),
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              '₹${tx.amount.toStringAsFixed(2)}',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w900,
                color: tx.type.toLowerCase() == 'debit'
                    ? const Color(0xFFE11D48)
                    : const Color(0xFF059669),
              ),
            ),
            const SizedBox(height: 16),
            _buildDetailRow('Bank', tx.bankName),
            _buildDetailRow('Account', tx.account),
            _buildDetailRow('Account No', tx.accountNumber),
            _buildDetailRow('Payee / Info', tx.merchant),
            _buildDetailRow('Group / Label', tx.group ?? 'Untagged'),
            _buildDetailRow(
              'Timestamp',
              DateFormat('dd MMM yyyy, hh:mm:ss a').format(tx.timestamp),
            ),
            _buildDetailRow('SMS Sender', tx.sender),
            const SizedBox(height: 14),
            const Text(
              'Raw SMS Body:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black87),
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: SelectableText(
                tx.rawBody,
                style: const TextStyle(fontSize: 12, fontFamily: 'monospace', color: Color(0xFF334155)),
              ),
            ),
            const SizedBox(height: 16),
            // Assign to Group Button
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  GroupModal.showAssignGroupSheet(
                    context,
                    transaction: tx,
                    allTransactions: widget.transactions,
                    onTransactionUpdated: (updated) {
                      widget.onUpdateTransaction?.call(updated);
                      setState(() {});
                    },
                  );
                },
                icon: const Icon(Icons.drive_file_move_outline, size: 18, color: Color(0xFF4338CA)),
                label: Text(
                  tx.group != null ? 'Change Group ("${tx.group}")' : 'Assign to Group (e.g. Marriage, Trip)',
                  style: const TextStyle(color: Color(0xFF4338CA), fontWeight: FontWeight.bold),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFC7D2FE)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(height: 10),
            // Delete and Export row
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      final confirmed = await _showDeleteConfirmDialog(context, tx);
                      if (confirmed && widget.onDeleteTransaction != null) {
                        widget.onDeleteTransaction!(tx);
                        setState(() {});
                      }
                    },
                    icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFE11D48), size: 18),
                    label: const Text('Delete Row', style: TextStyle(color: Color(0xFFE11D48))),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFFECDD3)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      SpreadsheetService.exportAndShare([tx]);
                    },
                    icon: const Icon(Icons.file_upload_outlined, size: 18),
                    label: const Text('Export CSV'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  ),
);
}

  Future<bool> _showDeleteConfirmDialog(BuildContext context, ParsedTransaction tx) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.delete_forever_rounded, color: Color(0xFFE11D48)),
            SizedBox(width: 8),
            Expanded(child: Text('Delete Transaction?')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Are you sure you want to permanently delete this row from your spreadsheet and records?',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '₹${tx.amount.toStringAsFixed(2)} • ${tx.type}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: tx.type == 'Debit' ? Colors.red.shade700 : Colors.green.shade700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('Merchant: ${tx.merchant}', style: const TextStyle(fontSize: 12)),
                  Text('Bank: ${tx.bankName} (${tx.accountNumber})', style: const TextStyle(fontSize: 12)),
                  Text(
                    'Date: ${DateFormat('dd MMM yyyy, hh:mm a').format(tx.timestamp)}',
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE11D48),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(color: Color(0xFF64748B), fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF0F172A)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredTransactions;

    // Totals for the current spreadsheet view
    double totalDebit = 0.0;
    double totalCredit = 0.0;
    for (var tx in filtered) {
      if (tx.type.toLowerCase() == 'debit') {
        totalDebit += tx.amount;
      } else {
        totalCredit += tx.amount;
      }
    }
    final netCash = totalCredit - totalDebit;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Column(
        children: [
          // Top Control Panel & Metrics
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              children: [
                // Header Row with Export and Status
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEF2FF),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.table_chart_rounded, color: Color(0xFF4338CA), size: 22),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'In-App Spreadsheet',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          Text(
                            '${filtered.length} row${filtered.length == 1 ? "" : "s"} • Auto-generated locally',
                            style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Prominent Export Button
                    ElevatedButton.icon(
                      onPressed: _isExporting ? null : _handleExport,
                      icon: _isExporting
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.file_upload_outlined, size: 16),
                      label: Text(_isExporting ? 'Exporting...' : 'Export CSV'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF10B981), // Emerald
                        foregroundColor: Colors.white,
                        elevation: 1,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Search Bar
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search merchant, bank, amount, account...',
                    hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                    prefixIcon: const Icon(Icons.search, size: 20, color: Color(0xFF64748B)),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFFF1F5F9),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onChanged: (val) => setState(() => _searchQuery = val),
                ),
                const SizedBox(height: 10),

                // Filters Row: Bank, Type, Sort
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      // Bank Filter Dropdown
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _selectedBank,
                            icon: const Icon(Icons.keyboard_arrow_down, size: 18),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF334155),
                            ),
                            items: _availableBanks.map((b) {
                              return DropdownMenuItem(value: b, child: Text(b));
                            }).toList(),
                            onChanged: (v) => setState(() => _selectedBank = v ?? 'All'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Type Filter Pills
                      _buildFilterChip('All', _selectedType == 'All', () {
                        setState(() => _selectedType = 'All');
                      }),
                      const SizedBox(width: 6),
                      _buildFilterChip('Debited Only', _selectedType == 'Debit', () {
                        setState(() => _selectedType = 'Debit');
                      }),
                      const SizedBox(width: 6),
                      _buildFilterChip('Credited Only', _selectedType == 'Credit', () {
                        setState(() => _selectedType = 'Credit');
                      }),
                      const SizedBox(width: 8),

                      // Sort Order Button
                      ActionChip(
                        avatar: Icon(
                          _sortNewestFirst ? Icons.south_rounded : Icons.north_rounded,
                          size: 14,
                          color: const Color(0xFF4338CA),
                        ),
                        label: Text(
                          _sortNewestFirst ? 'Newest' : 'Oldest',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                        onPressed: () => setState(() => _sortNewestFirst = !_sortNewestFirst),
                        backgroundColor: const Color(0xFFEEF2FF),
                        side: BorderSide.none,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Mini Spreadsheet KPI Metric Strip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: const BoxDecoration(
              color: Color(0xFF0F172A), // Midnight Navy
              border: Border(bottom: BorderSide(color: Color(0xFF334155), width: 1)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _buildSheetMetric(
                    'ROWS',
                    '${filtered.length}',
                    Colors.white70,
                  ),
                ),
                Container(width: 1, height: 26, color: Colors.white24),
                Expanded(
                  child: _buildSheetMetric(
                    'TOTAL DEBIT',
                    '₹${totalDebit.toStringAsFixed(0)}',
                    const Color(0xFFFB7185), // Soft Rose
                  ),
                ),
                Container(width: 1, height: 26, color: Colors.white24),
                Expanded(
                  child: _buildSheetMetric(
                    'TOTAL CREDIT',
                    '₹${totalCredit.toStringAsFixed(0)}',
                    const Color(0xFF34D399), // Soft Emerald
                  ),
                ),
                Container(width: 1, height: 26, color: Colors.white24),
                Expanded(
                  child: _buildSheetMetric(
                    'NET FLOW',
                    '${netCash >= 0 ? "+" : ""}₹${netCash.toStringAsFixed(0)}',
                    netCash >= 0 ? const Color(0xFF6EE7B7) : const Color(0xFFFCA5A5),
                  ),
                ),
              ],
            ),
          ),

          // Spreadsheet Interactive Grid
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.table_rows_outlined, size: 64, color: Colors.grey.shade400),
                        const SizedBox(height: 14),
                        const Text(
                          'No transactions match your filter',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Scan SMS or change your search filter to populate the spreadsheet.',
                          style: TextStyle(color: Colors.grey, fontSize: 13),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: widget.onRefresh,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Scan Inbox Now'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF4338CA),
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  )
                : Scrollbar(
                    thumbVisibility: true,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.vertical,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minWidth: MediaQuery.of(context).size.width,
                          ),
                          child: DataTable(
                            headingRowColor: WidgetStateProperty.all(const Color(0xFF1E293B)),
                            headingTextStyle: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              letterSpacing: 0.3,
                            ),
                            columnSpacing: 18,
                            horizontalMargin: 14,
                            showCheckboxColumn: false,
                            border: TableBorder.all(
                              color: const Color(0xFFE2E8F0),
                              width: 1,
                            ),
                            columns: const [
                              DataColumn(label: Text('#', textAlign: TextAlign.center)),
                              DataColumn(label: Text('DATE & TIME')),
                              DataColumn(label: Text('BANK')),
                              DataColumn(label: Text('ACCOUNT')),
                              DataColumn(label: Text('TYPE')),
                              DataColumn(label: Text('AMOUNT (₹)', textAlign: TextAlign.right)),
                              DataColumn(label: Text('PAYEE / DETAILS')),
                              DataColumn(label: Text('SENDER')),
                            ],
                            rows: [
                              ...filtered.asMap().entries.map((entry) {
                                final index = entry.key + 1;
                                final tx = entry.value;
                                final isDebit = tx.type.toLowerCase() == 'debit';
                                final isEven = entry.key % 2 == 0;

                                return DataRow(
                                  color: WidgetStateProperty.resolveWith<Color?>((states) {
                                    if (states.contains(WidgetState.hovered) ||
                                        states.contains(WidgetState.pressed)) {
                                      return const Color(0xFFEEF2FF);
                                    }
                                    return isEven ? Colors.white : const Color(0xFFF8FAFC);
                                  }),
                                  onSelectChanged: (_) => _showRowDetail(tx, index),
                                  cells: [
                                    DataCell(
                                      Text(
                                        '$index',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        DateFormat('dd/MM/yy HH:mm').format(tx.timestamp),
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                                      ),
                                    ),
                                    DataCell(
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 8,
                                            height: 8,
                                            decoration: BoxDecoration(
                                              color: tx.bankColor,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            tx.bankName,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        tx.accountNumber,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontFamily: 'monospace',
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: isDebit
                                              ? const Color(0xFFFFE4E6)
                                              : const Color(0xFFD1FAE5),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          tx.type.toUpperCase(),
                                          style: TextStyle(
                                            color: isDebit
                                                ? const Color(0xFFE11D48)
                                                : const Color(0xFF059669),
                                            fontWeight: FontWeight.bold,
                                            fontSize: 10,
                                          ),
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        '₹${tx.amount.toStringAsFixed(2)}',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                          color: isDebit
                                              ? const Color(0xFFBE123C)
                                              : const Color(0xFF047857),
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      ConstrainedBox(
                                        constraints: const BoxConstraints(maxWidth: 150),
                                        child: Text(
                                          tx.merchant,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        tx.sender,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              }),

                              // Spreadsheet Summary Row
                              DataRow(
                                color: WidgetStateProperty.all(const Color(0xFFF1F5F9)),
                                cells: [
                                  const DataCell(
                                    Text('TOTAL', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 11)),
                                  ),
                                  DataCell(
                                    Text(
                                      '${filtered.length} entries',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                                    ),
                                  ),
                                  const DataCell(Text('-')),
                                  const DataCell(Text('-')),
                                  const DataCell(Text('-')),
                                  DataCell(
                                    Text(
                                      'Debit: ₹${totalDebit.toStringAsFixed(0)}\nCredit: ₹${totalCredit.toStringAsFixed(0)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 11,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Text(
                                      'Net: ${netCash >= 0 ? "+" : ""}₹${netCash.toStringAsFixed(2)}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 11,
                                        color: netCash >= 0 ? const Color(0xFF047857) : const Color(0xFFBE123C),
                                      ),
                                    ),
                                  ),
                                  const DataCell(Text('-')),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
          ),

          // Bottom Quick Export & Share Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  offset: const Offset(0, -3),
                  blurRadius: 8,
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Direct File Export',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                      ),
                      Text(
                        'Exports compatible with Excel, Sheets, WhatsApp',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  flex: 2,
                  fit: FlexFit.loose,
                  child: ElevatedButton.icon(
                    onPressed: _isExporting ? null : _handleExport,
                    icon: const Icon(Icons.share_rounded, size: 16),
                    label: const Text(
                      'Share Sheet',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF312E81), // Deep Indigo
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF4338CA) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : const Color(0xFF475569),
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildSheetMetric(String title, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 9,
              color: Color(0xFF94A3B8),
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
