import 'package:flutter_test/flutter_test.dart';
import 'package:csv/csv.dart';

void main() {
  test('CSV converter works with csv.encode', () {
    final rows = [
      ['Date', 'Bank', 'Amount'],
      ['2026-10-06', 'Axis Bank', 100.0],
    ];
    final csvString = csv.encode(rows);
    expect(csvString.contains('Axis Bank'), isTrue);
  });
}
