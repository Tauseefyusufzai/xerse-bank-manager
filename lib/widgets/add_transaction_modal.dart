import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/transaction.dart';
import '../services/sms_parser.dart';
import '../services/storage_service.dart';
import 'group_modal.dart';

class AddTransactionModal extends StatefulWidget {
  final Function(ParsedTransaction) onTransactionAdded;
  final List<String> existingBanks;

  const AddTransactionModal({
    super.key,
    required this.onTransactionAdded,
    this.existingBanks = const [],
  });

  static Future<void> show(
    BuildContext context, {
    required Function(ParsedTransaction) onTransactionAdded,
    List<String> existingBanks = const [],
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: AddTransactionModal(
          onTransactionAdded: onTransactionAdded,
          existingBanks: existingBanks,
        ),
      ),
    );
  }

  @override
  State<AddTransactionModal> createState() => _AddTransactionModalState();
}

class _AddTransactionModalState extends State<AddTransactionModal> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _merchantController = TextEditingController();
  final _accountController = TextEditingController();
  final _customBankController = TextEditingController();
  final _customGroupController = TextEditingController();

  String _type = 'Debit'; // 'Debit' or 'Credit'
  late String _selectedBank;
  late DateTime _selectedDateTime;
  bool _isCustomBank = false;
  String? _selectedGroup;
  List<String> _availableGroups = [];
  bool _isAddingCustomGroup = false;
  String? _pastedRawBody;

  final List<String> _popularBanks = [
    'HDFC Bank',
    'Bank of Baroda',
    'State Bank of India',
    'ICICI Bank',
    'Axis Bank',
    'Punjab National Bank',
    'Kotak Bank',
    'Cash / Wallet',
    'Other Bank',
  ];

  final List<String> _quickCategories = [
    'Groceries',
    'Food & Dining',
    'Shopping',
    'Fuel / Travel',
    'Utilities / Bills',
    'Salary',
    'Investment',
    'Transfer',
  ];

  @override
  void initState() {
    super.initState();
    _selectedDateTime = DateTime.now();

    // Default to the first available bank if present, otherwise HDFC Bank
    if (widget.existingBanks.isNotEmpty) {
      _selectedBank = widget.existingBanks.first;
    } else {
      _selectedBank = 'HDFC Bank';
    }

    _loadGroups();
  }

  Future<void> _loadGroups() async {
    final groups = await StorageService.loadGroups();
    if (mounted) {
      setState(() {
        _availableGroups = groups;
      });
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _merchantController.dispose();
    _accountController.dispose();
    _customBankController.dispose();
    _customGroupController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDateTime,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF312E81),
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Color(0xFF0F172A),
            ),
          ),
          child: child!,
        );
      },
    );

    if (pickedDate != null) {
      setState(() {
        _selectedDateTime = DateTime(
          pickedDate.year,
          pickedDate.month,
          pickedDate.day,
          _selectedDateTime.hour,
          _selectedDateTime.minute,
        );
      });
    }
  }

  Future<void> _pickTime() async {
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDateTime),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF312E81),
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (pickedTime != null) {
      setState(() {
        _selectedDateTime = DateTime(
          _selectedDateTime.year,
          _selectedDateTime.month,
          _selectedDateTime.day,
          pickedTime.hour,
          pickedTime.minute,
        );
      });
    }
  }

  Future<void> _addCustomGroup() async {
    final name = _customGroupController.text.trim();
    if (name.isEmpty) return;
    await StorageService.addGroup(name);
    setState(() {
      if (!_availableGroups.any((g) => g.toLowerCase() == name.toLowerCase())) {
        _availableGroups.insert(0, name);
      }
      _selectedGroup = name;
      _isAddingCustomGroup = false;
      _customGroupController.clear();
    });
  }

  void _parseFromText(String rawText) {
    if (rawText.trim().isEmpty) return;
    final parsed = SmsParser.parse(rawText, 'MANUAL_PASTE');
    if (parsed != null) {
      _pastedRawBody = rawText;
      setState(() {
        _amountController.text = parsed.amount.toStringAsFixed(
          parsed.amount.truncateToDouble() == parsed.amount ? 0 : 2,
        );
        _type = parsed.type;
        if (parsed.merchant != 'General') {
          _merchantController.text = parsed.merchant;
        }
        if (parsed.accountNumber != 'XXXX' && parsed.accountNumber != 'MANUAL') {
          _accountController.text = parsed.accountNumber;
        }
        _selectedDateTime = parsed.timestamp;

        final bankList = {...widget.existingBanks, ..._popularBanks}.toList();
        if (bankList.contains(parsed.bankName)) {
          _selectedBank = parsed.bankName;
          _isCustomBank = false;
        } else {
          _isCustomBank = true;
          _selectedBank = 'Other Bank';
          _customBankController.text = parsed.bankName;
        }
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Detected ₹${parsed.amount.toStringAsFixed(2)} (${parsed.bankName})',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not auto-detect transaction details. Please check the text.'),
            backgroundColor: Color(0xFFE11D48),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _showPasteDialog() async {
    final clipData = await Clipboard.getData(Clipboard.kTextPlain);
    final clipText = clipData?.text ?? '';
    final textController = TextEditingController(text: clipText);

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.auto_awesome_rounded, color: Color(0xFF312E81), size: 22),
            SizedBox(width: 8),
            Text('Auto-Fill from Message', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Paste any bank SMS or RCS chat text below. The amount, bank, account, and date will auto-fill instantly:',
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: textController,
              maxLines: 4,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'e.g. A/c X7854 debited INR 7266.00 Dt 08-10-26 to tauseefakhtaryu thru UPI...',
                hintStyle: TextStyle(fontSize: 12, color: Colors.grey.shade400),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final raw = textController.text.trim();
              Navigator.of(ctx).pop();
              if (raw.isNotEmpty) {
                _parseFromText(raw);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF312E81),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Parse & Auto-Fill'),
          ),
        ],
      ),
    );
  }

  void _saveTransaction() {
    if (!_formKey.currentState!.validate()) return;

    final enteredAmount = double.tryParse(_amountController.text.trim()) ?? 0.0;
    if (enteredAmount <= 0) return;

    final bankName = _isCustomBank && _customBankController.text.trim().isNotEmpty
        ? _customBankController.text.trim()
        : _selectedBank;

    final acctNum = _accountController.text.trim().isNotEmpty
        ? _accountController.text.trim()
        : (_selectedBank == 'Cash / Wallet' ? 'CASH' : 'MANUAL');

    final merchant = _merchantController.text.trim().isNotEmpty
        ? _merchantController.text.trim()
        : (_type == 'Debit' ? 'General Expense' : 'General Income');

    final tx = ParsedTransaction(
      id: 'manual_${DateTime.now().millisecondsSinceEpoch}',
      bankName: bankName,
      account: '$bankName (..$acctNum)',
      accountNumber: acctNum,
      type: _type,
      amount: enteredAmount,
      merchant: merchant,
      rawBody: _pastedRawBody ?? 'Manually logged transaction on ${DateFormat('dd MMM yyyy, hh:mm a').format(_selectedDateTime)}',
      sender: _pastedRawBody != null ? bankName : 'MANUAL',
      timestamp: _selectedDateTime,
      group: _selectedGroup,
    );

    widget.onTransactionAdded(tx);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isDebit = _type == 'Debit';
    final primaryColor = isDebit ? const Color(0xFFE11D48) : const Color(0xFF10B981);

    // Merge popular banks with any existing banks in the app
    final bankList = {...widget.existingBanks, ..._popularBanks}.toList();

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag Handle
          const SizedBox(height: 12),
          Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF312E81).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.edit_calendar_rounded,
                          color: Color(0xFF312E81),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Add Transaction',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            Text(
                              'Record offline, cash, or missing SMS entry',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.grey),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          const Divider(height: 16),

          // Scrollable Form
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Smart Paste SMS / RCS Banner
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            const Color(0xFF312E81).withValues(alpha: 0.08),
                            const Color(0xFF4F46E5).withValues(alpha: 0.04),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFF312E81).withValues(alpha: 0.15)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: const Color(0xFF312E81),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.auto_awesome_rounded,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Have an SMS or RCS chat?',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1E293B),
                                  ),
                                ),
                                Text(
                                  'Paste message to auto-fill all fields',
                                  style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                ),
                              ],
                            ),
                          ),
                          ElevatedButton.icon(
                            onPressed: _showPasteDialog,
                            icon: const Icon(Icons.paste_rounded, size: 14),
                            label: const Text('Paste', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF312E81),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Debit / Credit Toggle
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setState(() => _type = 'Debit'),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: isDebit ? const Color(0xFFE11D48) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(11),
                                  boxShadow: isDebit
                                      ? [
                                          BoxShadow(
                                            color: const Color(0xFFE11D48).withValues(alpha: 0.3),
                                            blurRadius: 8,
                                            offset: const Offset(0, 2),
                                          ),
                                        ]
                                      : null,
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.north_east_rounded,
                                      size: 16,
                                      color: isDebit ? Colors.white : Colors.grey.shade600,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        'Expense (Debit)',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: isDebit ? Colors.white : Colors.grey.shade600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setState(() => _type = 'Credit'),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: !isDebit ? const Color(0xFF10B981) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(11),
                                  boxShadow: !isDebit
                                      ? [
                                          BoxShadow(
                                            color: const Color(0xFF10B981).withValues(alpha: 0.3),
                                            blurRadius: 8,
                                            offset: const Offset(0, 2),
                                          ),
                                        ]
                                      : null,
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.south_west_rounded,
                                      size: 16,
                                      color: !isDebit ? Colors.white : Colors.grey.shade600,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        'Income (Credit)',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: !isDebit ? Colors.white : Colors.grey.shade600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Amount Field
                    const Text(
                      'Amount',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _amountController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: primaryColor,
                      ),
                      decoration: InputDecoration(
                        prefixIcon: Padding(
                          padding: const EdgeInsets.only(left: 14, right: 8),
                          child: Text(
                            '₹',
                            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: primaryColor),
                          ),
                        ),
                        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                        hintText: '0.00',
                        hintStyle: TextStyle(color: Colors.grey.shade300, fontSize: 26),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(color: primaryColor, width: 2),
                        ),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return 'Enter amount';
                        final num = double.tryParse(val.trim());
                        if (num == null || num <= 0) return 'Enter a valid amount > 0';
                        return null;
                      },
                    ),
                    const SizedBox(height: 18),

                    // Date & Time Picker
                    const Text(
                      'Date & Time',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        // Date Button
                        Expanded(
                          flex: 3,
                          child: InkWell(
                            onTap: _pickDate,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey.shade300),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.calendar_today_rounded, size: 16, color: Color(0xFF312E81)),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      DateFormat('dd MMM yyyy').format(_selectedDateTime),
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Time Button
                        Expanded(
                          flex: 2,
                          child: InkWell(
                            onTap: _pickTime,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey.shade300),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.access_time_rounded, size: 16, color: Color(0xFF312E81)),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      DateFormat('hh:mm a').format(_selectedDateTime),
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    // Quick Date Chips
                    Row(
                      children: [
                        _buildQuickDateChip('Today', DateTime.now()),
                        const SizedBox(width: 6),
                        _buildQuickDateChip('Yesterday', DateTime.now().subtract(const Duration(days: 1))),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Bank Account Dropdown
                    const Text(
                      'Bank Account',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _isCustomBank ? 'Other Bank' : _selectedBank,
                          isExpanded: true,
                          icon: const Icon(Icons.keyboard_arrow_down_rounded),
                          items: bankList.map((b) {
                            return DropdownMenuItem<String>(
                              value: b,
                              child: Row(
                                children: [
                                  Icon(
                                    b.contains('Cash')
                                        ? Icons.account_balance_wallet_outlined
                                        : Icons.account_balance_outlined,
                                    size: 18,
                                    color: const Color(0xFF312E81),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      b,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val == null) return;
                            setState(() {
                              if (val == 'Other Bank') {
                                _isCustomBank = true;
                              } else {
                                _isCustomBank = false;
                                _selectedBank = val;
                              }
                            });
                          },
                        ),
                      ),
                    ),

                    if (_isCustomBank) ...[
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _customBankController,
                        decoration: InputDecoration(
                          hintText: 'Enter Bank or Wallet Name (e.g. Canara Bank, Paytm)',
                          filled: true,
                          fillColor: Colors.grey.shade50,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: Colors.grey.shade300),
                          ),
                        ),
                        validator: (val) {
                          if (_isCustomBank && (val == null || val.trim().isEmpty)) {
                            return 'Enter custom bank name';
                          }
                          return null;
                        },
                      ),
                    ],
                    const SizedBox(height: 18),

                    // Account Number (Optional)
                    Row(
                      children: [
                        const Text(
                          'Account Digits',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '(Optional - e.g. 1234)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _accountController,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: 'e.g. 4321',
                        prefixIcon: const Icon(Icons.credit_card_rounded, size: 18),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Merchant / Description
                    const Text(
                      'Payee / Description / Note',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _merchantController,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        hintText: 'e.g. Swiggy, Groceries, Electricity, Salary',
                        prefixIcon: const Icon(Icons.storefront_rounded, size: 18),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Quick Category Chips
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _quickCategories.map((cat) {
                        return ActionChip(
                          label: Text(cat, style: const TextStyle(fontSize: 11)),
                          backgroundColor: Colors.grey.shade100,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: BorderSide(color: Colors.grey.shade300),
                          ),
                          onPressed: () {
                            setState(() {
                              _merchantController.text = cat;
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),

                    // Group / Event Label
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Group / Event Label',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _selectedGroup == null ? 'None (Untagged)' : 'Tag: $_selectedGroup',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _selectedGroup != null
                                  ? GroupModal.getGroupColor(_selectedGroup!)
                                  : Colors.grey.shade500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    if (_isAddingCustomGroup) ...[
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _customGroupController,
                              autofocus: true,
                              decoration: InputDecoration(
                                hintText: 'Enter label (e.g. Marriage, Trip)...',
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: const BorderSide(color: Color(0xFF312E81)),
                                ),
                              ),
                              onFieldSubmitted: (_) => _addCustomGroup(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: _addCustomGroup,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF312E81),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            child: const Text('Add'),
                          ),
                          IconButton(
                            icon: const Icon(Icons.cancel_outlined, size: 20),
                            onPressed: () => setState(() => _isAddingCustomGroup = false),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],

                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ChoiceChip(
                            label: const Text('None', style: TextStyle(fontSize: 11)),
                            selected: _selectedGroup == null,
                            onSelected: (selected) {
                              if (selected) setState(() => _selectedGroup = null);
                            },
                            selectedColor: const Color(0xFFEEF2FF),
                            backgroundColor: Colors.grey.shade100,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          const SizedBox(width: 6),
                          ..._availableGroups.map((grp) {
                            final isSelected = _selectedGroup == grp;
                            final color = GroupModal.getGroupColor(grp);
                            final icon = GroupModal.getGroupIcon(grp);
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                avatar: Icon(icon, size: 14, color: isSelected ? Colors.white : color),
                                label: Text(
                                  grp,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isSelected ? Colors.white : const Color(0xFF0F172A),
                                  ),
                                ),
                                selected: isSelected,
                                selectedColor: color,
                                backgroundColor: color.withValues(alpha: 0.08),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                side: BorderSide(color: isSelected ? color : color.withValues(alpha: 0.2)),
                                onSelected: (selected) {
                                  setState(() {
                                    _selectedGroup = selected ? grp : null;
                                  });
                                },
                              ),
                            );
                          }),
                          ActionChip(
                            avatar: const Icon(Icons.add, size: 14, color: Color(0xFF312E81)),
                            label: const Text(
                              'Custom Label',
                              style: TextStyle(
                                fontSize: 11,
                                color: Color(0xFF312E81),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            backgroundColor: const Color(0xFFEEF2FF),
                            side: const BorderSide(color: Color(0xFFC7D2FE)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            onPressed: () {
                              setState(() {
                                _isAddingCustomGroup = true;
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Submit Button
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF312E81),
                          foregroundColor: Colors.white,
                          elevation: 2,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _saveTransaction,
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.check_circle_outline_rounded, size: 20),
                            SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Save to Ledger & Spreadsheet',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickDateChip(String label, DateTime targetDate) {
    final isSelected = _selectedDateTime.year == targetDate.year &&
        _selectedDateTime.month == targetDate.month &&
        _selectedDateTime.day == targetDate.day;

    return ActionChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          color: isSelected ? const Color(0xFF312E81) : Colors.grey.shade700,
        ),
      ),
      backgroundColor: isSelected ? const Color(0xFFEEF2FF) : Colors.transparent,
      side: BorderSide(
        color: isSelected ? const Color(0xFF6366F1) : Colors.grey.shade300,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      onPressed: () {
        setState(() {
          _selectedDateTime = DateTime(
            targetDate.year,
            targetDate.month,
            targetDate.day,
            _selectedDateTime.hour,
            _selectedDateTime.minute,
          );
        });
      },
    );
  }
}
