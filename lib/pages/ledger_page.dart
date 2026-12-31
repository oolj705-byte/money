import 'package:flutter/material.dart';
import '../db/app_db.dart';
import '../models/models.dart';
import '../services/companion_service.dart';
import '../theme/app_theme.dart';
import '../theme/icon_catalog.dart';
import 'add_tx_sheet.dart';

class LedgerPage extends StatefulWidget {
  final List<TxRecord> allTransactions;
  final List<AccountModel> accounts;
  final List<CategoryModel> categories;
  final Map<String, String> settings;
  final VoidCallback onRefresh;
  final VoidCallback? onGoAssets;

  const LedgerPage({
    super.key,
    required this.allTransactions,
    required this.accounts,
    required this.categories,
    required this.settings,
    required this.onRefresh,
    this.onGoAssets,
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

  Widget _txBadge(int? catId, Map<int, CategoryModel> catMap, String txType) {
    if (txType == 'transfer' || txType == 'offset' || txType == 'interest' || txType == 'adjust') {
      return AppIconBadge.txSystem(txType, size: 38);
    }
    final c = catId != null ? catMap[catId] : null;
    final key = (c != null && c.icon.isNotEmpty)
        ? c.icon
        : (c?.parentId != null ? catMap[c!.parentId]?.icon : null);
    return AppIconBadge(iconKey: key, size: 38);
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

    final now = DateTime.now();
    final daysPassed = (_month.year == now.year && _month.month == now.month)
        ? now.day
        : DateTime(_month.year, _month.month + 1, 0).day;
    final dailyAvg = daysPassed > 0 ? (netExpense / daysPassed) : 0.0;
    final expRatio = totalIncome > 0 ? (netExpense / totalIncome).clamp(0.0, 1.0) : (netExpense > 0 ? 1.0 : 0.0);
    final netWorth = widget.accounts.where((a) => a.includeInNetWorth).fold<double>(0, (s, a) => s + a.balance);
    final autoIntCount = widget.accounts.where((a) => a.autoInterest && a.annualRate > 0).length;

    return ListView(
      padding: const EdgeInsets.only(bottom: 100),
      children: [
        EmeraldHero(
          bottomPad: 46,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.18),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: Colors.white.withOpacity(0.24)),
                    ),
                    child: Row(
                      children: [
                        IconButton(icon: const Icon(Icons.chevron_left, color: Colors.white, size: 19), onPressed: () => _shiftMonth(-1), constraints: const BoxConstraints(minWidth: 34, minHeight: 34), padding: EdgeInsets.zero),
                        Text('${_month.year}年 ${_month.month}月', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
                        IconButton(icon: const Icon(Icons.chevron_right, color: Colors.white, size: 19), onPressed: () => _shiftMonth(1), constraints: const BoxConstraints(minWidth: 34, minHeight: 34), padding: EdgeInsets.zero),
                      ],
                    ),
                  ),
                  Builder(builder: (ctx) {
                    final cfg = CompanionConfig.fromSettings(widget.settings);
                    return GestureDetector(
                      onTap: () => CompanionService.showBubble(ctx, cfg, CompanionService.pickForPoke(cfg), forceShow: true),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.20),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: Colors.white.withOpacity(0.32)),
                        ),
                        child: Row(
                          children: [
                            ClipOval(child: Image(image: cfg.avatarProvider, width: 26, height: 26, fit: BoxFit.cover)),
                            const SizedBox(width: 6),
                            Text(cfg.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
              const SizedBox(height: 14),
              Text(totalOffset > 0 ? '本月净支出（已扣退款/AA ¥${fmtMoney(totalOffset)}）' : '本月净支出',
                  style: const TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 2),
              MoneyText(amount: netExpense, intSize: 34, decSize: 18, color: Colors.white),
            ],
          ),
        ),
        // 跨界悬浮财务仪表盘
        Transform.translate(
          offset: const Offset(0, -28),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                boxShadow: [BoxShadow(color: const Color(0xFF0E382E).withOpacity(0.08), blurRadius: 22, offset: const Offset(0, 10))],
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: _deckMetric('本月收入', '¥ ${fmtMoney(totalIncome)}', AppColors.primary)),
                      Expanded(child: _deckMetric('本月结余', '¥ ${fmtMoney(totalIncome - netExpense)}', AppColors.text)),
                      Expanded(child: _deckMetric('日均消费', '¥ ${fmtMoney(dailyAvg)}', AppColors.text)),
                    ],
                  ),
                  const SizedBox(height: 11),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: Row(
                      children: [
                        Expanded(
                          flex: (expRatio * 100).round().clamp(1, 99),
                          child: Container(height: 7, decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFF28C5B), Color(0xFFE86F51)]))),
                        ),
                        const SizedBox(width: 2),
                        Expanded(
                          flex: ((1 - expRatio) * 100).round().clamp(1, 99),
                          child: Container(height: 7, decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF25C29E), Color(0xFF129678)]))),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // 深翠黑金资产快览条
        Transform.translate(
          offset: const Offset(0, -16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: widget.onGoAssets,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFF1E3A34), Color(0xFF2B544B)]),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [BoxShadow(color: const Color(0xFF16342D).withOpacity(0.16), blurRadius: 16, offset: const Offset(0, 6))],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              margin: const EdgeInsets.only(right: 6),
                              decoration: BoxDecoration(
                                color: autoIntCount > 0 ? const Color(0xFF4ADE80) : Colors.white54,
                                shape: BoxShape.circle,
                                boxShadow: autoIntCount > 0 ? [const BoxShadow(color: Color(0xFF4ADE80), blurRadius: 6)] : null,
                              ),
                            ),
                            Text(autoIntCount > 0 ? '$autoIntCount 个账户每日计息中' : '资产与大件总览',
                                style: const TextStyle(color: Colors.white70, fontSize: 11)),
                          ],
                        ),
                        const SizedBox(height: 3),
                        MoneyText(amount: netWorth, prefix: '净资产 ¥ ', intSize: 16, decSize: 12, color: Colors.white),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(color: Colors.white.withOpacity(0.14), borderRadius: BorderRadius.circular(99)),
                      child: const Text('查看资产 ›', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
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
          const EmptyStateCard(
            icon: Icons.receipt_long_rounded,
            title: '本月还没有账单记录',
            subtitle: '点击底部「+」记一笔，或在「我的」中一键导入小青账 CSV',
          )
        else
          ...days.map((day) => _buildDayCard(day, grouped[day]!, accMap, catMap, offsetMap)),
      ],
    );
  }

  Widget _deckMetric(String label, String val, Color c) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: AppColors.sub, fontSize: 10)),
          const SizedBox(height: 3),
          Text(val, style: TextStyle(color: c, fontSize: 13, fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()]), maxLines: 1, overflow: TextOverflow.ellipsis),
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
                Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFFE8F8F3), Color(0xFFD3EFE6)]),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      alignment: Alignment.center,
                      child: Text(dt != null ? '${dt.day}' : '-', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.primaryDark)),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(dt != null ? '${dt.month}月${dt.day}日' : day, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.text)),
                        Text('${dt != null ? weekdayZh(dt.weekday) : ''} · 共 ${list.length} 笔', style: const TextStyle(fontSize: 10, color: AppColors.muted)),
                      ],
                    ),
                  ],
                ),
                Text(
                  '净支 ¥${fmtMoney(dayNetExp)}${dayInc > 0 ? ' · 收 ¥${fmtMoney(dayInc)}' : ''}',
                  style: const TextStyle(fontSize: 11, color: AppColors.sub, fontWeight: FontWeight.w500),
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
                      _txBadge(t.categoryId, catMap, t.txType),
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
                          MoneyText(
                            amount: netAmt,
                            prefix: isExp ? '-' : (isInc ? '+' : ''),
                            intSize: 16,
                            decSize: 11,
                            color: isInc ? AppColors.primary : AppColors.text,
                            decColor: isInc ? AppColors.primary : AppColors.sub,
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
            ListTile(
              leading: const Icon(Icons.edit_outlined, color: AppColors.primary),
              title: const Text('修改 / 编辑这条记录'),
              onTap: () async {
                Navigator.pop(ctx);
                final ok = await showModalBottomSheet<bool>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => AddTxSheet(
                    accounts: widget.accounts,
                    categories: widget.categories,
                    recentExpenses: widget.allTransactions.where((e) => e.txType == 'expense').toList(),
                    editingTx: t,
                  ),
                );
                if (ok == true) widget.onRefresh();
              },
            ),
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
