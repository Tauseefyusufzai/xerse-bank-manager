import 'package:flutter/material.dart';
import 'package:telephony/telephony.dart';
import 'models/transaction.dart';
import 'services/sms_parser.dart';
import 'services/storage_service.dart';
import 'screens/dashboard_screen.dart';
import 'screens/accounts_screen.dart';
import 'screens/transactions_screen.dart';
import 'screens/sheet_viewer_screen.dart';
import 'screens/about_screen.dart';
import 'services/spreadsheet_service.dart';
import 'services/widget_sync_service.dart';
import 'widgets/add_transaction_modal.dart';

// Background Receiver (runs even when the app is minimized or phone locked)
@pragma('vm:entry-point')
void backgroundMessageHandler(SmsMessage message) async {
  final tx = SmsParser.parse(message.body ?? '', message.address ?? '');
  if (tx != null) {
    // If user previously deleted this transaction, never re-add it
    final isDeleted = await StorageService.isTransactionDeleted(tx);
    if (isDeleted) return;

    // Save to local storage for in-app spreadsheet
    final existing = await StorageService.loadTransactions();
    if (!existing.any((e) => StorageService.matchesTransaction(e, tx))) {
      existing.insert(0, tx);
      await StorageService.saveTransactions(existing);
    }
  }
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const XerseBankManagerApp());
}

class XerseBankManagerApp extends StatelessWidget {
  const XerseBankManagerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Xerse Bank Manager',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF312E81), // Deep Indigo
          primary: const Color(0xFF312E81),
          secondary: const Color(0xFF10B981), // Emerald
          surface: Colors.white,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
        appBarTheme: const AppBarTheme(
          elevation: 0,
          backgroundColor: Color(0xFF0F172A), // Midnight Navy
          foregroundColor: Colors.white,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          elevation: 0.5,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          color: Colors.white,
        ),
      ),
      home: const MainNavigationScreen(),
    );
  }
}

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  final Telephony _telephony = Telephony.instance;

  int _currentIndex = 0;
  List<ParsedTransaction> _transactions = [];
  List<ParsedTransaction> _deletedTransactions = [];
  bool _isScanning = false;
  String? _targetBankForAccountsTab;

  @override
  void initState() {
    super.initState();
    _loadStoredData();
    _initSmsListener();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetSyncService.initActionHandler(
        onAddTransactionRequested: () {
          if (mounted) {
            _openAddTransactionModal();
          }
        },
      );
    });
  }

  Future<void> _loadStoredData() async {
    final list = await StorageService.loadTransactions();
    final deleted = await StorageService.loadDeletedTransactions();
    if (!mounted) return;
    setState(() {
      _transactions = list;
      _deletedTransactions = deleted;
    });
    await WidgetSyncService.syncFromTransactions(list);
  }

  void _initSmsListener() async {
    final bool? granted = await _telephony.requestPhoneAndSmsPermissions;
    if (granted == true) {
      _telephony.listenIncomingSms(
        onNewMessage: (SmsMessage message) async {
          final tx = SmsParser.parse(message.body ?? '', message.address ?? '');
          if (tx != null) {
            // Check if user previously deleted this transaction
            final isDeleted = _deletedTransactions.any(
              (d) => StorageService.matchesTransaction(d, tx),
            );
            if (isDeleted) return;

            setState(() {
              if (!_transactions.any((e) => StorageService.matchesTransaction(e, tx))) {
                _transactions.insert(0, tx);
              }
            });
            await StorageService.saveTransactions(_transactions);

            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    '⚡ ${tx.type} ₹${tx.amount} logged to Spreadsheet (${tx.bankName})',
                  ),
                  backgroundColor: const Color(0xFF10B981),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          }
        },
        onBackgroundMessage: backgroundMessageHandler,
      );

      // Scan SMS inbox on startup
      _scanInboxSms();
    }
  }

  Future<void> _scanInboxSms() async {
    if (_isScanning) return;
    setState(() => _isScanning = true);

    try {
      final List<SmsMessage> messages = await _telephony.getInboxSms(
        columns: [SmsColumn.ADDRESS, SmsColumn.BODY, SmsColumn.DATE],
        sortOrder: [OrderBy(SmsColumn.DATE, sort: Sort.DESC)],
      );

      int newlyAdded = 0;
      for (var msg in messages.take(250)) {
        final body = msg.body ?? '';
        final sender = msg.address ?? '';
        DateTime? date;
        if (msg.date != null) {
          date = DateTime.fromMillisecondsSinceEpoch(msg.date!);
        }

        final tx = SmsParser.parse(body, sender, date: date);
        if (tx != null) {
          // If transaction was deleted by user, never re-add it!
          final isDeleted = _deletedTransactions.any(
            (d) => StorageService.matchesTransaction(d, tx),
          );
          if (isDeleted) continue;

          final exists = _transactions.any(
            (e) => StorageService.matchesTransaction(e, tx),
          );
          if (!exists) {
            _transactions.add(tx);
            newlyAdded++;
          }
        }
      }

      // Sort by timestamp descending
      _transactions.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      await StorageService.saveTransactions(_transactions);

      setState(() {});

      if (mounted && newlyAdded > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✓ Found $newlyAdded bank transactions from inbox'),
            backgroundColor: const Color(0xFF312E81),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      debugPrint('Inbox scan error: $e');
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  void _onSelectBankFromDashboard(String bank) {
    setState(() {
      _targetBankForAccountsTab = bank;
      _currentIndex = 1; // Switch to Accounts tab
    });
  }

  void _addManualTransaction(ParsedTransaction tx) async {
    setState(() {
      _deletedTransactions.removeWhere((d) => StorageService.matchesTransaction(d, tx));
      _transactions.insert(0, tx);
      _transactions.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    });
    await StorageService.saveTransactions(_transactions);
    await StorageService.saveDeletedTransactions(_deletedTransactions);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '✓ Added ${tx.type} ₹${tx.amount.toStringAsFixed(tx.amount.truncateToDouble() == tx.amount ? 0 : 2)} to ${tx.bankName}',
          ),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _deleteTransaction(ParsedTransaction tx) async {
    final index = _transactions.indexWhere((t) => t.id == tx.id);
    if (index == -1) return;

    setState(() {
      _transactions.removeAt(index);
      if (!_deletedTransactions.any((d) => StorageService.matchesTransaction(d, tx))) {
        _deletedTransactions.add(tx);
      }
    });
    await StorageService.saveTransactions(_transactions);
    await StorageService.saveDeletedTransactions(_deletedTransactions);

    if (mounted) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Deleted ₹${tx.amount.toStringAsFixed(tx.amount.truncateToDouble() == tx.amount ? 0 : 2)} (${tx.merchant})',
          ),
          backgroundColor: const Color(0xFF1E293B),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'UNDO',
            textColor: const Color(0xFF38BDF8),
            onPressed: () async {
              setState(() {
                _transactions.insert(index.clamp(0, _transactions.length), tx);
                _transactions.sort((a, b) => b.timestamp.compareTo(a.timestamp));
                _deletedTransactions.removeWhere((d) => StorageService.matchesTransaction(d, tx));
              });
              await StorageService.saveTransactions(_transactions);
              await StorageService.saveDeletedTransactions(_deletedTransactions);
            },
          ),
        ),
      );
    }
  }

  void _updateTransaction(ParsedTransaction tx) async {
    final index = _transactions.indexWhere((t) => t.id == tx.id);
    if (index != -1) {
      setState(() {
        _transactions[index] = tx;
      });
      await StorageService.saveTransactions(_transactions);
    }
  }

  void _openAddTransactionModal() {
    final existingBanks = _transactions.map((t) => t.bankName).toSet().toList();
    AddTransactionModal.show(
      context,
      onTransactionAdded: _addManualTransaction,
      existingBanks: existingBanks,
    );
  }

  void _openAboutScreen() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const AboutScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardScreen(
        transactions: _transactions,
        onRefresh: _scanInboxSms,
        onSelectBank: _onSelectBankFromDashboard,
        onOpenSpreadsheet: () => setState(() => _currentIndex = 3),
        onAddManual: _openAddTransactionModal,
        onDeleteTransaction: _deleteTransaction,
        onUpdateTransaction: _updateTransaction,
      ),
      AccountsScreen(
        transactions: _transactions,
        initialSelectedBank: _targetBankForAccountsTab,
        onDeleteTransaction: _deleteTransaction,
        onUpdateTransaction: _updateTransaction,
      ),
      TransactionsScreen(
        transactions: _transactions,
        onScanInbox: _scanInboxSms,
        isScanning: _isScanning,
        onAddManual: _openAddTransactionModal,
        onDeleteTransaction: _deleteTransaction,
        onUpdateTransaction: _updateTransaction,
      ),
      SheetViewerScreen(
        transactions: _transactions,
        onRefresh: _scanInboxSms,
        isScanning: _isScanning,
        onDeleteTransaction: _deleteTransaction,
        onUpdateTransaction: _updateTransaction,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/images/xerse_icon.png',
                width: 30,
                height: 30,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 10),
            const Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Bank Manager',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Colors.white,
                      letterSpacing: -0.2,
                    ),
                  ),
                  Text(
                    'By Tauseef Yusufzai',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.white70,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.add_circle_outline_rounded, size: 21),
            tooltip: 'Add Manual Transaction',
            onPressed: _openAddTransactionModal,
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.file_upload_outlined, size: 21),
            tooltip: 'Export Sheet (.CSV)',
            onPressed: () => SpreadsheetService.exportAndShare(_transactions),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: _isScanning
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded, size: 21),
            tooltip: 'Scan SMS Inbox',
            onPressed: _isScanning ? null : _scanInboxSms,
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.info_outline_rounded, size: 21),
            tooltip: 'About & Developer Info',
            onPressed: _openAboutScreen,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: pages[_currentIndex],
      floatingActionButton: (_currentIndex == 0 || _currentIndex == 2)
          ? FloatingActionButton.extended(
              onPressed: _openAddTransactionModal,
              backgroundColor: const Color(0xFF312E81),
              foregroundColor: Colors.white,
              elevation: 3,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Entry', style: TextStyle(fontWeight: FontWeight.bold)),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        elevation: 8,
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFEEF2FF),
        onDestinationSelected: (index) {
          setState(() {
            _currentIndex = index;
            if (index != 1) _targetBankForAccountsTab = null;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded, color: Color(0xFF4338CA)),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_outlined),
            selectedIcon: Icon(Icons.account_balance_rounded, color: Color(0xFF4338CA)),
            label: 'Accounts',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long_rounded, color: Color(0xFF4338CA)),
            label: 'Transactions',
          ),
          NavigationDestination(
            icon: Icon(Icons.table_chart_outlined),
            selectedIcon: Icon(Icons.table_chart_rounded, color: Color(0xFF4338CA)),
            label: 'Spreadsheet',
          ),
        ],
      ),
    );
  }
}
