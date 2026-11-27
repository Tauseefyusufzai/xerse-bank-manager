import 'package:flutter/material.dart';

class ParsedTransaction {
  final String id;
  final String bankName; // e.g. "Axis Bank", "ICICI Bank", "Punjab National Bank"
  final String account; // e.g. "Axis Bank (...1234)"
  final String accountNumber; // "1234"
  final String type; // "Debit" or "Credit"
  final double amount;
  final String merchant;
  final String rawBody;
  final String sender;
  final DateTime timestamp;
  bool isSynced;
  String? syncStatusMessage;
  String? group; // Custom group/label e.g. "Marriage", "Trip", "Shopping"

  ParsedTransaction({
    String? id,
    required this.bankName,
    required this.account,
    required this.accountNumber,
    required this.type,
    required this.amount,
    required this.merchant,
    required this.rawBody,
    required this.sender,
    required this.timestamp,
    this.isSynced = false,
    this.syncStatusMessage,
    this.group,
  }) : id = id ?? '${timestamp.millisecondsSinceEpoch}_${amount}_$accountNumber';

  ParsedTransaction copyWith({
    String? id,
    String? bankName,
    String? account,
    String? accountNumber,
    String? type,
    double? amount,
    String? merchant,
    String? rawBody,
    String? sender,
    DateTime? timestamp,
    bool? isSynced,
    String? syncStatusMessage,
    String? group,
    bool clearGroup = false,
  }) =>
      ParsedTransaction(
        id: id ?? this.id,
        bankName: bankName ?? this.bankName,
        account: account ?? this.account,
        accountNumber: accountNumber ?? this.accountNumber,
        type: type ?? this.type,
        amount: amount ?? this.amount,
        merchant: merchant ?? this.merchant,
        rawBody: rawBody ?? this.rawBody,
        sender: sender ?? this.sender,
        timestamp: timestamp ?? this.timestamp,
        isSynced: isSynced ?? this.isSynced,
        syncStatusMessage: syncStatusMessage ?? this.syncStatusMessage,
        group: clearGroup ? null : (group ?? this.group),
      );

  Color get bankColor {
    final lower = bankName.toLowerCase();
    if (lower.contains('axis')) return const Color(0xFF97144D); // Axis Burgundy
    if (lower.contains('icici')) return const Color(0xFFF37021); // ICICI Orange
    if (lower.contains('hdfc')) return const Color(0xFF004B8D); // HDFC Navy
    if (lower.contains('baroda') || lower.contains('bob')) return const Color(0xFFF26522); // BOB Vermilion Orange
    if (lower.contains('punjab') || lower.contains('pnb')) return const Color(0xFFA20A3C); // PNB Crimson
    if (lower.contains('sbi') || lower.contains('state bank')) return const Color(0xFF280071); // SBI Violet Blue
    if (lower.contains('kotak')) return const Color(0xFFED1C24); // Kotak Red
    if (lower.contains('canara')) return const Color(0xFF007AC1); // Canara Cyan Blue
    if (lower.contains('union')) return const Color(0xFFCE1126); // Union Bank Red
    if (lower.contains('idfc')) return const Color(0xFF9A1B2F); // IDFC Maroon
    if (lower.contains('indus')) return const Color(0xFF8A1538); // IndusInd Maroon
    return const Color(0xFF3F51B5); // Indigo default
  }

  IconData get bankIcon {
    final lower = bankName.toLowerCase();
    if (lower.contains('icici')) return Icons.account_balance_wallet;
    return Icons.account_balance;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'bankName': bankName,
        'account': account,
        'accountNumber': accountNumber,
        'type': type,
        'amount': amount,
        'merchant': merchant,
        'rawBody': rawBody,
        'sender': sender,
        'timestamp': timestamp.toIso8601String(),
        'isSynced': isSynced,
        'syncStatusMessage': syncStatusMessage,
        'group': group,
      };

  factory ParsedTransaction.fromJson(Map<String, dynamic> json) => ParsedTransaction(
        id: json['id'] as String?,
        bankName: json['bankName'] as String? ?? 'General Bank',
        account: json['account'] as String? ?? 'Account',
        accountNumber: json['accountNumber'] as String? ?? 'XXXX',
        type: json['type'] as String? ?? 'Debit',
        amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
        merchant: json['merchant'] as String? ?? 'General',
        rawBody: json['rawBody'] as String? ?? '',
        sender: json['sender'] as String? ?? '',
        timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ?? DateTime.now(),
        isSynced: json['isSynced'] as bool? ?? false,
        syncStatusMessage: json['syncStatusMessage'] as String?,
        group: json['group'] as String?,
      );
}
