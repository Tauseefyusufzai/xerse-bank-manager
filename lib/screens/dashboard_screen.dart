import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/transaction.dart';
import '../widgets/group_modal.dart';
import '../services/storage_service.dart';
import '../services/spreadsheet_service.dart';

enum TimeFilter { daily, monthly, allTime }
enum HeroMetricFocus { netFlow, expense, income }

class DashboardScreen extends StatefulWidget {
  final List<ParsedTransaction> transactions;
  final VoidCallback onRefresh;
  final Function(String bankFilter) onSelectBank;
  final VoidCallback? onOpenSpreadsheet;
  final VoidCallback? onAddManual;
  final Function(ParsedTransaction)? onDeleteTransaction;
  final Function(ParsedTransaction)? onUpdateTransaction;

  const DashboardScreen({
    super.key,
    required this.transactions,
    required this.onRefresh,
    required this.onSelectBank,
    this.onOpenSpreadsheet,
    this.onAddManual,
    this.onDeleteTransaction,
    this.onUpdateTransaction,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  TimeFilter _selectedFilter = TimeFilter.monthly;
  HeroMetricFocus _heroFocus = HeroMetricFocus.netFlow;
  DateTime _selectedDate = DateTime.now();
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  void initState() {
    super.initState();
    _loadHeroFocusPreference();
  }

  Future<void> _loadHeroFocusPreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('dashboard_hero_metric_focus');
      if (saved == 'expense') {
        setState(() => _heroFocus = HeroMetricFocus.expense);
      } else if (saved == 'income') {
        setState(() => _heroFocus = HeroMetricFocus.income);
      } else if (saved == 'netFlow') {
        setState(() => _heroFocus = HeroMetricFocus.netFlow);
      }
    } catch (_) {}
  }

  Future<void> _saveHeroFocusPreference(HeroMetricFocus focus) async {
    setState(() => _heroFocus = focus);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('dashboard_hero_metric_focus', focus.name);
    } catch (_) {}
  }

  List<ParsedTransaction> get _filteredTransactions {
    return widget.transactions.where((tx) {
      if (_selectedFilter == TimeFilter.daily) {
        return tx.timestamp.year == _selectedDate.year &&
            tx.timestamp.month == _selectedDate.month &&
            tx.timestamp.day == _selectedDate.day;
      } else if (_selectedFilter == TimeFilter.monthly) {
        return tx.timestamp.year == _selectedMonth.year &&
            tx.timestamp.month == _selectedMonth.month;
      }
      return true;
    }).toList();
  }

  String _getPeriodTitle(String prefix) {
    final now = DateTime.now();
    if (_selectedFilter == TimeFilter.daily) {
      final isToday = _selectedDate.year == now.year &&
          _selectedDate.month == now.month &&
          _selectedDate.day == now.day;
      final isYesterday = _selectedDate.year == now.year &&
          _selectedDate.month == now.month &&
          _selectedDate.day == now.day - 1;
      if (isToday) return 'TODAY\'S $prefix';
      if (isYesterday) return 'YESTERDAY\'S $prefix';
      return '$prefix ON ${DateFormat('dd MMM yyyy').format(_selectedDate).toUpperCase()}';
    } else if (_selectedFilter == TimeFilter.monthly) {
      final isThisMonth = _selectedMonth.year == now.year && _selectedMonth.month == now.month;
      if (isThisMonth) return 'THIS MONTH\'S $prefix';
      return '$prefix FOR ${DateFormat('MMMM yyyy').format(_selectedMonth).toUpperCase()}';
    }
    return 'ALL TIME $prefix';
  }

  double get _totalExpense {
    return _filteredTransactions
        .where((t) => t.type == 'Debit')
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  double get _totalIncome {
    return _filteredTransactions
        .where((t) => t.type == 'Credit')
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  double get _netBalance => _totalIncome - _totalExpense;

  Map<String, double> get _bankExpenseMap {
    final map = <String, double>{};
    for (var tx in _filteredTransactions.where((t) => t.type == 'Debit')) {
      map[tx.bankName] = (map[tx.bankName] ?? 0) + tx.amount;
    }
    return map;
  }

  String _formatAmount(double amount) {
    return NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: amount.truncateToDouble() == amount ? 0 : 2)
        .format(amount);
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredTransactions;
    final bankExpenses = _bankExpenseMap;

    return RefreshIndicator(
      onRefresh: () async => widget.onRefresh(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Welcome & Filter Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Financial Pulse',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F172A),
                          letterSpacing: -0.5,
                        ),
                      ),
                      Text(
                        DateFormat('EEEE, dd MMMM').format(DateTime.now()),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _buildSegmentedFilter(),
              ],
            ),
            const SizedBox(height: 8),
            _buildDateNavigator(),
            const SizedBox(height: 8),
            // Hero Card Arrangement Selector
            _buildFocusArrangementBar(),
            const SizedBox(height: 12),

            // Top Hero Card (Arranged dynamically by user preference)
            if (_heroFocus == HeroMetricFocus.expense)
              _buildHeroExpenseCard()
            else if (_heroFocus == HeroMetricFocus.income)
              _buildHeroIncomeCard()
            else
              _buildHeroBalanceCard(),

            const SizedBox(height: 12),

            // Secondary Dual Cards below (Tap any card to bring to top)
            if (_heroFocus == HeroMetricFocus.expense)
              Row(
                children: [
                  Expanded(
                    child: _buildMetricCard(
                      title: 'Total Income',
                      amount: _totalIncome,
                      icon: Icons.south_west_rounded,
                      accentColor: const Color(0xFF10B981),
                      gradient: const [Color(0xFFECFDF5), Color(0xFFD1FAE5)],
                      onTap: () => _saveHeroFocusPreference(HeroMetricFocus.income),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildMetricCard(
                      title: 'Net Flow',
                      amount: _netBalance,
                      icon: _netBalance >= 0 ? Icons.trending_up : Icons.trending_down,
                      accentColor: _netBalance >= 0 ? const Color(0xFF312E81) : const Color(0xFFE11D48),
                      gradient: const [Color(0xFFEEF2FF), Color(0xFFE0E7FF)],
                      onTap: () => _saveHeroFocusPreference(HeroMetricFocus.netFlow),
                      isNetFlow: true,
                    ),
                  ),
                ],
              )
            else if (_heroFocus == HeroMetricFocus.income)
              Row(
                children: [
                  Expanded(
                    child: _buildMetricCard(
                      title: 'Total Expense',
                      amount: _totalExpense,
                      icon: Icons.north_east_rounded,
                      accentColor: const Color(0xFFF43F5E),
                      gradient: const [Color(0xFFFFF1F2), Color(0xFFFFE4E6)],
                      onTap: () => _saveHeroFocusPreference(HeroMetricFocus.expense),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildMetricCard(
                      title: 'Net Flow',
                      amount: _netBalance,
                      icon: _netBalance >= 0 ? Icons.trending_up : Icons.trending_down,
                      accentColor: _netBalance >= 0 ? const Color(0xFF312E81) : const Color(0xFFE11D48),
                      gradient: const [Color(0xFFEEF2FF), Color(0xFFE0E7FF)],
                      onTap: () => _saveHeroFocusPreference(HeroMetricFocus.netFlow),
                      isNetFlow: true,
                    ),
                  ),
                ],
              )
            else
              Row(
                children: [
                  Expanded(
                    child: _buildMetricCard(
                      title: 'Total Income',
                      amount: _totalIncome,
                      icon: Icons.south_west_rounded,
                      accentColor: const Color(0xFF10B981),
                      gradient: const [Color(0xFFECFDF5), Color(0xFFD1FAE5)],
                      onTap: () => _saveHeroFocusPreference(HeroMetricFocus.income),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildMetricCard(
                      title: 'Total Expense',
                      amount: _totalExpense,
                      icon: Icons.north_east_rounded,
                      accentColor: const Color(0xFFF43F5E),
                      gradient: const [Color(0xFFFFF1F2), Color(0xFFFFE4E6)],
                      onTap: () => _saveHeroFocusPreference(HeroMetricFocus.expense),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 22),

            // Visual Cash Flow Chart
            _buildInteractiveChart(),
            const SizedBox(height: 22),

            // Groups & Trip/Event Spends
            _buildGroupsSection(),
            const SizedBox(height: 22),

            // Bank Accounts Quick Cards
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Your Bank Accounts',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      SizedBox(width: 6),
                      Flexible(
                        fit: FlexFit.loose,
                        child: Text(
                          '• By Spent',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Color(0xFF6366F1),
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Tap to filter',
                  style: TextStyle(color: Colors.indigo.shade600, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildBankAccountsHorizontalList(),
            const SizedBox(height: 22),

            // Spending Breakdown by Account (Progress Bars)
            if (bankExpenses.isNotEmpty) ...[
              const Text(
                'Spending Distribution',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 10),
              ...bankExpenses.entries.map((entry) {
                final total = _totalExpense > 0 ? _totalExpense : 1.0;
                final percentage = (entry.value / total) * 100;
                final sampleTx = widget.transactions.firstWhere(
                  (t) => t.bankName == entry.key,
                  orElse: () => widget.transactions.first,
                );

                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  elevation: 0.5,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: Colors.grey.shade200),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => widget.onSelectBank(entry.key),
                    child: Padding(
                      padding: const EdgeInsets.all(14.0),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 16,
                                backgroundColor: sampleTx.bankColor.withValues(alpha: 0.12),
                                child: Icon(sampleTx.bankIcon, color: sampleTx.bankColor, size: 18),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  entry.key,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                ),
                              ),
                              Text(
                                _formatAmount(entry.value),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: Color(0xFFE11D48),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: percentage / 100,
                              backgroundColor: Colors.grey.shade100,
                              valueColor: AlwaysStoppedAnimation<Color>(sampleTx.bankColor),
                              minHeight: 6,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              '${percentage.toStringAsFixed(1)}% of total spent',
                              style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 14),
            ],

            // In-App Spreadsheet Engine Banner
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 20),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.table_chart_rounded, color: Color(0xFF34D399), size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'In-App Spreadsheet Engine',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.transactions.length} rows logged • Local CSV & Excel export',
                          style: const TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: widget.onOpenSpreadsheet,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    child: const Text('Open Sheet'),
                  ),
                ],
              ),
            ),

            // Recent Transactions Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Recent Activity',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${filtered.length} entries',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (filtered.isEmpty)
              Card(
                elevation: 0,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: Colors.grey.shade200),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(28.0),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(Icons.receipt_long_outlined, size: 40, color: Colors.grey.shade400),
                        const SizedBox(height: 8),
                        Text(
                          'No transactions recorded for this period',
                          style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              ...filtered.take(6).map((tx) => _buildRecentTxTile(tx)),
          ],
        ),
      ),
    );
  }

  Widget _buildSegmentedFilter() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildPillButton('Daily', TimeFilter.daily),
          _buildPillButton('Monthly', TimeFilter.monthly),
          _buildPillButton('All', TimeFilter.allTime),
        ],
      ),
    );
  }

  Widget _buildPillButton(String title, TimeFilter filter) {
    final isSelected = _selectedFilter == filter;
    return GestureDetector(
      onTap: () => setState(() => _selectedFilter = filter),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? Colors.indigo.shade700 : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            color: isSelected ? Colors.white : Colors.grey.shade700,
          ),
        ),
      ),
    );
  }

  Widget _buildFocusArrangementBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildFocusPill('🔴 Expense at Top', HeroMetricFocus.expense),
          ),
          Expanded(
            child: _buildFocusPill('⚖️ Net Flow', HeroMetricFocus.netFlow),
          ),
          Expanded(
            child: _buildFocusPill('🟢 Income at Top', HeroMetricFocus.income),
          ),
        ],
      ),
    );
  }

  Widget _buildFocusPill(String title, HeroMetricFocus focus) {
    final isSelected = _heroFocus == focus;
    return GestureDetector(
      onTap: () => _saveHeroFocusPreference(focus),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              title,
              maxLines: 1,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? const Color(0xFF0F172A) : Colors.grey.shade600,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroExpenseCard() {
    final periodText = _getPeriodTitle('TOTAL EXPENSE');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1E1117), Color(0xFF4C0519), Color(0xFF881337)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF881337).withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  periodText,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF43F5E).withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.north_east_rounded,
                      color: Color(0xFFFB7185),
                      size: 15,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Outflow',
                      style: TextStyle(
                        color: Color(0xFFFB7185),
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _formatAmount(_totalExpense),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 34,
                fontWeight: FontWeight.bold,
                letterSpacing: -0.5,
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  '${_filteredTransactions.where((t) => t.type == 'Debit').length} debit transactions',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                ),
              ),
              const SizedBox(width: 8),
              const Flexible(
                fit: FlexFit.loose,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.table_chart_rounded, color: Color(0xFFFB7185), size: 14),
                    SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        'In-App Spreadsheet',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeroIncomeCard() {
    final periodText = _getPeriodTitle('TOTAL INCOME');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF042F2E), Color(0xFF064E3B), Color(0xFF047857)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF047857).withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  periodText,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.south_west_rounded,
                      color: Color(0xFF34D399),
                      size: 15,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Inflow',
                      style: TextStyle(
                        color: Color(0xFF34D399),
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _formatAmount(_totalIncome),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 34,
                fontWeight: FontWeight.bold,
                letterSpacing: -0.5,
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  '${_filteredTransactions.where((t) => t.type == 'Credit').length} credit transactions',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                ),
              ),
              const SizedBox(width: 8),
              const Flexible(
                fit: FlexFit.loose,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.table_chart_rounded, color: Color(0xFF34D399), size: 14),
                    SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        'In-App Spreadsheet',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeroBalanceCard() {
    final isPositive = _netBalance >= 0;
    final periodText = _getPeriodTitle(isPositive ? 'NET SURPLUS' : 'NET DEFICIT');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF1E1B4B), Color(0xFF312E81)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E1B4B).withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  periodText,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: (isPositive ? const Color(0xFF10B981) : const Color(0xFFF43F5E)).withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isPositive ? Icons.trending_up : Icons.trending_down,
                      color: isPositive ? const Color(0xFF34D399) : const Color(0xFFFB7185),
                      size: 15,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isPositive ? 'Surplus' : 'Deficit',
                      style: TextStyle(
                        color: isPositive ? const Color(0xFF34D399) : const Color(0xFFFB7185),
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _formatAmount(_netBalance.abs()),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 34,
                fontWeight: FontWeight.bold,
                letterSpacing: -0.5,
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  '${_filteredTransactions.length} transactions processed',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                ),
              ),
              const SizedBox(width: 8),
              const Flexible(
                fit: FlexFit.loose,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.table_chart_rounded, color: Color(0xFF34D399), size: 14),
                    SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        'In-App Spreadsheet',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard({
    required String title,
    required double amount,
    required IconData icon,
    required Color accentColor,
    required List<Color> gradient,
    VoidCallback? onTap,
    bool isNetFlow = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: gradient),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: accentColor.withValues(alpha: 0.25)),
          boxShadow: [
            BoxShadow(
              color: accentColor.withValues(alpha: 0.08),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                CircleAvatar(
                  radius: 13,
                  backgroundColor: accentColor.withValues(alpha: 0.18),
                  child: Icon(icon, color: accentColor, size: 14),
                ),
              ],
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                _formatAmount(amount.abs()),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: accentColor,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.touch_app_rounded, size: 11, color: Colors.grey.shade500),
                const SizedBox(width: 3),
                Expanded(
                  child: Text(
                    'Tap for Top View',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInteractiveChart() {
    return Card(
      elevation: 0.5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Cash Flow Ratio',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildChartLegend(const Color(0xFF10B981), 'Income'),
                    const SizedBox(width: 14),
                    _buildChartLegend(const Color(0xFFF43F5E), 'Expense'),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 160,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceEvenly,
                  maxY: (_totalIncome > _totalExpense ? _totalIncome : _totalExpense) * 1.25 + 5,
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final label = rodIndex == 0 ? 'Income' : 'Expense';
                        return BarTooltipItem(
                          '$label\n${_formatAmount(rod.toY)}',
                          const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        );
                      },
                    ),
                  ),
                  titlesData: const FlTitlesData(
                    leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  barGroups: [
                    BarChartGroupData(
                      x: 0,
                      barRods: [
                        BarChartRodData(
                          toY: _totalIncome,
                          color: const Color(0xFF10B981),
                          width: 36,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                        ),
                        BarChartRodData(
                          toY: _totalExpense,
                          color: const Color(0xFFF43F5E),
                          width: 36,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChartLegend(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildBankAccountsHorizontalList() {
    final recordedBanks = widget.transactions.map((t) => t.bankName).toSet().toList();
    final banks = recordedBanks.isNotEmpty
        ? recordedBanks
        : ['HDFC Bank', 'Bank of Baroda', 'State Bank of India', 'ICICI Bank', 'Axis Bank', 'Punjab National Bank'];

    // Arrange the Bank account Cards based on the Spent (highest spent first)!
    banks.sort((a, b) {
      final spentA = widget.transactions
          .where((t) => t.bankName.toLowerCase() == a.toLowerCase() && t.type == 'Debit')
          .fold(0.0, (sum, t) => sum + t.amount);
      final spentB = widget.transactions
          .where((t) => t.bankName.toLowerCase() == b.toLowerCase() && t.type == 'Debit')
          .fold(0.0, (sum, t) => sum + t.amount);
      return spentB.compareTo(spentA); // Highest spent first!
    });

    return SizedBox(
      height: 138,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: banks.length,
        separatorBuilder: (context, index) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final bank = banks[index];
          final sampleTx = widget.transactions.firstWhere(
            (t) => t.bankName.toLowerCase() == bank.toLowerCase(),
            orElse: () => ParsedTransaction(
              bankName: bank,
              account: bank,
              accountNumber: 'XXXX',
              type: 'Debit',
              amount: 0,
              merchant: '',
              rawBody: '',
              sender: '',
              timestamp: DateTime.now(),
            ),
          );
          final bankColor = sampleTx.bankColor;
          final bankExpenses = widget.transactions
              .where((t) => t.bankName.toLowerCase() == bank.toLowerCase() && t.type == 'Debit')
              .fold(0.0, (s, t) => s + t.amount);
          final isTopSpender = index == 0 && bankExpenses > 0;

          return InkWell(
            onTap: () => widget.onSelectBank(bank),
            borderRadius: BorderRadius.circular(18),
            child: Container(
              width: 175,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [bankColor, bankColor.withValues(alpha: 0.85)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: bankColor.withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Icon(sampleTx.bankIcon, color: Colors.white, size: 22),
                      const SizedBox(width: 6),
                      if (isTopSpender)
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.amber.shade300,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.workspace_premium_rounded, size: 10, color: Color(0xFF78350F)),
                                SizedBox(width: 2),
                                Flexible(
                                  child: Text(
                                    '#1 Top Spend',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Color(0xFF78350F),
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Flexible(
                          child: Text(
                            sampleTx.accountNumber != 'XXXX' ? '•• ${sampleTx.accountNumber}' : '#${index + 1}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bank,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Spent: ${_formatAmount(bankExpenses)}',
                        style: const TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildRecentTxTile(ParsedTransaction tx) {
    final isDebit = tx.type == 'Debit';
    final amountColor = isDebit ? const Color(0xFFE11D48) : const Color(0xFF10B981);
    final sign = isDebit ? '-' : '+';

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0.5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: ListTile(
        onTap: () => _showTxActionsSheet(tx),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        leading: CircleAvatar(
          radius: 18,
          backgroundColor: tx.bankColor.withValues(alpha: 0.12),
          child: Icon(tx.bankIcon, color: tx.bankColor, size: 20),
        ),
        title: Row(
          children: [
            Expanded(
              flex: 3,
              child: Text(
                tx.merchant,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (tx.group != null) ...[
              const SizedBox(width: 4),
              Flexible(
                flex: 2,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: GroupModal.getGroupColor(tx.group!).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(GroupModal.getGroupIcon(tx.group!), size: 10, color: GroupModal.getGroupColor(tx.group!)),
                      const SizedBox(width: 2),
                      Flexible(
                        child: Text(
                          tx.group!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: GroupModal.getGroupColor(tx.group!),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
        subtitle: Text(
          '${tx.bankName} • ${DateFormat('dd MMM, hh:mm a').format(tx.timestamp)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
        ),
        trailing: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 110),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$sign${_formatAmount(tx.amount)}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  height: 1.1,
                  color: amountColor,
                ),
              ),
              const SizedBox(height: 2),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D9488).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'A/C ${tx.accountNumber}',
                  style: const TextStyle(
                    fontSize: 9,
                    height: 1.1,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0D9488),
                  ),
                ),
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }

  Widget _buildDateNavigator() {
    final now = DateTime.now();
    if (_selectedFilter == TimeFilter.daily) {
      final isToday = _selectedDate.year == now.year &&
          _selectedDate.month == now.month &&
          _selectedDate.day == now.day;
      final isYesterday = _selectedDate.year == now.year &&
          _selectedDate.month == now.month &&
          _selectedDate.day == now.day - 1;

      String dateLabel;
      if (isToday) {
        dateLabel = 'Today (${DateFormat('dd MMM').format(_selectedDate)})';
      } else if (isYesterday) {
        dateLabel = 'Yesterday (${DateFormat('dd MMM').format(_selectedDate)})';
      } else {
        dateLabel = DateFormat('EEE, dd MMM yyyy').format(_selectedDate);
      }

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left_rounded, size: 24),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              tooltip: 'Previous Day',
              onPressed: () {
                setState(() {
                  _selectedDate = _selectedDate.subtract(const Duration(days: 1));
                });
              },
            ),
            Expanded(
              child: Center(
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _selectedDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) {
                      setState(() => _selectedDate = picked);
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.calendar_today_rounded, size: 14, color: Color(0xFF4338CA)),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            dateLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: Colors.grey),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!isToday)
                  GestureDetector(
                    onTap: () => setState(() => _selectedDate = DateTime.now()),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      margin: const EdgeInsets.only(right: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEF2FF),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text('Today', style: TextStyle(fontSize: 10, color: Color(0xFF4338CA), fontWeight: FontWeight.bold)),
                    ),
                  ),
                IconButton(
                  icon: const Icon(Icons.chevron_right_rounded, size: 24),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  tooltip: 'Next Day',
                  onPressed: isToday
                      ? null
                      : () {
                          setState(() {
                            _selectedDate = _selectedDate.add(const Duration(days: 1));
                          });
                        },
                ),
              ],
            ),
          ],
        ),
      );
    } else if (_selectedFilter == TimeFilter.monthly) {
      final isCurrentMonth = _selectedMonth.year == now.year && _selectedMonth.month == now.month;
      final monthLabel = isCurrentMonth
          ? '${DateFormat('MMMM yyyy').format(_selectedMonth)} (This Month)'
          : DateFormat('MMMM yyyy').format(_selectedMonth);

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left_rounded, size: 24),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              tooltip: 'Previous Month',
              onPressed: () {
                setState(() {
                  _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1);
                });
              },
            ),
            Expanded(
              child: Center(
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _pickMonthDialog(),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.date_range_rounded, size: 15, color: Color(0xFF4338CA)),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            monthLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: Colors.grey),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!isCurrentMonth)
                  GestureDetector(
                    onTap: () => setState(() => _selectedMonth = DateTime(now.year, now.month)),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      margin: const EdgeInsets.only(right: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEF2FF),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text('This Month', style: TextStyle(fontSize: 10, color: Color(0xFF4338CA), fontWeight: FontWeight.bold)),
                    ),
                  ),
                IconButton(
                  icon: const Icon(Icons.chevron_right_rounded, size: 24),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  tooltip: 'Next Month',
                  onPressed: isCurrentMonth
                      ? null
                      : () {
                          setState(() {
                            _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1);
                          });
                        },
                ),
              ],
            ),
          ],
        ),
      );
    }
    return const SizedBox.shrink();
  }

  void _pickMonthDialog() {
    int tempYear = _selectedMonth.year;
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final now = DateTime.now();
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left_rounded),
                    onPressed: () => setDialogState(() => tempYear--),
                  ),
                  Text('$tempYear', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                  IconButton(
                    icon: const Icon(Icons.chevron_right_rounded),
                    onPressed: tempYear < now.year ? () => setDialogState(() => tempYear++) : null,
                  ),
                ],
              ),
              content: SizedBox(
                width: 280,
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    childAspectRatio: 1.8,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: 12,
                  itemBuilder: (context, index) {
                    final monthIndex = index + 1;
                    final isCurrentSelected = _selectedMonth.year == tempYear && _selectedMonth.month == monthIndex;
                    final isFuture = tempYear == now.year && monthIndex > now.month;
                    final monthName = DateFormat('MMM').format(DateTime(tempYear, monthIndex));

                    return InkWell(
                      onTap: isFuture
                          ? null
                          : () {
                              setState(() {
                                _selectedMonth = DateTime(tempYear, monthIndex);
                              });
                              Navigator.pop(ctx);
                            },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        decoration: BoxDecoration(
                          color: isCurrentSelected
                              ? const Color(0xFF4338CA)
                              : (isFuture ? Colors.grey.shade100 : Colors.indigo.shade50),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          monthName,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: isCurrentSelected
                                ? Colors.white
                                : (isFuture ? Colors.grey.shade400 : const Color(0xFF1E1B4B)),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    setState(() => _selectedMonth = DateTime(now.year, now.month));
                    Navigator.pop(ctx);
                  },
                  child: const Text('Current Month'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Close'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildGroupsSection() {
    final activeGroups = <String, double>{};
    final groupCounts = <String, int>{};

    for (var tx in widget.transactions) {
      if (tx.group != null && tx.group!.isNotEmpty) {
        final g = tx.group!;
        groupCounts[g] = (groupCounts[g] ?? 0) + 1;
        if (tx.type == 'Debit') {
          activeGroups[g] = (activeGroups[g] ?? 0) + tx.amount;
        } else {
          activeGroups[g] = (activeGroups[g] ?? 0);
        }
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      'Event & Trip Groups',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0F172A),
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  SizedBox(width: 6),
                  Flexible(
                    fit: FlexFit.loose,
                    child: Text(
                      '• Marriage, Trips',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Color(0xFFE11D48),
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            TextButton.icon(
              onPressed: () => _showCreateGroupDialog(),
              icon: const Icon(Icons.add_rounded, size: 16),
              label: const Text('New Group', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF4338CA),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (activeGroups.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF2FF),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.label_outline_rounded, color: Color(0xFF4338CA), size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Track Special Spends (Marriage, Trip...)',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F172A)),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Tag transactions to see total event expenses with one tap.',
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => _showCreateGroupDialog(),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                    side: const BorderSide(color: Color(0xFFC7D2FE)),
                  ),
                  child: const Text('+ Group', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF4338CA))),
                ),
              ],
            ),
          )
        else
          SizedBox(
            height: 124,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: activeGroups.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final groupName = activeGroups.keys.elementAt(index);
                final totalSpent = activeGroups[groupName]!;
                final count = groupCounts[groupName] ?? 0;
                final color = GroupModal.getGroupColor(groupName);
                final icon = GroupModal.getGroupIcon(groupName);

                return InkWell(
                  onTap: () {
                    GroupModal.showGroupDetailSheet(
                      context,
                      groupName: groupName,
                      allTransactions: widget.transactions,
                      onTransactionUpdated: (tx) {
                        widget.onUpdateTransaction?.call(tx);
                        setState(() {});
                      },
                      onTransactionDeleted: (tx) {
                        widget.onDeleteTransaction?.call(tx);
                        setState(() {});
                      },
                    );
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: 175,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [color, color.withValues(alpha: 0.82)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: color.withValues(alpha: 0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            CircleAvatar(
                              radius: 14,
                              backgroundColor: Colors.white.withValues(alpha: 0.25),
                              child: Icon(icon, color: Colors.white, size: 16),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '$count txns',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              groupName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Spent: ₹${totalSpent.toStringAsFixed(totalSpent.truncateToDouble() == totalSpent ? 0 : 2)}',
                                maxLines: 1,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  void _showCreateGroupDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.create_new_folder_rounded, color: Color(0xFF4338CA)),
            SizedBox(width: 8),
            Expanded(child: Text('Create Group / Label')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter a label for tracking specific event spending (e.g. Marriage, Trip, Diwali, Renovation):',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'e.g. Marriage, Goa Trip...',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                await StorageService.addGroup(name);
                if (mounted) setState(() {});
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4338CA),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  Future<bool> _showDeleteConfirmDialog(BuildContext context, ParsedTransaction tx) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.delete_forever_rounded, color: Color(0xFFE11D48)),
            SizedBox(width: 8),
            Expanded(child: Text('Delete Transaction?')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Are you sure you want to permanently delete this transaction from your records?',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '₹${tx.amount.toStringAsFixed(2)} • ${tx.type}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: tx.type == 'Debit' ? Colors.red.shade700 : Colors.green.shade700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('Merchant: ${tx.merchant}', style: const TextStyle(fontSize: 12)),
                  Text('Bank: ${tx.bankName} (${tx.accountNumber})', style: const TextStyle(fontSize: 12)),
                  Text(
                    'Date: ${DateFormat('dd MMM yyyy, hh:mm a').format(tx.timestamp)}',
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE11D48),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  void _showTxActionsSheet(ParsedTransaction tx) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final isDebit = tx.type == 'Debit';
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.88,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 14,
                bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: tx.bankColor.withValues(alpha: 0.15),
                              child: Icon(tx.bankIcon, color: tx.bankColor),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tx.merchant,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                  ),
                                  Text(
                                    '${tx.bankName} • ${DateFormat('dd MMM yyyy').format(tx.timestamp)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${isDebit ? '-' : '+'}₹${tx.amount.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                          color: isDebit ? Colors.red.shade700 : Colors.green.shade700,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  // Group / Label Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            const Icon(Icons.label_outline_rounded, size: 16, color: Color(0xFF4338CA)),
                            const SizedBox(width: 6),
                            const Text('Group:', style: TextStyle(fontSize: 13, color: Color(0xFF475569))),
                            const SizedBox(width: 6),
                            if (tx.group != null)
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: GroupModal.getGroupColor(tx.group!).withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    tx.group!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: GroupModal.getGroupColor(tx.group!),
                                    ),
                                  ),
                                ),
                              )
                            else
                              const Text('Untagged', style: TextStyle(fontSize: 12, color: Colors.grey)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      TextButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetCtx);
                          GroupModal.showAssignGroupSheet(
                            context,
                            transaction: tx,
                            allTransactions: widget.transactions,
                            onTransactionUpdated: (updated) {
                              widget.onUpdateTransaction?.call(updated);
                              setState(() {});
                            },
                          );
                        },
                        icon: const Icon(Icons.drive_file_move_outline, size: 16),
                        label: Text(tx.group != null ? 'Change Group' : 'Move to Group'),
                        style: TextButton.styleFrom(foregroundColor: const Color(0xFF4338CA)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Action Buttons: Delete & Export
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            Navigator.pop(sheetCtx);
                            final confirmed = await _showDeleteConfirmDialog(context, tx);
                            if (confirmed && widget.onDeleteTransaction != null) {
                              widget.onDeleteTransaction!(tx);
                              setState(() {});
                            }
                          },
                          icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFE11D48), size: 18),
                          label: const Text('Delete', style: TextStyle(color: Color(0xFFE11D48))),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xFFFECDD3)),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetCtx);
                            SpreadsheetService.exportAndShare([tx]);
                          },
                          icon: const Icon(Icons.file_upload_outlined, size: 18),
                          label: const Text('Export CSV'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
