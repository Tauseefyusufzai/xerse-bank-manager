import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/transaction.dart';
import '../services/storage_service.dart';
import '../services/spreadsheet_service.dart';

class GroupModal {
  static IconData getGroupIcon(String groupName) {
    final lower = groupName.toLowerCase();
    if (lower.contains('marr') || lower.contains('wedding')) return Icons.favorite_rounded;
    if (lower.contains('trip') || lower.contains('travel') || lower.contains('tour') || lower.contains('vacation')) {
      return Icons.flight_takeoff_rounded;
    }
    if (lower.contains('shop')) return Icons.shopping_bag_rounded;
    if (lower.contains('food') || lower.contains('din') || lower.contains('restaur')) return Icons.restaurant_rounded;
    if (lower.contains('medic') || lower.contains('health') || lower.contains('doctor')) {
      return Icons.local_hospital_rounded;
    }
    if (lower.contains('home') || lower.contains('rent') || lower.contains('house')) return Icons.home_rounded;
    if (lower.contains('fuel') || lower.contains('petrol') || lower.contains('diesel')) {
      return Icons.local_gas_station_rounded;
    }
    if (lower.contains('groc')) return Icons.local_grocery_store_rounded;
    if (lower.contains('gift')) return Icons.card_giftcard_rounded;
    if (lower.contains('party') || lower.contains('event')) return Icons.celebration_rounded;
    if (lower.contains('car') || lower.contains('bike')) return Icons.directions_car_rounded;
    if (lower.contains('bill') || lower.contains('util')) return Icons.receipt_long_rounded;
    return Icons.label_rounded;
  }

  static Color getGroupColor(String groupName) {
    final lower = groupName.toLowerCase();
    if (lower.contains('marr') || lower.contains('wedding')) return const Color(0xFFE11D48); // Rose
    if (lower.contains('trip') || lower.contains('travel') || lower.contains('tour') || lower.contains('vacation')) {
      return const Color(0xFF0284C7); // Sky Blue
    }
    if (lower.contains('shop')) return const Color(0xFF7C3AED); // Violet
    if (lower.contains('food') || lower.contains('din')) return const Color(0xFFEA580C); // Orange
    if (lower.contains('medic') || lower.contains('health')) return const Color(0xFFDC2626); // Red
    if (lower.contains('home') || lower.contains('house')) return const Color(0xFF0D9488); // Teal
    if (lower.contains('fuel')) return const Color(0xFFD97706); // Amber
    if (lower.contains('groc')) return const Color(0xFF16A34A); // Green
    if (lower.contains('gift')) return const Color(0xFFDB2777); // Pink
    return const Color(0xFF4F46E5); // Indigo default
  }

  /// Show sheet to assign or change group for a specific transaction
  static Future<void> showAssignGroupSheet(
    BuildContext context, {
    required ParsedTransaction transaction,
    required List<ParsedTransaction> allTransactions,
    required Function(ParsedTransaction updated) onTransactionUpdated,
  }) async {
    final allGroups = await StorageService.loadGroups();

    if (!context.mounted) return;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return _AssignGroupSheet(
          transaction: transaction,
          allTransactions: allTransactions,
          initialGroups: allGroups,
          onTransactionUpdated: onTransactionUpdated,
        );
      },
    );
  }

  /// Show group details sheet with spending summary and all transactions
  static Future<void> showGroupDetailSheet(
    BuildContext context, {
    required String groupName,
    required List<ParsedTransaction> allTransactions,
    required Function(ParsedTransaction updated) onTransactionUpdated,
    required Function(ParsedTransaction deleted) onTransactionDeleted,
  }) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return _GroupDetailSheet(
          groupName: groupName,
          allTransactions: allTransactions,
          onTransactionUpdated: onTransactionUpdated,
          onTransactionDeleted: onTransactionDeleted,
        );
      },
    );
  }
}

class _AssignGroupSheet extends StatefulWidget {
  final ParsedTransaction transaction;
  final List<ParsedTransaction> allTransactions;
  final List<String> initialGroups;
  final Function(ParsedTransaction updated) onTransactionUpdated;

  const _AssignGroupSheet({
    required this.transaction,
    required this.allTransactions,
    required this.initialGroups,
    required this.onTransactionUpdated,
  });

  @override
  State<_AssignGroupSheet> createState() => _AssignGroupSheetState();
}

class _AssignGroupSheetState extends State<_AssignGroupSheet> {
  late List<String> _groups;
  final TextEditingController _newGroupController = TextEditingController();
  bool _isCreating = false;

  @override
  void initState() {
    super.initState();
    _groups = List.from(widget.initialGroups);
    // Ensure current transaction's group is present if non-null
    if (widget.transaction.group != null && !_groups.contains(widget.transaction.group)) {
      _groups.insert(0, widget.transaction.group!);
    }
  }

  @override
  void dispose() {
    _newGroupController.dispose();
    super.dispose();
  }

  Future<void> _createAndSelectGroup() async {
    final name = _newGroupController.text.trim();
    if (name.isEmpty) return;

    await StorageService.addGroup(name);
    if (!_groups.contains(name)) {
      setState(() {
        _groups.insert(0, name);
        _isCreating = false;
        _newGroupController.clear();
      });
    }

    _selectGroup(name);
  }

  void _selectGroup(String? groupName) {
    final updated = widget.transaction.copyWith(
      group: groupName,
      clearGroup: groupName == null,
    );
    widget.onTransactionUpdated(updated);
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          groupName == null
              ? '✓ Removed from group'
              : '✓ Moved to "$groupName" (₹${widget.transaction.amount.toStringAsFixed(widget.transaction.amount.truncateToDouble() == widget.transaction.amount ? 0 : 2)})',
        ),
        backgroundColor: const Color(0xFF312E81),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  double _getGroupSpent(String groupName) {
    return widget.allTransactions
        .where((t) => t.group?.toLowerCase() == groupName.toLowerCase() && t.type == 'Debit')
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  int _getGroupCount(String groupName) {
    return widget.allTransactions
        .where((t) => t.group?.toLowerCase() == groupName.toLowerCase())
        .length;
  }

  @override
  Widget build(BuildContext context) {
    final currentGroup = widget.transaction.group;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 14,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
          // Drag handle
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
          const SizedBox(height: 16),

          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Assign to Group / Label',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '₹${widget.transaction.amount.toStringAsFixed(2)} • ${widget.transaction.merchant}',
                      style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Quick Create New Group Toggle
          if (!_isCreating)
            InkWell(
              onTap: () => setState(() => _isCreating = true),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF2FF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFC7D2FE)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.add_circle_outline_rounded, color: Color(0xFF4338CA), size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Create Custom Group (e.g. Marriage, Trip, Goa)',
                        style: TextStyle(color: Color(0xFF4338CA), fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _newGroupController,
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: 'Enter group name (e.g. Marriage, Trip)...',
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFF4338CA)),
                      ),
                    ),
                    onSubmitted: (_) => _createAndSelectGroup(),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _createAndSelectGroup,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4338CA),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Add & Move'),
                ),
                IconButton(
                  icon: const Icon(Icons.cancel_outlined, size: 20),
                  onPressed: () => setState(() => _isCreating = false),
                ),
              ],
            ),
          const SizedBox(height: 14),

          // Remove from group option if currently grouped
          if (currentGroup != null) ...[
            OutlinedButton.icon(
              onPressed: () => _selectGroup(null),
              icon: const Icon(Icons.label_off_rounded, size: 18, color: Color(0xFFE11D48)),
              label: Text(
                'Remove from "$currentGroup" (Untag)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFFE11D48)),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFFFECDD3)),
                backgroundColor: const Color(0xFFFFF1F2),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                minimumSize: const Size(double.infinity, 42),
              ),
            ),
            const SizedBox(height: 12),
          ],

          const Text(
            'Select Group / Event Label:',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF475569)),
          ),
          const SizedBox(height: 8),

          // Groups list
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 280),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: _groups.length,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final group = _groups[index];
                final isSelected = currentGroup?.toLowerCase() == group.toLowerCase();
                final groupColor = GroupModal.getGroupColor(group);
                final groupIcon = GroupModal.getGroupIcon(group);
                final spent = _getGroupSpent(group);
                final count = _getGroupCount(group);

                return InkWell(
                  onTap: () => _selectGroup(group),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: isSelected ? groupColor.withValues(alpha: 0.1) : Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? groupColor : Colors.grey.shade200,
                        width: isSelected ? 1.8 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: groupColor.withValues(alpha: 0.15),
                          child: Icon(groupIcon, size: 18, color: groupColor),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                group,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: isSelected ? groupColor : const Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                count > 0
                                    ? 'Total Spent: ₹${spent.toStringAsFixed(spent.truncateToDouble() == spent ? 0 : 2)} • $count txns'
                                    : 'No transactions yet',
                                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                              ),
                            ],
                          ),
                        ),
                        if (isSelected)
                          Icon(Icons.check_circle_rounded, color: groupColor, size: 20)
                        else
                          Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.grey.shade400),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    ),
  ),
);
  }
}

class _GroupDetailSheet extends StatefulWidget {
  final String groupName;
  final List<ParsedTransaction> allTransactions;
  final Function(ParsedTransaction updated) onTransactionUpdated;
  final Function(ParsedTransaction deleted) onTransactionDeleted;

  const _GroupDetailSheet({
    required this.groupName,
    required this.allTransactions,
    required this.onTransactionUpdated,
    required this.onTransactionDeleted,
  });

  @override
  State<_GroupDetailSheet> createState() => _GroupDetailSheetState();
}

class _GroupDetailSheetState extends State<_GroupDetailSheet> {
  List<ParsedTransaction> get _groupTransactions {
    return widget.allTransactions
        .where((t) => t.group?.toLowerCase() == widget.groupName.toLowerCase())
        .toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  }

  double get _totalSpent {
    return _groupTransactions
        .where((t) => t.type == 'Debit')
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  double get _totalIncome {
    return _groupTransactions
        .where((t) => t.type == 'Credit')
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  @override
  Widget build(BuildContext context) {
    final txList = _groupTransactions;
    final totalSpent = _totalSpent;
    final totalIncome = _totalIncome;
    final groupColor = GroupModal.getGroupColor(widget.groupName);
    final groupIcon = GroupModal.getGroupIcon(widget.groupName);

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
          // Drag handle
          const SizedBox(height: 12),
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
          const SizedBox(height: 12),

          // Group Header Card
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [groupColor, groupColor.withValues(alpha: 0.82)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: groupColor.withValues(alpha: 0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: Colors.white.withValues(alpha: 0.25),
                              radius: 20,
                              child: Icon(groupIcon, color: Colors.white, size: 22),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.groupName,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    '${txList.length} total transactions',
                                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, color: Colors.white),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Expanded(
                          child: Column(
                            children: [
                              const Text('TOTAL SPENT', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 2),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '₹${totalSpent.toStringAsFixed(totalSpent.truncateToDouble() == totalSpent ? 0 : 2)}',
                                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(width: 1, height: 30, color: Colors.white30),
                        Expanded(
                          child: Column(
                            children: [
                              const Text('TOTAL CREDITED', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 2),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '₹${totalIncome.toStringAsFixed(totalIncome.truncateToDouble() == totalIncome ? 0 : 2)}',
                                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: txList.isEmpty
                          ? null
                          : () {
                              SpreadsheetService.exportAndShare(
                                txList,
                              );
                            },
                      icon: const Icon(Icons.file_upload_outlined, size: 18),
                      label: Text(
                        'Export ${widget.groupName} Spreadsheet (.CSV)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: groupColor,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        elevation: 0,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Transactions title
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '${widget.groupName} Activity (${txList.length})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F172A)),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Tap to manage',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Transactions list
          Expanded(
            child: txList.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.folder_open_rounded, size: 48, color: Colors.grey.shade300),
                        const SizedBox(height: 10),
                        Text(
                          'No transactions in "${widget.groupName}" yet.',
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Open any transaction and tap "Assign Group" to add here.',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    itemCount: txList.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final tx = txList[index];
                      final isDebit = tx.type == 'Debit';
                      final amountColor = isDebit ? Colors.red.shade700 : Colors.green.shade700;
                      final sign = isDebit ? '-' : '+';

                      return Card(
                        elevation: 1,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: tx.bankColor.withValues(alpha: 0.15),
                            child: Icon(tx.bankIcon, color: tx.bankColor, size: 20),
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: Text(
                                  tx.merchant,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                flex: 2,
                                fit: FlexFit.loose,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    '$sign₹${tx.amount.toStringAsFixed(tx.amount.truncateToDouble() == tx.amount ? 0 : 2)}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      color: amountColor,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 2),
                              Text(
                                '${DateFormat('dd MMM yyyy').format(tx.timestamp)} • ${tx.bankName}',
                                style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
                              ),
                            ],
                          ),
                          trailing: PopupMenuButton<String>(
                            icon: const Icon(Icons.more_vert_rounded, size: 20),
                            onSelected: (val) {
                              if (val == 'remove') {
                                final updated = tx.copyWith(clearGroup: true);
                                widget.onTransactionUpdated(updated);
                                setState(() {});
                              } else if (val == 'delete') {
                                widget.onTransactionDeleted(tx);
                                setState(() {});
                              }
                            },
                            itemBuilder: (context) => [
                              const PopupMenuItem(
                                value: 'remove',
                                child: Row(
                                  children: [
                                    Icon(Icons.label_off_rounded, size: 18, color: Color(0xFF64748B)),
                                    SizedBox(width: 8),
                                    Text('Remove from Group'),
                                  ],
                                ),
                              ),
                              const PopupMenuItem(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFE11D48)),
                                    SizedBox(width: 8),
                                    Text('Delete Transaction', style: TextStyle(color: Color(0xFFE11D48))),
                                  ],
                                ),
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
    ),
  );
}
}
