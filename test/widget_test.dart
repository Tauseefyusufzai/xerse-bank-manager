import 'package:flutter_test/flutter_test.dart';
import 'package:bank_tracker/services/sms_parser.dart';

void main() {
  test('SmsParser identifies Axis Bank and debit transaction', () {
    const sample = 'Your Axis Bank A/C ending with 1234 has been debited by Rs. 450.00 at Starbucks on 06-10-2026';
    final tx = SmsParser.parse(sample, 'AX-AXISBK');
    expect(tx, isNotNull);
    expect(tx!.amount, 450.0);
    expect(tx.type, 'Debit');
    expect(tx.bankName, 'Axis Bank');
    expect(tx.accountNumber, '1234');
  });

  test('SmsParser identifies ICICI Bank and 1 rupee ₹ debit', () {
    const sample = '₹1.00 debited from ICICI Bank A/C XX5678 to rahul@upi on 06-10-2026 ref 123456';
    final tx = SmsParser.parse(sample, 'VM-ICICIB');
    expect(tx, isNotNull);
    expect(tx!.amount, 1.0);
    expect(tx.type, 'Debit');
    expect(tx.bankName, 'ICICI Bank');
    expect(tx.accountNumber, '5678');
  });

  test('SmsParser identifies Punjab National Bank and credit transaction', () {
    const sample = 'Dear Customer, INR 5,000.00 credited to Punjab National Bank A/C 9012 on 06-10-2026';
    final tx = SmsParser.parse(sample, 'AD-PNBSMS');
    expect(tx, isNotNull);
    expect(tx!.amount, 5000.0);
    expect(tx.type, 'Credit');
    expect(tx.bankName, 'Punjab National Bank');
    expect(tx.accountNumber, '9012');
  });

  test('SmsParser extracts "debited by 1.0" without symbol', () {
    const sample = 'Dear SBI User, A/C 4321 debited by 1.0 on 06-10-2026. Bal 500';
    final tx = SmsParser.parse(sample, 'SBIINB');
    expect(tx, isNotNull);
    expect(tx!.amount, 1.0);
    expect(tx.type, 'Debit');
    expect(tx.bankName, 'State Bank of India');
  });

  test('SmsParser parses HDFC Bank SMS correctly', () {
    const sample = 'UPDATE: INR 1,500.00 debited from HDFC Bank A/c **4321 on 06-OCT-26 towards SWIGGY. Avl bal: INR 22500.50';
    final tx = SmsParser.parse(sample, 'VM-HDFCBK');
    expect(tx, isNotNull);
    expect(tx!.amount, 1500.0);
    expect(tx.type, 'Debit');
    expect(tx.bankName, 'HDFC Bank');
    expect(tx.accountNumber, '4321');
    expect(tx.merchant, 'SWIGGY');
  });

  test('SmsParser parses Bank of Baroda (BOB) debit SMS correctly', () {
    const sample = 'Your A/c No. XX9876 has been debited by Rs.2,500.00 on 06/10/2026 by UPI. Avl Bal: Rs.45000.00 - Bank of Baroda';
    final tx = SmsParser.parse(sample, 'AD-BOBTXN');
    expect(tx, isNotNull);
    expect(tx!.amount, 2500.0);
    expect(tx.type, 'Debit');
    expect(tx.bankName, 'Bank of Baroda');
    expect(tx.accountNumber, '9876');
  });

  test('SmsParser parses Bank of Baroda (BOB) credit SMS correctly', () {
    const sample = 'Dear Customer, Rs.10,000.00 is credited to BOB A/c ending 9876 on 06-Oct-26. Info: SALARY. Avl Bal: Rs.55,000.00';
    final tx = SmsParser.parse(sample, 'VM-BARODA');
    expect(tx, isNotNull);
    expect(tx!.amount, 10000.0);
    expect(tx.type, 'Credit');
    expect(tx.bankName, 'Bank of Baroda');
    expect(tx.accountNumber, '9876');
  });
}
