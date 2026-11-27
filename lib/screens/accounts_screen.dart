import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/transaction.dart';
import '../widgets/group_modal.dart';
import '../services/spreadsheet_service.dart';

class AccountsScreen extends StatefulWidget {
  final List<ParsedTransaction> transactions;
  final String? initialSelectedBank;
  final Function(ParsedTransaction)? onDeleteTransaction;
  final Function(ParsedTransaction)? onUpdateTransaction;

  const AccountsScreen({
    super.key,
    required this.transactions,
    this.initialSelectedBank,
    this.onDeleteTransaction,
    this.onUpdateTransaction,
  });

  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen> {
  late String _selectedBank;

  List<String> get _distinctBanks {
    final activeBanks = widget.transactions.map((t) => t.bankName).toSet().toList();
    activeBanks.sort();
    if (activeBanks.isNotEmpty) {
      return activeBanks;
    }
    return ['HDFC Bank', 'Bank of Baroda', 'State Bank of India', 'ICICI Bank', 'Axis Bank'];
  }

  @override
  void initState() {
    super.initState();
    _selectedBank = widget.initialSelectedBank ??
        (_distinctBanks.isNotEmpty ? _distinctBanks.first : 'HDFC Bank');
  }

  @override
  void didUpdateWidget(covariant AccountsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSelectedBank != null && widget.initialSelectedBank != _selectedBank) {
      _selectedBank = widget.initialSelectedBank!;
    }
  }

  @override
  Widget build(BuildContext context) {
    final distinctBanks = _distinctBanks;
    final bankTxList = widget.transactions
        .where((t) => t.bankName.toLowerCase() == _selectedBank.toLowerCase())
        .toList();

    final bankExpense = bankTxList
        .where((t) => t.type == 'Debit')
        .fold(0.0, (sum, t) => sum + t.amount);
    final bankIncome = bankTxList
        .where((t) => t.type == 'Credit')
        .fold(0.0, (sum, t) => sum + t.amount);
    final netFlow = bankIncome - bankExpense;

    // Get color for selected bank
    final sampleTx = widget.transactions.firstWhere(
      (t) => t.bankName.toLowerCase() == _selectedBank.toLowerCase(),
      orElse: () => ParsedTransaction(
        bankName: _selectedBank,
        account: _selectedBank,
        accountNumber: 'XXXX',
        type: 'Debit',
        amount: 0,
        merchant: '',
        rawBody: '',
        sender: '',
        timestamp: DateTime.now(),
      ),
    );
    final bankColor = sampleTx.bankColor;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Select Bank Account',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),

          // Horizontal Bank Selectors
          SizedBox(
            height: 50,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: distinctBanks.length,
              separatorBuilder: (context, index) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final bank = distinctBanks[index];
                final isSelected = bank.toLowerCase() == _selectedBank.toLowerCase();
                final count = widget.transactions.where((t) => t.bankName == bank).length;

                return ChoiceChip(
                  label: Text('$bank ($count)'),
                  selected: isSelected,
                  onSelected: (val) {
                    if (val) setState(() => _selectedBank = bank);
                  },
                  selectedColor: Colors.indigo,
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : Colors.indigo.shade900,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 20),

          // Stylized Bank Card (Debit Card Style)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  bankColor,
                  bankColor.withValues(alpha: 0.8),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: bankColor.withValues(alpha: 0.35),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Icon(sampleTx.bankIcon, color: Colors.white, size: 28),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _selectedBank,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'DEBIT / UPI',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    sampleTx.accountNumber != 'XXXX'
                        ? '•••• •••• •••• ${sampleTx.accountNumber}'
                        : '•••• •••• •••• AUTO',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      letterSpacing: 3,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'TOTAL SPENT',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Colors.white70, fontSize: 11),
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '₹${bankExpense.toStringAsFixed(bankExpense.truncateToDouble() == bankExpense ? 0 : 2)}',
                              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'TOTAL CREDITED',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Colors.white70, fontSize: 11),
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '₹${bankIncome.toStringAsFixed(bankIncome.truncateToDouble() == bankIncome ? 0 : 2)}',
                              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text(
                            'NET FLOW',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Colors.white70, fontSize: 11),
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              '${netFlow >= 0 ? '+' : '-'}₹${netFlow.abs().toStringAsFixed(netFlow.truncateToDouble() == netFlow ? 0 : 2)}',
                              style: TextStyle(
                                color: netFlow >= 0 ? Colors.greenAccent : Colors.amberAccent,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Account Transactions List
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  '$_selectedBank Activity (${bankTxList.length})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              if (bankTxList.isNotEmpty) ...[
                const SizedBox(width: 8),
                Text(
                  '${bankTxList.length} recorded',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),

          if (bankTxList.isEmpty)
            Card(
              elevation: 0,
              color: Colors.grey.shade100,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(28.0),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.inbox_outlined, size: 48, color: Colors.grey.shade400),
                      const SizedBox(height: 12),
                      Text(
                        'No SMS transactions found for $_selectedBank yet.',
                        style: TextStyle(color: Colors.grey.shade700, fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Once an SMS from this bank is received, it will appear here automatically.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            ...bankTxList.map((tx) {
              final isDebit = tx.type == 'Debit';
              final amountColor = isDebit ? Colors.red.shade700 : Colors.green.shade700;
              final sign = isDebit ? '-' : '+';

              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                elevation: 1,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: ListTile(
                  onTap: () => _showDetailsModal(tx),
                  leading: CircleAvatar(
                    backgroundColor: (isDebit ? Colors.red : Colors.green).withValues(alpha: 0.15),
                    child: Icon(
                      isDebit ? Icons.arrow_upward : Icons.arrow_downward,
                      color: isDebit ? Colors.red : Colors.green,
                      size: 20,
                    ),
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
                      if (tx.group != null) ...[
                        const SizedBox(width: 6),
                        Flexible(
                          flex: 2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: GroupModal.getGroupColor(tx.group!).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(GroupModal.getGroupIcon(tx.group!), size: 10, color: GroupModal.getGroupColor(tx.group!)),
                                const SizedBox(width: 3),
                                Flexible(
                                  child: Text(
                                    tx.group!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: GroupModal.getGroupColor(tx.group!),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  subtitle: Text(
                    '${DateFormat('dd MMM yyyy, hh:mm a').format(tx.timestamp)}\n${tx.account}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 110),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '$sign₹${tx.amount.toStringAsFixed(tx.amount.truncateToDouble() == tx.amount ? 0 : 2)}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              height: 1.1,
                              color: amountColor,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'A/C ${tx.accountNumber}',
                              style: TextStyle(
                                fontSize: 10,
                                height: 1.1,
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  void _showDetailsModal(ParsedTransaction tx) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.88,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 14,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: tx.bankColor.withValues(alpha: 0.15),
                              child: Icon(tx.bankIcon, color: tx.bankColor),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                tx.bankName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '₹${tx.amount.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 22,
                          color: tx.type == 'Debit' ? Colors.red.shade700 : Colors.green.shade700,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  _buildDetailRow('Transaction Type', tx.type),
                  _buildDetailRow('Account', tx.account),
                  _buildDetailRow('Payee / Merchant', tx.merchant),
                  _buildDetailRow('Group / Label', tx.group ?? 'Untagged'),
                  _buildDetailRow('Timestamp', DateFormat('dd MMM yyyy, hh:mm:ss a').format(tx.timestamp)),
                  const SizedBox(height: 16),
                  // Group assign/change button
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
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Delete & Export row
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
                          label: const Text('Delete', style: TextStyle(color: Color(0xFFE11D48))),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xFFFECDD3)),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
                          icon: const Icon(Icons.file_upload_outlined),
                          label: const Text('Export CSV'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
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
              'Are you sure you want to permanently delete this transaction?',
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
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
