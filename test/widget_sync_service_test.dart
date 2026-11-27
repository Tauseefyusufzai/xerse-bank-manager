import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bank_tracker/models/transaction.dart';
import 'package:bank_tracker/services/widget_sync_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('WidgetSyncService Summary Tests', () {
    test('returns default zeroed payloads across Today, Month, and Overall when empty', () {
      final now = DateTime(2026, 11, 27, 15, 0);
      final payload = WidgetSyncService.buildSummaryPayload([], now: now);

      expect(payload['todayExpense'], equals('₹0'));
      expect(payload['todayIncome'], equals('₹0'));
      expect(payload['todayNet'], equals('₹0'));
      expect(payload['todayPeriod'], equals('Today • 0 txns'));

      expect(payload['monthExpense'], equals('₹0'));
      expect(payload['monthIncome'], equals('₹0'));
      expect(payload['monthNet'], equals('₹0'));
      expect(payload['monthPeriod'], equals('Nov 2026 • 0 txns'));

      expect(payload['allExpense'], equals('₹0'));
      expect(payload['allIncome'], equals('₹0'));
      expect(payload['allNet'], equals('₹0'));
      expect(payload['allPeriod'], equals('Overall • 0 txns'));

      expect(payload['todayShort'], equals('Today: ₹0'));
      expect(payload['monthShort'], equals('Month: ₹0'));
      expect(payload['lastTx'], equals('Tap to open ledger'));
    });

    test('accurately separates Today, Monthly, and Overall totals', () {
      final now = DateTime(2026, 11, 27, 15, 0);
      final txs = [
        ParsedTransaction(
          id: '1',
          bankName: 'ICICI Bank',
          account: 'ICICI Bank (..376)',
          accountNumber: '376',
          type: 'Debit',
          amount: 1200,
          merchant: 'Zepto',
          rawBody: '',
          sender: 'ICICI',
          timestamp: DateTime(2026, 11, 27, 11, 30),
        ),
        ParsedTransaction(
          id: '2',
          bankName: 'Axis Bank',
          account: 'Axis Bank (..7554)',
          accountNumber: '7554',
          type: 'Credit',
          amount: 50000,
          merchant: 'Salary',
          rawBody: '',
          sender: 'AXIS',
          timestamp: DateTime(2026, 11, 10, 9, 0),
        ),
        ParsedTransaction(
          id: '3',
          bankName: 'HDFC Bank',
          account: 'HDFC Bank (..1122)',
          accountNumber: '1122',
          type: 'Debit',
          amount: 3800,
          merchant: 'Fuel',
          rawBody: '',
          sender: 'HDFC',
          timestamp: DateTime(2026, 11, 5, 18, 0),
        ),
        // Previous month transaction contributes only to Overall totals
        ParsedTransaction(
          id: '4',
          bankName: 'Punjab National Bank',
          account: 'PNB (..7854)',
          accountNumber: '7854',
          type: 'Debit',
          amount: 7266,
          merchant: 'Old',
          rawBody: '',
          sender: 'PNB',
          timestamp: DateTime(2026, 10, 8, 8, 15),
        ),
      ];

      final payload = WidgetSyncService.buildSummaryPayload(txs, now: now);

      // Today
      expect(payload['todayExpense'], equals('₹1,200'));
      expect(payload['todayIncome'], equals('₹0'));
      expect(payload['todayNet'], equals('-₹1,200'));
      expect(payload['todayPeriod'], equals('Today • 1 txns'));

      // Monthly (Nov 2026)
      expect(payload['monthExpense'], equals('₹5,000'));
      expect(payload['monthIncome'], equals('₹50,000'));
      expect(payload['monthNet'], equals('+₹45,000'));
      expect(payload['monthPeriod'], equals('Nov 2026 • 3 txns'));

      // Overall
      expect(payload['allExpense'], equals('₹12,266'));
      expect(payload['allIncome'], equals('₹50,000'));
      expect(payload['allNet'], equals('+₹37,734'));
      expect(payload['allPeriod'], equals('Overall • 4 txns'));

      // Comparison chips & last transaction
      expect(payload['todayShort'], equals('Today: ₹1,200'));
      expect(payload['monthShort'], equals('Month: ₹5,000'));
      expect(payload['lastTx'], equals('Last: -₹1,200 • ICICI Bank'));
    });
  });
}
