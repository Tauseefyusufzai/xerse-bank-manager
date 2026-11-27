import 'package:flutter_test/flutter_test.dart';
import 'package:bank_tracker/models/transaction.dart';
import 'package:bank_tracker/services/spreadsheet_service.dart';
import 'package:bank_tracker/services/storage_service.dart';
import 'package:bank_tracker/widgets/group_modal.dart';
import 'package:flutter/material.dart';

void main() {
  group('Transaction Group & Label Tests', () {
    test('ParsedTransaction properly stores and copies group label', () {
      final tx = ParsedTransaction(
        bankName: 'HDFC Bank',
        account: 'HDFC Bank (..1234)',
        accountNumber: '1234',
        type: 'Debit',
        amount: 2500.0,
        merchant: 'Taj Hotel',
        rawBody: 'Paid 2500 to Taj',
        sender: 'HDFC',
        timestamp: DateTime(2026, 9, 15),
        group: 'Trip',
      );

      expect(tx.group, 'Trip');

      // Test copyWith updating group to Marriage
      final updatedTx = tx.copyWith(group: 'Marriage');
      expect(updatedTx.group, 'Marriage');
      expect(updatedTx.amount, 2500.0);

      // Test copyWith clearing group
      final untaggedTx = updatedTx.copyWith(clearGroup: true);
      expect(untaggedTx.group, isNull);

      // Test JSON serialization & deserialization
      final json = tx.toJson();
      expect(json['group'], 'Trip');
      final fromJsonTx = ParsedTransaction.fromJson(json);
      expect(fromJsonTx.group, 'Trip');
    });

    test('SpreadsheetService includes Group/Label column in CSV export', () {
      final txs = [
        ParsedTransaction(
          bankName: 'HDFC Bank',
          account: 'HDFC Bank (..1234)',
          accountNumber: '1234',
          type: 'Debit',
          amount: 50000.0,
          merchant: 'Jewelry Mart',
          rawBody: '50000 debited',
          sender: 'HDFC',
          timestamp: DateTime(2026, 9, 20),
          group: 'Marriage',
        ),
        ParsedTransaction(
          bankName: 'Axis Bank',
          account: 'Axis Bank (..5678)',
          accountNumber: '5678',
          type: 'Debit',
          amount: 15000.0,
          merchant: 'Flight Booking',
          rawBody: '15000 debited',
          sender: 'AXIS',
          timestamp: DateTime(2026, 9, 21),
          group: 'Trip',
        ),
      ];

      final csv = SpreadsheetService.generateCsvString(txs);
      expect(csv.contains('Group / Label'), isTrue);
      expect(csv.contains('Marriage'), isTrue);
      expect(csv.contains('Trip'), isTrue);
    });

    test('GroupModal returns thematic icons and colors', () {
      expect(GroupModal.getGroupIcon('Marriage'), Icons.favorite_rounded);
      expect(GroupModal.getGroupIcon('Wedding Reception'), Icons.favorite_rounded);
      expect(GroupModal.getGroupIcon('Trip to Goa'), Icons.flight_takeoff_rounded);
      expect(GroupModal.getGroupIcon('Shopping Mall'), Icons.shopping_bag_rounded);
      expect(GroupModal.getGroupIcon('Dining Out'), Icons.restaurant_rounded);

      expect(GroupModal.getGroupColor('Marriage'), const Color(0xFFE11D48));
      expect(GroupModal.getGroupColor('Trip'), const Color(0xFF0284C7));
    });

    test('Default groups list contains standard categories including Marriage and Trip', () {
      expect(StorageService.defaultGroups.contains('Marriage'), isTrue);
      expect(StorageService.defaultGroups.contains('Trip'), isTrue);
      expect(StorageService.defaultGroups.contains('Shopping'), isTrue);
    });
  });
}
