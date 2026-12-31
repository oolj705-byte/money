import 'package:flutter/material.dart';
import 'db/app_db.dart';
import 'models/models.dart';
import 'pages/add_tx_sheet.dart';
import 'pages/assets_page.dart';
import 'pages/data_page.dart';
import 'pages/ledger_page.dart';
import 'pages/stats_page.dart';
import 'services/interest_service.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MoneyApp());
}

class MoneyApp extends StatelessWidget {
  const MoneyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '薄荷喵',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  bool _loading = true;
  List<AccountModel> _accounts = [];
  List<CategoryModel> _categories = [];
  List<TxRecord> _transactions = [];
  List<InstallmentModel> _installments = [];
  List<BigItemModel> _bigItems = [];
  Map<String, String> _settings = {};

  @override
  void initState() {
    super.initState();
    _initAndLoad();
  }

  Future<void> _initAndLoad() async {
    final interest = await InterestService.settleDailyInterest();
    await _reload();
    if (mounted && interest.count > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已自动入账 ${interest.count} 笔每日利息，共 +¥${fmtMoney(interest.totalAmount)}')),
      );
    }
  }

  Future<void> _reload() async {
    final db = AppDb.instance;
    final accs = await db.getAccounts();
    final cats = await db.getCategories();
    final txs = await db.getTransactions();
    final ins = await db.getInstallments();
    final items = await db.getBigItems();
    final settings = await db.getAllSettings();
    if (!mounted) return;
    setState(() {
      _accounts = accs;
      _categories = cats;
      _transactions = txs;
      _installments = ins;
      _bigItems = items;
      _settings = settings;
      _loading = false;
    });
  }

  Future<void> _openAddSheet() async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AddTxSheet(
        accounts: _accounts,
        categories: _categories,
        recentExpenses: _transactions.where((e) => e.txType == 'expense').toList(),
      ),
    );
    if (ok == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      LedgerPage(
        allTransactions: _transactions,
        accounts: _accounts,
        categories: _categories,
        settings: _settings,
        onRefresh: _reload,
        onGoAssets: () => setState(() => _tab = 2),
      ),
      StatsPage(
        allTransactions: _transactions,
        accounts: _accounts,
        categories: _categories,
        installments: _installments,
        settings: _settings,
        onRefresh: _reload,
      ),
      AssetsPage(accounts: _accounts, installments: _installments, bigItems: _bigItems, onRefresh: _reload),
      DataPage(
        allTransactions: _transactions,
        categories: _categories,
        accountsCount: _accounts.length,
        settings: _settings,
        onRefresh: _reload,
      ),
    ];

    return Scaffold(
      extendBody: true,
      body: _loading ? const Center(child: CircularProgressIndicator()) : IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: SafeArea(
        child: Container(
          margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          height: 64,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.96),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white, width: 1.2),
            boxShadow: [BoxShadow(color: const Color(0xFF0E342B).withOpacity(0.12), blurRadius: 24, offset: const Offset(0, 10))],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _navItem(0, Icons.receipt_long_rounded, '明细'),
              _navItem(1, Icons.pie_chart_rounded, '报表'),
              GestureDetector(
                onTap: _openAddSheet,
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF24C49F), Color(0xFF0E8268)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(color: AppColors.primaryLight, width: 3),
                    boxShadow: [BoxShadow(color: AppColors.primary.withOpacity(0.36), blurRadius: 16, offset: const Offset(0, 6))],
                  ),
                  child: const Icon(Icons.add_rounded, color: Colors.white, size: 28),
                ),
              ),
              _navItem(2, Icons.account_balance_wallet_rounded, '资产'),
              _navItem(3, Icons.person_rounded, '我的'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navItem(int idx, IconData icon, String label) {
    final on = _tab == idx;
    return InkWell(
      onTap: () => setState(() => _tab = idx),
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: 58,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: on ? 18 : 0,
              height: 3,
              margin: const EdgeInsets.only(bottom: 4),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF25C29E), Color(0xFF129678)]),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Icon(icon, size: 22, color: on ? AppColors.primary : AppColors.muted),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 10, color: on ? AppColors.primary : AppColors.muted, fontWeight: on ? FontWeight.w700 : FontWeight.normal)),
          ],
        ),
      ),
    );
  }
}
