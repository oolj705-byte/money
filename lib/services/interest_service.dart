import '../db/app_db.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

class InterestResult {
  final int count;
  final double totalAmount;
  const InterestResult(this.count, this.totalAmount);
}

class InterestService {
  static Future<InterestResult> settleDailyInterest() async {
    final db = AppDb.instance;
    final accounts = await db.getAccounts();
    final interestCatId = await db.ensureCategory('利息收入', '', 'income');

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayStr = fmtDate(today);

    int postedCount = 0;
    double postedSum = 0;

    for (final acc in accounts) {
      if (!acc.autoInterest || acc.annualRate <= 0 || acc.balance <= 0 || acc.id == null) {
        continue;
      }

      DateTime startDay;
      if (acc.lastInterestDate == null || acc.lastInterestDate!.isEmpty) {
        startDay = today;
      } else {
        final last = DateTime.tryParse(acc.lastInterestDate!);
        if (last == null) {
          startDay = today;
        } else {
          startDay = DateTime(last.year, last.month, last.day).add(const Duration(days: 1));
        }
      }

      if (startDay.isAfter(today)) continue;

      final diff = today.difference(startDay).inDays;
      if (diff > 365) {
        startDay = today.subtract(const Duration(days: 365));
      }

      double runningBalance = acc.balance;
      DateTime cur = startDay;

      while (!cur.isAfter(today)) {
        final dayStr = fmtDate(cur);
        final rawInterest = (runningBalance * (acc.annualRate / 100.0)) / 365.0;
        final daily = double.parse(rawInterest.toStringAsFixed(2));
        if (daily >= 0.01) {
          final insertedId = await db.insertTransaction(
            TxRecord(
              txType: 'interest',
              amount: daily,
              categoryId: interestCatId,
              accountId: acc.id,
              date: '$dayStr 00:05:00',
              note: '自动每日计息（年化 ${acc.annualRate.toStringAsFixed(2)}%）',
              tags: '每日利息',
              interestKey: '${acc.id}_$dayStr',
            ),
            updateBalance: true,
          );
          if (insertedId > 0) {
            postedCount++;
            postedSum += daily;
            runningBalance += daily;
          }
        }
        cur = cur.add(const Duration(days: 1));
      }

      await db.saveAccount(AccountModel(
        id: acc.id,
        name: acc.name,
        type: acc.type,
        balance: double.parse(runningBalance.toStringAsFixed(2)),
        creditLimit: acc.creditLimit,
        billingDay: acc.billingDay,
        dueDay: acc.dueDay,
        annualRate: acc.annualRate,
        autoInterest: acc.autoInterest,
        lastInterestDate: todayStr,
        includeInNetWorth: acc.includeInNetWorth,
        icon: acc.icon,
      ));
    }

    return InterestResult(postedCount, double.parse(postedSum.toStringAsFixed(2)));
  }
}
