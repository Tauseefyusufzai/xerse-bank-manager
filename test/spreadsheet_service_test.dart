import 'package:flutter_test/flutter_test.dart';
import 'package:bank_tracker/models/transaction.dart';
import 'package:bank_tracker/services/spreadsheet_service.dart';

void main() {
  test('SpreadsheetService generates CSV properly', () {
    final txs = [
      ParsedTransaction(
        bankName: 'Axis Bank',
        account: 'Axis Bank (...1234)',
        accountNumber: '1234',
        type: 'Debit',
        amount: 500.0,
        merchant: 'Zomato',
        rawBody: 'Rs 500 debited from Axis A/c ...1234',
        sender: 'AX-AXISBK',
        timestamp: DateTime(2026, 10, 6, 12, 30),
      ),
      ParsedTransaction(
        bankName: 'ICICI Bank',
        account: 'ICICI Bank (...5678)',
        accountNumber: '5678',
        type: 'Credit',
        amount: 25000.0,
        merchant: 'Salary Credit',
        rawBody: 'Rs 25000 credited to ICICI A/c ...5678',
        sender: 'VM-ICICIB',
        timestamp: DateTime(2026, 10, 6, 13, 0),
      ),
    ];

    final csvContent = SpreadsheetService.generateCsvString(txs);
    expect(csvContent.contains('Axis Bank'), isTrue);
    expect(csvContent.contains('ICICI Bank'), isTrue);
    expect(csvContent.contains('500.00'), isTrue);
    expect(csvContent.contains('25000.00'), isTrue);
    expect(csvContent.contains('Tauseef Yusufzai'), isTrue);
    expect(csvContent.contains('Xerse Bank Manager'), isTrue);
  });
}
