import 'package:flutter_test/flutter_test.dart';
import 'package:bank_tracker/services/sms_parser.dart';

void main() {
  group('PNB SMS Parsing Tests', () {
    test('Format 1: A/c XX7854 debited INR 20.00 thru UPI', () {
      const body = 'A/c XX7854 debited INR 20.00 Dt 19-06-25 22:07:52 thru UPI:286835724047.Bal INR 605.74 Not u?Fwd this SMS to 9264092640 to block UPI.Download PNB ONE-PNB';
      final tx = SmsParser.parse(body, 'AXPNBSMSS');
      expect(tx, isNotNull);
      expect(tx!.bankName, equals('Punjab National Bank'));
      expect(tx.type, equals('Debit'));
      expect(tx.amount, equals(20.0));
      expect(tx.accountNumber, equals('7854'));
    });

    test('Format 2: Ac XXXX7854 Credited with Rs.4000.00', () {
      const body = 'Ac XXXX7854 Credited with Rs.4000.00,05-12-2024 12:59:43.Avl Bal Rs.10192.04CR.Helpline 18001800/18002021.Check Cash deposit entry in Passbook/PNBOne-PNB';
      final tx = SmsParser.parse(body, 'VMPNBSMS');
      expect(tx, isNotNull);
      expect(tx!.bankName, equals('Punjab National Bank'));
      expect(tx.type, equals('Credit'));
      expect(tx.amount, equals(4000.0));
      expect(tx.accountNumber, equals('7854'));
    });

    test('Format 3: Your a/c XX7854 is credited for INR 2500.00', () {
      const body = 'Your a/c XX7854 is credited for INR 2500.00  on 21-03-24 18:58 through UPI.Available Bal INR 3720.74 (UPI Ref ID 408130268739).Download PNB ONE-PNB';
      final tx = SmsParser.parse(body, 'VMPNBSMS');
      expect(tx, isNotNull);
      expect(tx!.bankName, equals('Punjab National Bank'));
      expect(tx.type, equals('Credit'));
      expect(tx.amount, equals(2500.0));
      expect(tx.accountNumber, equals('7854'));
    });

    test('Format 4: A/c XX7854 debited with Rs.5000.00 ATM card', () {
      const body = 'A/c XX7854 debited with Rs.5000.00,03-10-2024 19:49:51,RRN427719003116  thru card XX7951 . Out of 5 free txn (3 in Metro) on Non-PNB ATM, you utilized 0-Metro and 1-NonMetro. Chrgs applicable as per policy. Bal Rs.2702.84 CR. If not done, fwd SMS to 9264092640 to block card/call 18001800/18002021-PNB';
      final tx = SmsParser.parse(body, 'VMPNBSMS');
      expect(tx, isNotNull);
      expect(tx!.bankName, equals('Punjab National Bank'));
      expect(tx.type, equals('Debit'));
      expect(tx.amount, equals(5000.0));
      expect(tx.accountNumber, equals('7854'));
    });

    test('Format 5: Modern UPI Debit from PNB', () {
      const body = 'PNB: A/c XX7854 debited by Rs. 7266.00 on 08-10-2026. Transferred to TAUSEEF AKHTAR. Avl Bal: Rs 15000.00';
      final tx = SmsParser.parse(body, 'VA-PNBSMS-T');
      expect(tx, isNotNull);
      expect(tx!.bankName, equals('Punjab National Bank'));
      expect(tx.type, equals('Debit'));
      expect(tx.amount, equals(7266.0));
      expect(tx.accountNumber, equals('7854'));
    });

    test('Format 6: Exact PNB RCS Message from user screenshot', () {
      const body = 'A/c X7854 debited INR 7266.00 Dt 08-10-26 08:15:28 to tauseefakhtaryu thru UPI:628162674856.Bal INR 973.70 Not u?Fwd this SMS to 9264092640 to block UPI.-PNB';
      final tx = SmsParser.parse(body, 'Punjab National Bank');
      expect(tx, isNotNull);
      expect(tx!.bankName, equals('Punjab National Bank'));
      expect(tx.type, equals('Debit'));
      expect(tx.amount, equals(7266.0));
      expect(tx.accountNumber, equals('7854'));
      expect(tx.merchant, equals('tauseefakhtaryu'));
      expect(tx.timestamp.year, equals(2026));
      expect(tx.timestamp.month, equals(10));
      expect(tx.timestamp.day, equals(8));
      expect(tx.timestamp.hour, equals(8));
      expect(tx.timestamp.minute, equals(15));
      expect(tx.timestamp.second, equals(28));
    });
  });
}
