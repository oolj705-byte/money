import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../models/models.dart';
import '../theme/icon_catalog.dart';

class AppDb {
  AppDb._();
  static final AppDb instance = AppDb._();
  Database? _db;

  Future<Database> get db async {
    if (_db != null) return _db!;
    final dir = await getDatabasesPath();
    final dbPath = p.join(dir, 'money_app.db');
    _db = await openDatabase(
      dbPath,
      version: 1,
      onConfigure: (d) async => await d.execute('PRAGMA foreign_keys = ON'),
      onCreate: _onCreate,
      onOpen: (d) async {
        await d.execute('CREATE TABLE IF NOT EXISTS app_settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
      },
    );
    return _db!;
  }

  Future<void> _onCreate(Database d, int version) async {
    await d.execute('''
      CREATE TABLE accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT UNIQUE NOT NULL,
        type TEXT NOT NULL DEFAULT 'savings',
        balance REAL NOT NULL DEFAULT 0,
        credit_limit REAL NOT NULL DEFAULT 0,
        billing_day INTEGER,
        due_day INTEGER,
        annual_rate REAL NOT NULL DEFAULT 0,
        auto_interest INTEGER NOT NULL DEFAULT 0,
        last_interest_date TEXT,
        include_in_net_worth INTEGER NOT NULL DEFAULT 1,
        icon TEXT NOT NULL DEFAULT '💳'
      )
    ''');
    await d.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        parent_id INTEGER,
        type TEXT NOT NULL,
        icon TEXT NOT NULL DEFAULT '🏷️'
      )
    ''');
    await d.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        tx_type TEXT NOT NULL,
        amount REAL NOT NULL,
        fee REAL NOT NULL DEFAULT 0,
        category_id INTEGER,
        account_id INTEGER,
        to_account_id INTEGER,
        is_split INTEGER NOT NULL DEFAULT 0,
        date TEXT NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        tags TEXT NOT NULL DEFAULT '',
        exclude_from_stats INTEGER NOT NULL DEFAULT 0,
        exclude_from_budget INTEGER NOT NULL DEFAULT 0,
        reimburse_status TEXT NOT NULL DEFAULT 'none',
        refund_status TEXT NOT NULL DEFAULT 'none',
        linked_tx_id INTEGER,
        book_name TEXT NOT NULL DEFAULT '默认账本',
        interest_key TEXT UNIQUE
      )
    ''');
    await d.execute('''
      CREATE TABLE tx_splits (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        tx_id INTEGER NOT NULL REFERENCES transactions(id) ON DELETE CASCADE,
        account_id INTEGER NOT NULL,
        amount REAL NOT NULL
      )
    ''');
    await d.execute('''
      CREATE TABLE installments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id INTEGER NOT NULL,
        title TEXT NOT NULL,
        total_amount REAL NOT NULL,
        total_periods INTEGER NOT NULL,
        paid_periods INTEGER NOT NULL DEFAULT 0,
        monthly_fee REAL NOT NULL DEFAULT 0,
        start_date TEXT NOT NULL
      )
    ''');
    await d.execute('''
      CREATE TABLE big_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        icon TEXT NOT NULL DEFAULT '📱',
        price REAL NOT NULL,
        buy_date TEXT NOT NULL,
        retired INTEGER NOT NULL DEFAULT 0,
        retire_date TEXT,
        resale_price REAL NOT NULL DEFAULT 0,
        note TEXT NOT NULL DEFAULT ''
      )
    ''');
    await _seedDefaults(d);
  }

  Future<void> _seedDefaults(Database d) async {
    final defaultAccounts = [
      {'name': '余额宝', 'type': 'savings', 'balance': 0.0, 'annual_rate': 1.50, 'auto_interest': 0, 'icon': 'acc:alipay'},
      {'name': '零钱通', 'type': 'savings', 'balance': 0.0, 'annual_rate': 1.55, 'auto_interest': 0, 'icon': 'acc:wechat'},
      {'name': '储蓄卡', 'type': 'savings', 'balance': 0.0, 'annual_rate': 0.20, 'auto_interest': 0, 'icon': 'acc:bank'},
      {'name': '信用卡', 'type': 'credit', 'balance': 0.0, 'credit_limit': 10000.0, 'billing_day': 5, 'due_day': 23, 'icon': 'acc:credit'},
    ];
    for (final a in defaultAccounts) {
      await d.insert('accounts', a, conflictAlgorithm: ConflictAlgorithm.ignore);
    }

    final expenseTree = <String, List<String>>{
      '餐饮|ic:restaurant': ['堂食', '外卖', '小吃', '奶茶咖啡', '聚餐'],
      '购物|ic:shopping_bag': ['网购', '日用', '服饰', '数码'],
      '日常|ic:bolt': ['电费', '水费', '话费网费', '房租'],
      '交通|ic:subway': ['地铁公交', '打车', '高铁机票'],
      '娱乐|ic:movie': ['电影', '旅游', '会员订阅'],
      '医疗|ic:medical': ['看病', '买药'],
      '其他|ic:gen_widgets': ['人情往来', '杂项'],
    };
    for (final e in expenseTree.entries) {
      final parts = e.key.split('|');
      final pid = await d.insert('categories', {'name': parts[0], 'type': 'expense', 'icon': parts[1]});
      for (final sub in e.value) {
        await d.insert('categories', {'name': sub, 'parent_id': pid, 'type': 'expense', 'icon': parts[1]});
      }
    }
    final incomeCats = [
      {'name': '工资', 'type': 'income', 'icon': 'ic:work'},
      {'name': '利息收入', 'type': 'income', 'icon': 'ic:trending'},
      {'name': '理财收益', 'type': 'income', 'icon': 'ic:savings'},
      {'name': '其他收益', 'type': 'income', 'icon': 'ic:gift'},
    ];
    for (final c in incomeCats) {
      await d.insert('categories', c);
    }
  }

  Future<List<AccountModel>> getAccounts() async {
    final rows = await (await db).query('accounts', orderBy: 'id ASC');
    return rows.map(AccountModel.fromMap).toList();
  }

  Future<int> saveAccount(AccountModel a) async {
    final d = await db;
    if (a.id == null) {
      return d.insert('accounts', a.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await d.update('accounts', a.toMap(), where: 'id = ?', whereArgs: [a.id]);
    return a.id!;
  }

  Future<void> deleteAccount(int id) async {
    await (await db).delete('accounts', where: 'id = ?', whereArgs: [id]);
  }

  Future<AccountModel> ensureAccount(String name, {String type = 'savings'}) async {
    final clean = name.trim().isEmpty ? '默认账户' : name.trim();
    final d = await db;
    final found = await d.query('accounts', where: 'name = ?', whereArgs: [clean], limit: 1);
    if (found.isNotEmpty) return AccountModel.fromMap(found.first);
    final icon = IconCatalog.guessAccountIcon(clean, type);
    final id = await d.insert('accounts', {'name': clean, 'type': type, 'icon': icon});
    return AccountModel(id: id, name: clean, type: type, icon: icon);
  }

  Future<List<CategoryModel>> getCategories({String? type}) async {
    final rows = await (await db).query(
      'categories',
      where: type != null ? 'type = ?' : null,
      whereArgs: type != null ? [type] : null,
      orderBy: 'parent_id ASC, id ASC',
    );
    return rows.map(CategoryModel.fromMap).toList();
  }

  Future<int> saveCategory(CategoryModel c) async {
    final d = await db;
    if (c.id == null) return d.insert('categories', c.toMap());
    await d.update('categories', c.toMap(), where: 'id = ?', whereArgs: [c.id]);
    return c.id!;
  }

  Future<void> deleteCategory(int id) async {
    final d = await db;
    await d.delete('categories', where: 'id = ? OR parent_id = ?', whereArgs: [id, id]);
  }

  Future<int> ensureCategory(String parentName, String subName, String type) async {
    final d = await db;
    final pClean = parentName.trim().isEmpty ? '其他' : parentName.trim();
    var pRows = await d.query('categories',
        where: 'name = ? AND parent_id IS NULL AND type = ?', whereArgs: [pClean, type], limit: 1);
    int pid;
    if (pRows.isNotEmpty) {
      pid = pRows.first['id'] as int;
    } else {
      pid = await d.insert('categories', {'name': pClean, 'type': type, 'icon': type == 'income' ? 'ic:savings' : 'ic:gen_widgets'});
    }
    final sClean = subName.trim();
    if (sClean.isEmpty) return pid;
    final sRows = await d.query('categories',
        where: 'name = ? AND parent_id = ? AND type = ?', whereArgs: [sClean, pid, type], limit: 1);
    if (sRows.isNotEmpty) return sRows.first['id'] as int;
    return d.insert('categories', {'name': sClean, 'parent_id': pid, 'type': type, 'icon': 'ic:gen_widgets'});
  }

  Future<List<TxRecord>> getTransactions({String? monthPrefix}) async {
    final d = await db;
    final rows = await d.query(
      'transactions',
      where: monthPrefix != null ? 'date LIKE ?' : null,
      whereArgs: monthPrefix != null ? ['$monthPrefix%'] : null,
      orderBy: 'date DESC, id DESC',
    );
    final splitRows = await d.query('tx_splits');
    final splitMap = <int, List<TxSplit>>{};
    for (final s in splitRows) {
      final sp = TxSplit.fromMap(s);
      if (sp.txId != null) splitMap.putIfAbsent(sp.txId!, () => []).add(sp);
    }
    return rows.map((r) => TxRecord.fromMap(r, splits: splitMap[r['id'] as int] ?? const [])).toList();
  }

  Future<void> _applyBalance(Transaction txn, TxRecord tx, int sign) async {
    // sign = +1 on insert, -1 on delete
    if (tx.txType == 'expense') {
      if (tx.isSplit && tx.splits.isNotEmpty) {
        for (final sp in tx.splits) {
          await txn.rawUpdate('UPDATE accounts SET balance = balance - ? WHERE id = ?', [sign * sp.amount, sp.accountId]);
        }
      } else if (tx.accountId != null) {
        await txn.rawUpdate('UPDATE accounts SET balance = balance - ? WHERE id = ?', [sign * (tx.amount + tx.fee), tx.accountId]);
      }
    } else if (tx.txType == 'income' || tx.txType == 'offset' || tx.txType == 'interest') {
      if (tx.accountId != null) {
        await txn.rawUpdate('UPDATE accounts SET balance = balance + ? WHERE id = ?', [sign * (tx.amount - tx.fee), tx.accountId]);
      }
    } else if (tx.txType == 'transfer') {
      if (tx.accountId != null) {
        await txn.rawUpdate('UPDATE accounts SET balance = balance - ? WHERE id = ?', [sign * (tx.amount + tx.fee), tx.accountId]);
      }
      if (tx.toAccountId != null) {
        await txn.rawUpdate('UPDATE accounts SET balance = balance + ? WHERE id = ?', [sign * tx.amount, tx.toAccountId]);
      }
    }
  }

  Future<int> insertTransaction(TxRecord tx, {bool updateBalance = true}) async {
    final d = await db;
    return d.transaction((txn) async {
      final id = await txn.insert('transactions', tx.toMap(), conflictAlgorithm: ConflictAlgorithm.ignore);
      if (id == 0) return 0;
      if (tx.isSplit && tx.splits.isNotEmpty) {
        for (final sp in tx.splits) {
          await txn.insert('tx_splits', sp.toMap(id));
        }
      }
      if (updateBalance) await _applyBalance(txn, tx, 1);
      if (tx.txType == 'offset' && tx.linkedTxId != null) {
        await txn.update('transactions', {'refund_status': 'partial'}, where: 'id = ?', whereArgs: [tx.linkedTxId]);
      }
      return id;
    });
  }

  Future<void> deleteTransaction(TxRecord tx) async {
    if (tx.id == null) return;
    final d = await db;
    await d.transaction((txn) async {
      await _applyBalance(txn, tx, -1);
      await txn.delete('transactions', where: 'id = ?', whereArgs: [tx.id]);
    });
  }

  Future<void> updateTransaction(TxRecord oldTx, TxRecord newTx) async {
    if (oldTx.id == null) return;
    final d = await db;
    await d.transaction((txn) async {
      await _applyBalance(txn, oldTx, -1);
      final map = newTx.toMap()..['id'] = oldTx.id;
      await txn.update('transactions', map, where: 'id = ?', whereArgs: [oldTx.id]);
      await txn.delete('tx_splits', where: 'tx_id = ?', whereArgs: [oldTx.id]);
      if (newTx.isSplit && newTx.splits.isNotEmpty) {
        for (final sp in newTx.splits) {
          await txn.insert('tx_splits', sp.toMap(oldTx.id!));
        }
      }
      await _applyBalance(txn, newTx, 1);
    });
  }

  Future<List<InstallmentModel>> getInstallments() async {
    final rows = await (await db).query('installments', orderBy: 'id DESC');
    return rows.map(InstallmentModel.fromMap).toList();
  }

  Future<int> saveInstallment(InstallmentModel item) async {
    final d = await db;
    if (item.id == null) return d.insert('installments', item.toMap());
    await d.update('installments', item.toMap(), where: 'id = ?', whereArgs: [item.id]);
    return item.id!;
  }

  Future<void> deleteInstallment(int id) async {
    await (await db).delete('installments', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<BigItemModel>> getBigItems() async {
    final rows = await (await db).query('big_items', orderBy: 'retired ASC, buy_date DESC');
    return rows.map(BigItemModel.fromMap).toList();
  }

  Future<int> saveBigItem(BigItemModel item) async {
    final d = await db;
    if (item.id == null) return d.insert('big_items', item.toMap());
    await d.update('big_items', item.toMap(), where: 'id = ?', whereArgs: [item.id]);
    return item.id!;
  }

  Future<void> deleteBigItem(int id) async {
    await (await db).delete('big_items', where: 'id = ?', whereArgs: [id]);
  }

  Future<String?> getSetting(String key) async {
    final rows = await (await db).query('app_settings', where: 'key = ?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setSetting(String key, String value) async {
    await (await db).insert(
      'app_settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, String>> getAllSettings() async {
    final rows = await (await db).query('app_settings');
    return {for (final r in rows) r['key'] as String: r['value'] as String};
  }
}
