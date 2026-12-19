import 'package:flutter/material.dart';
import '../db/app_db.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import 'add_tx_sheet.dart';

class LedgerPage extends StatefulWidget {
  final List<TxRecord> allTransactions;
  final List<AccountModel> accounts;
  final List<CategoryModel> categories;
  final VoidCallback onRefresh;

  const LedgerPage({
    super.key,
    required this.allTransactions,
    required this.accounts,
    required this.categories,
    required this.onRefresh,
  });

  @override
  State<LedgerPage> createState() => _LedgerPageState();
}

class _LedgerPageState extends State<LedgerPage> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  String _search = '';
  String _filter = 'all'; // all, offset, split, interest, or tag:<name>

  Map<int, double> _buildOffsetMap() {
    final map = <int, double>{};
    for (final t in widget.allTransactions) {
      if (t.txType == 'offset' && t.linkedTxId != null) {
        map[t.linkedTxId!] = (map[t.linkedTxId!] ?? 0) + t.amount;
      }
    }
    return map;
  }

  String _catLabel(int? catId, Map<int, CategoryModel> catMap) {
    if (catId == null) return '未分类';
    final c = catMap[catId];
    if (c == null) return '未分类';
    if (c.parentId != null && catMap[c.parentId] != null) {
      return '${catMap[c.parentId]!.name} · ${c.name}';
    }
    return c.name;
  }

  String _catIcon(int? catId, Map<int, CategoryModel> catMap, String txType) {
    if (txType == 'transfer') return '🔁';
    if (txType == 'offset') return '↩️';
    if (txType == 'interest') return '📈';
    if (txType == 'adjust') return '⚖️';
    final c = catId != null ? catMap[catId] : null;
    if (c == null) return '🧾';
    if (c.parentId != null && catMap[c.parentId] != null) return catMap[c.parentId]!.icon;
    return c.icon;
  }

  void _shiftMonth(int delta) {
    setState(() => _month = DateTime(_month.year, _month.month + delta));
  }

  @override
  Widget build(BuildContext context) {
    final prefix = '${_month.year}-${_month.month.toString().padLeft(2, '0')}';
    final accMap = {for (final a in widget.accounts) a.id!: a};
    final catMap = {for (final c in widget.categories) c.id!: c};
    final offsetMap = _buildOffsetMap();

    final monthTxs = widget.allTransactions.where((t) => t.date.startsWith(prefix)).toList();

    double netExpense = 0, totalIncome = 0, totalOffset = 0;
    final allTags = <String>{};
    for (final t in monthTxs) {
      allTags.addAll(t.tagList);
      if (t.excludeFromStats) continue;
      if (t.txType == 'expense') {
        final off = offsetMap[t.id] ?? 0;
        totalOffset += off;
        final net = t.amount - off;
        netExpense += net > 0 ? net : 0;
      } else if (t.txType == 'income' || t.txType == 'interest') {
        totalIncome += t.amount;
      }
    }

    final filtered = monthTxs.where((t) {
      if (_filter == 'offset' && !((offsetMap[t.id] ?? 0) > 0 || t.txType == 'offset')) return false;
      if (_filter == 'split' && !t.isSplit) return false;
      if (_filter == 'interest' && t.txType != 'interest') return false;
      if (_filter.startsWith('tag:') && !t.tagList.contains(_filter.substring(4))) return false;
      if (_search.isNotEmpty) {
        final q = _search.toLowerCase();
        final catStr = _catLabel(t.categoryId, catMap).toLowerCase();
        final accStr = (t.accountId != null ? accMap[t.accountId]?.name ?? '' : '').toLowerCase();
        if (!catStr.contains(q) && !t.note.toLowerCase().contains(q) && !t.tags.toLowerCase().contains(q) && !accStr.contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();

    final grouped = <String, List<TxRecord>>{};
    for (final t in filtered) {
      final day = t.date.length >= 10 ? t.date.substring(0, 10) : t.date;
      grouped.putIfAbsent(day, () => []).add(t);
    }
    final days = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    return ListView(
      padding: const EdgeInsets.only(bottom: 92),
      children: [
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [Color(0xFF16A384), Color(0xFF0F846B)], begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
          ),
          padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 14, 20, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.18), borderRadius: BorderRadius.circular(99)),
                    child: Row(
                      children: [
                        IconButton(icon: const Icon(Icons.chevron_left, color: Colors.white, size: 20), onPressed: () => _shiftMonth(-1)),
                        Text('${_month.year}年 ${_month.month}月', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                        IconButton(icon: const Icon(Icons.chevron_right, color: Colors.white, size: 20), onPressed: () => _shiftMonth(1)),
                      ],
                    ),
                  ),
                  const Text('money', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 16)),
                ],
              ),
              const SizedBox(height: 14),
              const Text('本月净支出（已扣退款/AA冲抵）', style: TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 4),
              Text('¥ ${fmtMoney(netExpense)}', style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.bold)),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _heroMetric('本月收入', '¥ ${fmtMoney(totalIncome)}'),
                  _heroMetric('本月结余', '¥ ${fmtMoney(totalIncome - netExpense)}'),
                  _heroMetric('已冲抵', '¥ ${fmtMoney(totalOffset)}'),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: TextField(
            decoration: const InputDecoration(
              hintText: '搜索分类、备注、标签、账户…',
              prefixIcon: Icon(Icons.search, size: 20, color: AppColors.muted),
              fillColor: Colors.white,
            ),
            onChanged: (v) => setState(() => _search = v.trim()),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: [
              _chip('全部', 'all'),
              _chip('有退款/冲抵', 'offset'),
              _chip('组合付款', 'split'),
              _chip('每日利息', 'interest'),
              ...allTags.take(8).map((tag) => _chip('#$tag', 'tag:$tag')),
            ],
          ),
        ),
        if (days.isEmpty)
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: Text('本月暂无账单，点底部「+」记一笔或导入小青账 CSV', style: TextStyle(color: AppColors.muted))),
          )
        else
          ...days.map((day) => _buildDayCard(day, grouped[day]!, accMap, catMap, offsetMap)),
      ],
    );
  }

  Widget _heroMetric(String label, String val) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
          const SizedBox(height: 2),
          Text(val, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
        ],
      );

  Widget _chip(String label, String key) {
    final on = _filter == key;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label, style: TextStyle(fontSize: 12, color: on ? AppColors.primaryDark : AppColors.sub)),
        selected: on,
        selectedColor: AppColors.primaryLight,
        backgroundColor: Colors.white,
        side: BorderSide(color: on ? AppColors.primary : AppColors.border),
        onSelected: (_) => setState(() => _filter = key),
      ),
    );
  }

  Widget _buildDayCard(
    String day,
    List<TxRecord> list,
    Map<int, AccountModel> accMap,
    Map<int, CategoryModel> catMap,
    Map<int, double> offsetMap,
  ) {
    final dt = DateTime.tryParse(day);
    final dayTitle = dt != null ? '${dt.month}月${dt.day}日 ${weekdayZh(dt.weekday)}' : day;
    double dayNetExp = 0, dayInc = 0;
    for (final t in list) {
      if (t.excludeFromStats) continue;
      if (t.txType == 'expense') {
        final net = t.amount - (offsetMap[t.id] ?? 0);
        dayNetExp += net > 0 ? net : 0;
      } else if (t.txType == 'income' || t.txType == 'interest') {
        dayInc += t.amount;
      }
    }

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(dayTitle, style: const TextStyle(fontSize: 12, color: AppColors.sub, fontWeight: FontWeight.w500)),
                Text(
                  '净支 ¥${fmtMoney(dayNetExp)}${dayInc > 0 ? ' · 收 ¥${fmtMoney(dayInc)}' : ''}',
                  style: const TextStyle(fontSize: 12, color: AppColors.sub),
                ),
              ],
            ),
            const Divider(height: 16, color: AppColors.border),
            ...list.map((t) {
              final off = offsetMap[t.id] ?? 0;
              final isExp = t.txType == 'expense';
              final isInc = t.txType == 'income' || t.txType == 'interest' || t.txType == 'offset';
              final netAmt = isExp ? ((t.amount - off) > 0 ? (t.amount - off) : 0.0) : t.amount;
              final title = t.txType == 'transfer'
                  ? '转账 · ${accMap[t.accountId]?.name ?? ''} → ${accMap[t.toAccountId]?.name ?? ''}'
                  : (t.txType == 'offset' ? '退款/AA冲抵' : _catLabel(t.categoryId, catMap));

              String accLabel = t.accountId != null ? (accMap[t.accountId]?.name ?? '') : '';
              if (t.isSplit && t.splits.isNotEmpty) {
                accLabel = '组合付: ${t.splits.map((s) => '${accMap[s.accountId]?.name ?? ''}${s.amount.toStringAsFixed(1)}').join('+')}';
              }

              return InkWell(
                onTap: () => _showTxOptions(t),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(12)),
                        alignment: Alignment.center,
                        child: Text(_catIcon(t.categoryId, catMap, t.txType), style: const TextStyle(fontSize: 18)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 3),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                if (accLabel.isNotEmpty)
                                  Text(accLabel,
                                      style: TextStyle(
                                          fontSize: 11,
                                          color: t.isSplit ? AppColors.blue : AppColors.sub,
                                          fontWeight: t.isSplit ? FontWeight.w600 : FontWeight.normal)),
                                if (off > 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                    decoration: BoxDecoration(color: AppColors.amberBg, borderRadius: BorderRadius.circular(6)),
                                    child: Text('已冲抵 ¥${off.toStringAsFixed(2)}',
                                        style: const TextStyle(fontSize: 10, color: AppColors.amber, fontWeight: FontWeight.w600)),
                                  ),
                                ...t.tagList.map((tg) => Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                      decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(6)),
                                      child: Text('#$tg', style: const TextStyle(fontSize: 10, color: AppColors.sub)),
                                    )),
                                if (t.note.isNotEmpty)
                                  Text(t.note, style: const TextStyle(fontSize: 11, color: AppColors.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${isExp ? '-' : (isInc ? '+' : '')}${fmtMoney(netAmt)}',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: isInc ? AppColors.primary : AppColors.text),
                          ),
                          if (isExp && off > 0)
                            Text('原 -${fmtMoney(t.amount)}',
                                style: const TextStyle(fontSize: 10, color: AppColors.muted, decoration: TextDecoration.lineThrough)),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Future<void> _showTxOptions(TxRecord t) async {
    await showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (t.txType == 'expense')
              ListTile(
                leading: const Icon(Icons.reply, color: AppColors.amber),
                title: const Text('为这笔支出添加退款 / AA 冲抵'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final ok = await showModalBottomSheet<bool>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => AddTxSheet(
                      accounts: widget.accounts,
                      categories: widget.categories,
                      recentExpenses: widget.allTransactions.where((e) => e.txType == 'expense').toList(),
                      prefillOffsetTarget: t,
                    ),
                  );
                  if (ok == true) widget.onRefresh();
                },
              ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: AppColors.expense),
              title: const Text('删除这条记录（同步回退账户余额）', style: TextStyle(color: AppColors.expense)),
              onTap: () async {
                Navigator.pop(ctx);
                await AppDb.instance.deleteTransaction(t);
                widget.onRefresh();
              },
            ),
          ],
        ),
      ),
    );
  }
}
