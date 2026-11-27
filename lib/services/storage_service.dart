import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/transaction.dart';
import 'widget_sync_service.dart';

class StorageService {
  static const String _transactionsKey = 'saved_bank_transactions';
  static const String _deletedTransactionsKey = 'saved_deleted_transactions';

  static const String _groupsKey = 'saved_custom_groups';

  static const List<String> defaultGroups = [
    'Marriage',
    'Trip',
    'Shopping',
    'Dining',
    'Medical',
    'Home',
    'Fuel',
    'Groceries',
    'Personal',
  ];

  static Future<List<ParsedTransaction>> loadTransactions() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStringList = prefs.getStringList(_transactionsKey);
      if (jsonStringList == null || jsonStringList.isEmpty) {
        return [];
      }
      return jsonStringList
          .map((item) => ParsedTransaction.fromJson(jsonDecode(item) as Map<String, dynamic>))
          .toList();
    } catch (e) {
      return [];
    }
  }

  static Future<void> saveTransactions(List<ParsedTransaction> transactions) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStringList = transactions.map((t) => jsonEncode(t.toJson())).toList();
      await prefs.setStringList(_transactionsKey, jsonStringList);
      await WidgetSyncService.syncFromTransactions(transactions);
    } catch (_) {}
  }

  static Future<List<ParsedTransaction>> loadDeletedTransactions() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStringList = prefs.getStringList(_deletedTransactionsKey);
      if (jsonStringList == null || jsonStringList.isEmpty) {
        return [];
      }
      return jsonStringList
          .map((item) => ParsedTransaction.fromJson(jsonDecode(item) as Map<String, dynamic>))
          .toList();
    } catch (e) {
      return [];
    }
  }

  static Future<void> saveDeletedTransactions(List<ParsedTransaction> deleted) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Cap at 1000 items to avoid storage bloat while covering all past transactions
      final toSave = deleted.length > 1000 ? deleted.sublist(deleted.length - 1000) : deleted;
      final jsonStringList = toSave.map((t) => jsonEncode(t.toJson())).toList();
      await prefs.setStringList(_deletedTransactionsKey, jsonStringList);
    } catch (_) {}
  }

  static Future<void> addDeletedTransaction(ParsedTransaction tx) async {
    final deleted = await loadDeletedTransactions();
    if (!deleted.any((d) => matchesTransaction(d, tx))) {
      deleted.add(tx);
      await saveDeletedTransactions(deleted);
    }
  }

  static Future<void> removeDeletedTransaction(ParsedTransaction tx) async {
    final deleted = await loadDeletedTransactions();
    deleted.removeWhere((d) => matchesTransaction(d, tx));
    await saveDeletedTransactions(deleted);
  }

  static Future<bool> isTransactionDeleted(ParsedTransaction tx) async {
    final deleted = await loadDeletedTransactions();
    return deleted.any((d) => matchesTransaction(d, tx));
  }

  /// Determines if two transactions represent the exact same banking entry.
  static bool matchesTransaction(ParsedTransaction a, ParsedTransaction b) {
    if (a.id == b.id) return true;

    // A transaction cannot match if its amount or type (Debit vs Credit) differs
    final isSameAmount = (a.amount - b.amount).abs() < 0.001;
    final isSameType = a.type.toLowerCase() == b.type.toLowerCase();
    if (!isSameAmount || !isSameType) return false;

    // If both have the original SMS body recorded and it matches
    if (a.rawBody.isNotEmpty && b.rawBody.isNotEmpty && a.rawBody.trim() == b.rawBody.trim()) {
      return true;
    }

    final isSameAccount = a.accountNumber == b.accountNumber;
    final isSameBank = a.bankName.toLowerCase() == b.bankName.toLowerCase();
    // Allow small timestamp differences (e.g., within 3 minutes) for network delays/telephony clock
    final isCloseInTime = a.timestamp.difference(b.timestamp).inSeconds.abs() < 180;

    if ((isSameAccount || isSameBank) && isCloseInTime) {
      return true;
    }

    return false;
  }

  static Future<List<String>> loadGroups() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(_groupsKey);
      if (saved == null || saved.isEmpty) {
        return List.from(defaultGroups);
      }
      // Combine with defaults to ensure standard presets are always available
      final combined = {...defaultGroups, ...saved}.toList();
      return combined;
    } catch (e) {
      return List.from(defaultGroups);
    }
  }

  static Future<void> saveGroups(List<String> groups) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_groupsKey, groups);
    } catch (_) {}
  }

  static Future<void> addGroup(String groupName) async {
    final clean = groupName.trim();
    if (clean.isEmpty) return;
    final current = await loadGroups();
    if (!current.any((g) => g.toLowerCase() == clean.toLowerCase())) {
      current.add(clean);
      await saveGroups(current);
    }
  }
}
