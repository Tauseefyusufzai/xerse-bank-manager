import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:csv/csv.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/transaction.dart';

class SpreadsheetService {
  /// Generates clean CSV string formatted for Excel, Google Sheets, LibreOffice, and Numbers.
  /// Includes UTF-8 BOM (\uFEFF) so Excel opens UTF-8 text and symbols properly without character corruption.
  static String generateCsvString(List<ParsedTransaction> transactions) {
    final List<List<dynamic>> rows = [];

    // Header Row
    rows.add([
      '#',
      'Date & Time',
      'Bank Name',
      'Account Label',
      'Account Number',
      'Type',
      'Amount (INR)',
      'Payee / Purpose',
      'Group / Label',
      'SMS Sender',
      'Raw SMS Content'
    ]);

    double totalDebit = 0.0;
    double totalCredit = 0.0;
    final dateFormat = DateFormat('yyyy-MM-dd HH:mm:ss');

    for (int i = 0; i < transactions.length; i++) {
      final tx = transactions[i];
      final isDebit = tx.type.toLowerCase() == 'debit';
      if (isDebit) {
        totalDebit += tx.amount;
      } else {
        totalCredit += tx.amount;
      }

      rows.add([
        i + 1,
        dateFormat.format(tx.timestamp),
        tx.bankName,
        tx.account,
        tx.accountNumber,
        tx.type.toUpperCase(),
        tx.amount.toStringAsFixed(2),
        tx.merchant,
        tx.group ?? 'Untagged',
        tx.sender,
        tx.rawBody.replaceAll('\r', ' ').replaceAll('\n', ' ').trim(),
      ]);
    }

    // Append Summary Section
    rows.add([]);
    rows.add(['--- FINANCIAL SUMMARY & METRICS ---']);
    rows.add(['Total Transactions Recorded', transactions.length]);
    rows.add(['Total Debited (Expenses)', 'INR ${totalDebit.toStringAsFixed(2)}']);
    rows.add(['Total Credited (Income)', 'INR ${totalCredit.toStringAsFixed(2)}']);
    rows.add(['Net Cash Flow', 'INR ${(totalCredit - totalDebit).toStringAsFixed(2)}']);
    rows.add(['Software', 'Xerse Bank Manager']);
    rows.add(['Developer Credit', 'Tauseef Yusufzai']);
    rows.add(['Export Timestamp', dateFormat.format(DateTime.now())]);

    return '\uFEFF${csv.encode(rows)}';
  }

  /// Writes the generated CSV to a temporary or documents directory file
  static Future<File> generateSpreadsheetFile(
    List<ParsedTransaction> transactions, {
    String? prefix,
  }) async {
    final csvContent = generateCsvString(transactions);
    final dir = await getTemporaryDirectory();
    final timeStr = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final fileName = '${prefix ?? "Xerse_Bank_Report"}_$timeStr.csv';
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(csvContent, mode: FileMode.write, flush: true);
    return file;
  }

  /// Exports and triggers the native OS share sheet (WhatsApp, Email, Drive, Save to Files, etc.)
  static Future<ShareResult> exportAndShare(
    List<ParsedTransaction> transactions, {
    Rect? sharePositionOrigin,
  }) async {
    final file = await generateSpreadsheetFile(transactions);
    final count = transactions.length;
    final shareResult = await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/csv', name: file.uri.pathSegments.last)],
        text: '📊 Xerse Bank Manager - Financial Spreadsheet Export ($count transactions)\n'
              'Generated locally on-device. Developed by Tauseef Yusufzai.',
        subject: 'Xerse Bank Manager Transactions Sheet (.CSV)',
        sharePositionOrigin: sharePositionOrigin,
      ),
    );
    return shareResult;
  }
}
