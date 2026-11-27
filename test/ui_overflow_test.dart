import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bank_tracker/models/transaction.dart';
import 'package:bank_tracker/screens/dashboard_screen.dart';
import 'package:bank_tracker/screens/accounts_screen.dart';
import 'package:bank_tracker/screens/transactions_screen.dart';
import 'package:bank_tracker/screens/sheet_viewer_screen.dart';
import 'package:bank_tracker/screens/about_screen.dart';
import 'package:bank_tracker/widgets/add_transaction_modal.dart';
import 'package:bank_tracker/widgets/group_modal.dart';
import 'package:bank_tracker/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  final now = DateTime.now();
  final sampleTransactions = [
    ParsedTransaction(
      id: '1',
      bankName: 'Punjab National Bank',
      account: 'Punjab National Bank (..7854)',
      accountNumber: '7854',
      type: 'Debit',
      amount: 360225.81,
      merchant: 'tauseefakhtaryu super long merchant name here',
      rawBody: 'A/c X7854 debited INR 7266.00 Dt 08-10-26 08:15:28 to tauseefakhtaryu thru UPI:628162674856.-PNB',
      sender: 'PNB',
      timestamp: now,
      group: 'Marriage',
    ),
    ParsedTransaction(
      id: '2',
      bankName: 'ICICI Bank',
      account: 'ICICI Bank (..376)',
      accountNumber: '376',
      type: 'Credit',
      amount: 1735032.04,
      merchant: 'Salary Credit Corp India Pvt Ltd',
      rawBody: 'ICICI Bank Acc XX376 credited Rs 1735032.04',
      sender: 'ICICI',
      timestamp: now.subtract(const Duration(hours: 2)),
      group: 'Goa Family Vacation Trip',
    ),
    ParsedTransaction(
      id: '3',
      bankName: 'State Bank of India',
      account: 'State Bank of India (..9912)',
      accountNumber: '9912',
      type: 'Debit',
      amount: 1250.50,
      merchant: 'ZEPTO MARKETPLACE PRIVATE LIMITED',
      rawBody: 'SBI debit 1250.50',
      sender: 'SBI',
      timestamp: now.subtract(const Duration(days: 1)),
    ),
  ];

  Future<void> pumpAtSize(WidgetTester tester, Widget child, {Size size = const Size(360, 780), double textScale = 1.0}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: size, textScaler: TextScaler.linear(textScale)),
          child: Scaffold(body: child),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('DashboardScreen has no overflow at 360x780 and textScale 1.15', (tester) async {
    await pumpAtSize(
      tester,
      DashboardScreen(
        transactions: sampleTransactions,
        onRefresh: () {},
        onSelectBank: (_) {},
      ),
      size: const Size(360, 780),
      textScale: 1.15,
    );
  });

  testWidgets('AccountsScreen has no overflow at 360x780 and textScale 1.15', (tester) async {
    await pumpAtSize(
      tester,
      AccountsScreen(
        transactions: sampleTransactions,
        initialSelectedBank: 'Punjab National Bank',
      ),
      size: const Size(360, 780),
      textScale: 1.15,
    );
  });

  testWidgets('TransactionsScreen has no overflow at 360x780 and textScale 1.15', (tester) async {
    await pumpAtSize(
      tester,
      TransactionsScreen(
        transactions: sampleTransactions,
        onScanInbox: () {},
      ),
      size: const Size(360, 780),
      textScale: 1.15,
    );
  });

  testWidgets('SheetViewerScreen has no overflow at 360x780 and textScale 1.15', (tester) async {
    await pumpAtSize(
      tester,
      SheetViewerScreen(
        transactions: sampleTransactions,
        onRefresh: () {},
      ),
      size: const Size(360, 780),
      textScale: 1.15,
    );
  });

  testWidgets('AboutScreen has no overflow at 360x780 and textScale 1.15', (tester) async {
    await pumpAtSize(
      tester,
      const AboutScreen(),
      size: const Size(360, 780),
      textScale: 1.15,
    );
  });

  testWidgets('AddTransactionModal has no overflow at 360x780 and textScale 1.15', (tester) async {
    await pumpAtSize(
      tester,
      AddTransactionModal(
        onTransactionAdded: (_) {},
        existingBanks: const ['Punjab National Bank', 'ICICI Bank'],
      ),
      size: const Size(360, 780),
      textScale: 1.15,
    );
  });

  testWidgets('MainNavigationScreen AppBar and NavBar have no overflow at 360x780', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(360, 780), textScaler: TextScaler.linear(1.15)),
        child: XerseBankManagerApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('Modals and Group sheets have no overflow at 360x780 and textScale 1.15', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    late BuildContext rootContext;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(360, 780), textScaler: TextScaler.linear(1.15)),
          child: Builder(
            builder: (ctx) {
              rootContext = ctx;
              return const Scaffold(body: SizedBox.shrink());
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    GroupModal.showGroupDetailSheet(
      rootContext,
      groupName: 'Goa Family Vacation Trip',
      allTransactions: sampleTransactions,
      onTransactionUpdated: (_) {},
      onTransactionDeleted: (_) {},
    );
    await tester.pumpAndSettle();

    Navigator.of(rootContext).pop();
    await tester.pumpAndSettle();

    GroupModal.showAssignGroupSheet(
      rootContext,
      transaction: sampleTransactions.first,
      allTransactions: sampleTransactions,
      onTransactionUpdated: (_) {},
    );
    await tester.pumpAndSettle();

    Navigator.of(rootContext).pop();
    await tester.pumpAndSettle();

    // Also test tapping a transaction card in TransactionsScreen to open details modal
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(360, 780), textScaler: TextScaler.linear(1.15)),
          child: Scaffold(
            body: TransactionsScreen(
              transactions: sampleTransactions,
              onScanInbox: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();
  });
}
