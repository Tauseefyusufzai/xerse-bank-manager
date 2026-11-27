import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bank_tracker/models/transaction.dart';
import 'package:bank_tracker/services/storage_service.dart';
import 'package:bank_tracker/services/sms_parser.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Deleted Transaction Persistence & Matching Tests', () {
    final now = DateTime(2026, 10, 8, 8, 15, 28);
    final tx1 = ParsedTransaction(
      id: 'tx_1',
      bankName: 'Punjab National Bank',
      account: 'Punjab National Bank (..7854)',
      accountNumber: '7854',
      type: 'Debit',
      amount: 7266.0,
      merchant: 'tauseefakhtaryu',
      rawBody: 'A/c X7854 debited INR 7266.00 Dt 08-10-26 08:15:28 to tauseefakhtaryu thru UPI:628162674856-PNB',
      sender: 'PNB',
      timestamp: now,
    );

    test('matchesTransaction returns true for identical id', () {
      final tx2 = tx1.copyWith(merchant: 'Different Merchant');
      expect(StorageService.matchesTransaction(tx1, tx2), isTrue);
    });

    test('matchesTransaction returns true for identical rawBody with different id', () {
      final tx2 = ParsedTransaction(
        id: 'different_id',
        bankName: tx1.bankName,
        account: tx1.account,
        accountNumber: tx1.accountNumber,
        type: tx1.type,
        amount: tx1.amount,
        merchant: 'Different',
        rawBody: tx1.rawBody,
        sender: tx1.sender,
        timestamp: now.add(const Duration(seconds: 10)),
      );
      expect(StorageService.matchesTransaction(tx1, tx2), isTrue);
    });

    test('matchesTransaction returns true for same amount, type, account and close timestamp', () {
      final tx2 = ParsedTransaction(
        id: 'new_id_from_sms_scan',
        bankName: 'Punjab National Bank',
        account: 'Punjab National Bank (..7854)',
        accountNumber: '7854',
        type: 'Debit',
        amount: 7266.0,
        merchant: 'tauseefakhtaryu',
        rawBody: '',
        sender: 'PNB',
        timestamp: now.add(const Duration(seconds: 30)),
      );
      expect(StorageService.matchesTransaction(tx1, tx2), isTrue);
    });

    test('matchesTransaction returns false for different amount', () {
      final tx2 = tx1.copyWith(id: 'different_id', amount: 500.0);
      expect(StorageService.matchesTransaction(tx1, tx2), isFalse);
    });

    test('matchesTransaction returns false for different type (Credit vs Debit)', () {
      final tx2 = tx1.copyWith(id: 'different_id', type: 'Credit');
      expect(StorageService.matchesTransaction(tx1, tx2), isFalse);
    });

    test('addDeletedTransaction and loadDeletedTransactions persists across calls', () async {
      await StorageService.addDeletedTransaction(tx1);
      final deleted = await StorageService.loadDeletedTransactions();
      expect(deleted.length, equals(1));
      expect(deleted.first.amount, equals(7266.0));
      expect(await StorageService.isTransactionDeleted(tx1), isTrue);

      // Verify another instance from re-parsing SMS matches deleted
      const smsBody = 'A/c X7854 debited INR 7266.00 Dt 08-10-26 08:15:28 to tauseefakhtaryu thru UPI:628162674856.Bal INR 973.70 Not u?Fwd this SMS to 9264092640 to block UPI.-PNB';
      final reParsedTx = SmsParser.parse(smsBody, 'Punjab National Bank')!;
      expect(StorageService.matchesTransaction(tx1, reParsedTx), isTrue);
      expect(await StorageService.isTransactionDeleted(reParsedTx), isTrue);
    });

    test('removeDeletedTransaction removes transaction from deleted set on UNDO', () async {
      await StorageService.addDeletedTransaction(tx1);
      expect(await StorageService.isTransactionDeleted(tx1), isTrue);

      await StorageService.removeDeletedTransaction(tx1);
      expect(await StorageService.isTransactionDeleted(tx1), isFalse);
      final remaining = await StorageService.loadDeletedTransactions();
      expect(remaining.isEmpty, isTrue);
    });
  });
}
