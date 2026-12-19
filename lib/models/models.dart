class AccountModel {
  final int? id;
  final String name;
  final String type; // cash, savings, credit, invest, debt
  final double balance;
  final double creditLimit;
  final int? billingDay;
  final int? dueDay;
  final double annualRate; // 年化利率 %，例如 1.65 表示 1.65%
  final bool autoInterest; // 是否自动每日记账利息收入
  final String? lastInterestDate; // YYYY-MM-DD
  final bool includeInNetWorth;
  final String icon;

  AccountModel({
    this.id,
    required this.name,
    this.type = 'savings',
    this.balance = 0,
    this.creditLimit = 0,
    this.billingDay,
    this.dueDay,
    this.annualRate = 0,
    this.autoInterest = false,
    this.lastInterestDate,
    this.includeInNetWorth = true,
    this.icon = '💳',
  });

  factory AccountModel.fromMap(Map<String, Object?> m) => AccountModel(
        id: m['id'] as int?,
        name: m['name'] as String,
        type: (m['type'] as String?) ?? 'savings',
        balance: (m['balance'] as num?)?.toDouble() ?? 0,
        creditLimit: (m['credit_limit'] as num?)?.toDouble() ?? 0,
        billingDay: m['billing_day'] as int?,
        dueDay: m['due_day'] as int?,
        annualRate: (m['annual_rate'] as num?)?.toDouble() ?? 0,
        autoInterest: ((m['auto_interest'] as int?) ?? 0) == 1,
        lastInterestDate: m['last_interest_date'] as String?,
        includeInNetWorth: ((m['include_in_net_worth'] as int?) ?? 1) == 1,
        icon: (m['icon'] as String?) ?? '💳',
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'type': type,
        'balance': balance,
        'credit_limit': creditLimit,
        'billing_day': billingDay,
        'due_day': dueDay,
        'annual_rate': annualRate,
        'auto_interest': autoInterest ? 1 : 0,
        'last_interest_date': lastInterestDate,
        'include_in_net_worth': includeInNetWorth ? 1 : 0,
        'icon': icon,
      };
}

class CategoryModel {
  final int? id;
  final String name;
  final int? parentId;
  final String type; // expense, income
  final String icon;

  CategoryModel({
    this.id,
    required this.name,
    this.parentId,
    required this.type,
    this.icon = '🏷️',
  });

  factory CategoryModel.fromMap(Map<String, Object?> m) => CategoryModel(
        id: m['id'] as int?,
        name: m['name'] as String,
        parentId: m['parent_id'] as int?,
        type: (m['type'] as String?) ?? 'expense',
        icon: (m['icon'] as String?) ?? '🏷️',
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'parent_id': parentId,
        'type': type,
        'icon': icon,
      };
}

class TxSplit {
  final int? id;
  final int? txId;
  final int accountId;
  final double amount;

  TxSplit({this.id, this.txId, required this.accountId, required this.amount});

  factory TxSplit.fromMap(Map<String, Object?> m) => TxSplit(
        id: m['id'] as int?,
        txId: m['tx_id'] as int?,
        accountId: m['account_id'] as int,
        amount: (m['amount'] as num).toDouble(),
      );

  Map<String, Object?> toMap(int parentTxId) => {
        'tx_id': parentTxId,
        'account_id': accountId,
        'amount': amount,
      };
}

class TxRecord {
  final int? id;
  final String txType; // expense, income, transfer, offset, interest, adjust
  final double amount;
  final double fee;
  final int? categoryId;
  final int? accountId;
  final int? toAccountId;
  final bool isSplit;
  final String date; // YYYY-MM-DD HH:mm:ss
  final String note;
  final String tags; // comma separated
  final bool excludeFromStats;
  final bool excludeFromBudget;
  final String reimburseStatus; // none, pending, done
  final String refundStatus; // none, partial, full
  final int? linkedTxId;
  final String bookName;
  final String? interestKey;
  final List<TxSplit> splits;

  TxRecord({
    this.id,
    required this.txType,
    required this.amount,
    this.fee = 0,
    this.categoryId,
    this.accountId,
    this.toAccountId,
    this.isSplit = false,
    required this.date,
    this.note = '',
    this.tags = '',
    this.excludeFromStats = false,
    this.excludeFromBudget = false,
    this.reimburseStatus = 'none',
    this.refundStatus = 'none',
    this.linkedTxId,
    this.bookName = '默认账本',
    this.interestKey,
    this.splits = const [],
  });

  List<String> get tagList =>
      tags.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  factory TxRecord.fromMap(Map<String, Object?> m, {List<TxSplit> splits = const []}) => TxRecord(
        id: m['id'] as int?,
        txType: m['tx_type'] as String,
        amount: (m['amount'] as num).toDouble(),
        fee: (m['fee'] as num?)?.toDouble() ?? 0,
        categoryId: m['category_id'] as int?,
        accountId: m['account_id'] as int?,
        toAccountId: m['to_account_id'] as int?,
        isSplit: ((m['is_split'] as int?) ?? 0) == 1,
        date: m['date'] as String,
        note: (m['note'] as String?) ?? '',
        tags: (m['tags'] as String?) ?? '',
        excludeFromStats: ((m['exclude_from_stats'] as int?) ?? 0) == 1,
        excludeFromBudget: ((m['exclude_from_budget'] as int?) ?? 0) == 1,
        reimburseStatus: (m['reimburse_status'] as String?) ?? 'none',
        refundStatus: (m['refund_status'] as String?) ?? 'none',
        linkedTxId: m['linked_tx_id'] as int?,
        bookName: (m['book_name'] as String?) ?? '默认账本',
        interestKey: m['interest_key'] as String?,
        splits: splits,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'tx_type': txType,
        'amount': amount,
        'fee': fee,
        'category_id': categoryId,
        'account_id': accountId,
        'to_account_id': toAccountId,
        'is_split': isSplit ? 1 : 0,
        'date': date,
        'note': note,
        'tags': tags,
        'exclude_from_stats': excludeFromStats ? 1 : 0,
        'exclude_from_budget': excludeFromBudget ? 1 : 0,
        'reimburse_status': reimburseStatus,
        'refund_status': refundStatus,
        'linked_tx_id': linkedTxId,
        'book_name': bookName,
        'interest_key': interestKey,
      };
}

class InstallmentModel {
  final int? id;
  final int accountId;
  final String title;
  final double totalAmount;
  final int totalPeriods;
  final int paidPeriods;
  final double monthlyFee;
  final String startDate;

  InstallmentModel({
    this.id,
    required this.accountId,
    required this.title,
    required this.totalAmount,
    required this.totalPeriods,
    this.paidPeriods = 0,
    this.monthlyFee = 0,
    required this.startDate,
  });

  double get perPeriod => totalPeriods > 0 ? totalAmount / totalPeriods + monthlyFee : 0;

  factory InstallmentModel.fromMap(Map<String, Object?> m) => InstallmentModel(
        id: m['id'] as int?,
        accountId: m['account_id'] as int,
        title: m['title'] as String,
        totalAmount: (m['total_amount'] as num).toDouble(),
        totalPeriods: m['total_periods'] as int,
        paidPeriods: (m['paid_periods'] as int?) ?? 0,
        monthlyFee: (m['monthly_fee'] as num?)?.toDouble() ?? 0,
        startDate: m['start_date'] as String,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'account_id': accountId,
        'title': title,
        'total_amount': totalAmount,
        'total_periods': totalPeriods,
        'paid_periods': paidPeriods,
        'monthly_fee': monthlyFee,
        'start_date': startDate,
      };
}

class BigItemModel {
  final int? id;
  final String name;
  final String icon;
  final double price;
  final String buyDate; // YYYY-MM-DD
  final bool retired;
  final String? retireDate;
  final double resalePrice;
  final String note;

  BigItemModel({
    this.id,
    required this.name,
    this.icon = '📱',
    required this.price,
    required this.buyDate,
    this.retired = false,
    this.retireDate,
    this.resalePrice = 0,
    this.note = '',
  });

  int get usedDays {
    final start = DateTime.tryParse(buyDate) ?? DateTime.now();
    final end = (retired && retireDate != null)
        ? (DateTime.tryParse(retireDate!) ?? DateTime.now())
        : DateTime.now();
    final d = end.difference(DateTime(start.year, start.month, start.day)).inDays + 1;
    return d < 1 ? 1 : d;
  }

  double get netCost => (price - resalePrice) < 0 ? 0 : (price - resalePrice);
  double get dailyCost => netCost / usedDays;

  factory BigItemModel.fromMap(Map<String, Object?> m) => BigItemModel(
        id: m['id'] as int?,
        name: m['name'] as String,
        icon: (m['icon'] as String?) ?? '📱',
        price: (m['price'] as num).toDouble(),
        buyDate: m['buy_date'] as String,
        retired: ((m['retired'] as int?) ?? 0) == 1,
        retireDate: m['retire_date'] as String?,
        resalePrice: (m['resale_price'] as num?)?.toDouble() ?? 0,
        note: (m['note'] as String?) ?? '',
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'icon': icon,
        'price': price,
        'buy_date': buyDate,
        'retired': retired ? 1 : 0,
        'retire_date': retireDate,
        'resale_price': resalePrice,
        'note': note,
      };
}
