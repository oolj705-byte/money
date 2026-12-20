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
      title: 'money',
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
      LedgerPage(allTransactions: _transactions, accounts: _accounts, categories: _categories, onRefresh: _reload),
      StatsPage(
        allTransactions: _transactions,
        accounts: _accounts,
        categories: _categories,
        installments: _installments,
        settings: _settings,
        onRefresh: _reload,
      ),
      AssetsPage(accounts: _accounts, installments: _installments, bigItems: _bigItems, onRefresh: _reload),
      DataPage(allTransactions: _transactions, categories: _categories, onRefresh: _reload),
    ];

    return Scaffold(
      body: _loading ? const Center(child: CircularProgressIndicator()) : IndexedStack(index: _tab, children: pages),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        onPressed: _openAddSheet,
        child: const Icon(Icons.add, size: 28),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomAppBar(
        color: Colors.white,
        surfaceTintColor: Colors.white,
        height: 64,
        notchMargin: 6,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _navItem(0, Icons.receipt_long_outlined, '明细'),
            _navItem(1, Icons.pie_chart_outline, '报表'),
            const SizedBox(width: 44),
            _navItem(2, Icons.account_balance_wallet_outlined, '资产'),
            _navItem(3, Icons.folder_outlined, '数据'),
          ],
        ),
      ),
    );
  }

  Widget _navItem(int idx, IconData icon, String label) {
    final on = _tab == idx;
    return InkWell(
      onTap: () => setState(() => _tab = idx),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: on ? AppColors.primary : AppColors.muted),
            Text(label, style: TextStyle(fontSize: 11, color: on ? AppColors.primary : AppColors.muted, fontWeight: on ? FontWeight.w600 : FontWeight.normal)),
          ],
        ),
      ),
    );
  }
}
