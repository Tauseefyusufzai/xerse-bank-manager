import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/transaction.dart';

/// Synchronizes Today, Monthly, and Overall transaction metrics with the native
/// Android Home Screen Widgets (4x1, 4x2, 2x2) and handles widget "+ Add" actions.
class WidgetSyncService {
  static const MethodChannel _channel = MethodChannel('com.example.bank_tracker/widget');
  static const String _fallbackPrefsKey = 'widget_summary_json';

  static String _formatRupee(double amount) {
    final absVal = amount.abs();
    return NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: absVal.truncateToDouble() == absVal ? 0 : 2,
    ).format(absVal);
  }

  static String _formatSignedRupee(double amount) {
    final prefix = amount > 0 ? '+' : (amount < 0 ? '-' : '');
    return '$prefix${_formatRupee(amount)}';
  }

  /// Computes formatted summary payloads for Today, Monthly, and Overall modes.
  static Map<String, String> buildSummaryPayload(
    List<ParsedTransaction> transactions, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();

    double todayExpense = 0.0;
    double todayIncome = 0.0;
    int todayCount = 0;

    double monthExpense = 0.0;
    double monthIncome = 0.0;
    int monthCount = 0;

    double allExpense = 0.0;
    double allIncome = 0.0;

    for (final tx in transactions) {
      final isDebit = tx.type == 'Debit';
      if (isDebit) {
        allExpense += tx.amount;
      } else {
        allIncome += tx.amount;
      }

      final sameMonth = tx.timestamp.year == current.year && tx.timestamp.month == current.month;
      if (sameMonth) {
        monthCount++;
        if (isDebit) {
          monthExpense += tx.amount;
        } else {
          monthIncome += tx.amount;
        }
      }

      final sameDay = sameMonth && tx.timestamp.day == current.day;
      if (sameDay) {
        todayCount++;
        if (isDebit) {
          todayExpense += tx.amount;
        } else {
          todayIncome += tx.amount;
        }
      }
    }

    String lastTxLabel = 'Tap to open ledger';
    if (transactions.isNotEmpty) {
      final sorted = List<ParsedTransaction>.from(transactions)
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
      final latest = sorted.first;
      final sign = latest.type == 'Debit' ? '-' : '+';
      lastTxLabel = 'Last: $sign${_formatRupee(latest.amount)} • ${latest.bankName}';
    }

    final todayNet = todayIncome - todayExpense;
    final monthNet = monthIncome - monthExpense;
    final allNet = allIncome - allExpense;

    return {
      'todayExpense': _formatRupee(todayExpense),
      'todayIncome': _formatRupee(todayIncome),
      'todayNet': _formatSignedRupee(todayNet),
      'todayPeriod': 'Today • $todayCount txns',
      'monthExpense': _formatRupee(monthExpense),
      'monthIncome': _formatRupee(monthIncome),
      'monthNet': _formatSignedRupee(monthNet),
      'monthPeriod': '${DateFormat('MMM yyyy').format(current)} • $monthCount txns',
      'allExpense': _formatRupee(allExpense),
      'allIncome': _formatRupee(allIncome),
      'allNet': _formatSignedRupee(allNet),
      'allPeriod': 'Overall • ${transactions.length} txns',
      'todayShort': 'Today: ${_formatRupee(todayExpense)}',
      'monthShort': 'Month: ${_formatRupee(monthExpense)}',
      'lastTx': lastTxLabel,
    };
  }

  /// Persists the widget summary and triggers a live refresh on all Android widgets.
  static Future<void> syncFromTransactions(List<ParsedTransaction> transactions) async {
    final payload = buildSummaryPayload(transactions);

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_fallbackPrefsKey, jsonEncode(payload));
    } catch (_) {
      // Ignore if SharedPreferences is unavailable
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _channel.invokeMethod('updateWidget', payload);
      } catch (_) {
        // Safe no-op in background isolates or unit tests
      }
    }
  }

  /// Registers a listener for widget button taps while the app is alive and checks
  /// if the app was cold-launched via a widget action (like "+ Add").
  static Future<void> initActionHandler({
    required VoidCallback onAddTransactionRequested,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;

    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onWidgetAction' && call.arguments == 'add_transaction') {
        onAddTransactionRequested();
      }
    });

    try {
      final pending = await _channel.invokeMethod<String>('getPendingAction');
      if (pending == 'add_transaction') {
        onAddTransactionRequested();
      }
    } catch (_) {
      // Ignore when running outside Android activity
    }
  }
}
