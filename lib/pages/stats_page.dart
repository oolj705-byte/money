import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/charts.dart';
import '../widgets/spending_heatmap.dart';
import 'health_panel.dart';

class StatsPage extends StatefulWidget {
  final List<TxRecord> allTransactions;
  final List<AccountModel> accounts;
  final List<CategoryModel> categories;
  final List<InstallmentModel> installments;
  final Map<String, String> settings;
  final VoidCallback onRefresh;

  const StatsPage({
    super.key,
    required this.allTransactions,
    required this.accounts,
    required this.categories,
    required this.installments,
    required this.settings,
    required this.onRefresh,
  });

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  String _view = 'stats'; // stats, health
  String _mode = 'month'; // month, year, custom
  DateTime _anchor = DateTime(DateTime.now().year, DateTime.now().month);
  DateTimeRange _customRange = DateTimeRange(
    start: DateTime.now().subtract(const Duration(days: 30)),
    end: DateTime.now(),
  );
  int? _selectedParentId;

  Map<int, double> _offsetMap() {
    final m = <int, double>{};
    for (final t in widget.allTransactions) {
      if (t.txType == 'offset' && t.linkedTxId != null) {
        m[t.linkedTxId!] = (m[t.linkedTxId!] ?? 0) + t.amount;
      }
    }
    return m;
  }

  double _sumNetExpense(DateTime start, DateTime end, Map<int, double> offMap) {
    final s = fmtDate(start);
    final e = '${fmtDate(end)} 23:59:59';
    double total = 0;
    for (final t in widget.allTransactions) {
      if (t.excludeFromStats || t.txType != 'expense') continue;
      if (t.date.compareTo(s) >= 0 && t.date.compareTo(e) <= 0) {
        final net = t.amount - (offMap[t.id] ?? 0);
        if (net > 0) total += net;
      }
    }
    return total;
  }

  String _deltaText(double cur, double prev) {
    if (prev <= 0.01) return cur > 0 ? '新增' : '持平';
    final pct = ((cur - prev) / prev) * 100;
    return '${pct >= 0 ? '↑' : '↓'} ${pct.abs().toStringAsFixed(1)}%';
  }

  List<TrendPoint> _buildNetWorthTrend(Map<int, double> offMap) {
    double curNet = widget.accounts
        .where((a) => a.includeInNetWorth)
        .fold<double>(0, (s, a) => s + a.balance);
    final now = DateTime.now();
    final pts = <TrendPoint>[];

    double running = curNet;
    for (int i = 0; i < 6; i++) {
      final m = DateTime(now.year, now.month - i, 1);
      final prefix = '${m.year}-${m.month.toString().padLeft(2, '0')}';
      pts.add(TrendPoint('${m.month}月', running));

      double monthDelta = 0;
      for (final t in widget.allTransactions) {
        if (!t.date.startsWith(prefix)) continue;
        if (t.txType == 'income' || t.txType == 'interest' || t.txType == 'offset') {
          monthDelta += t.amount;
        } else if (t.txType == 'expense') {
          monthDelta -= t.amount;
        }
      }
      running -= monthDelta;
    }
    return pts.reversed.toList();
  }

  Widget _buildTopSwitcher() => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.18), borderRadius: BorderRadius.circular(12)),
        child: Row(
          children: [
            _topTab('stats', '收支统计'),
            _topTab('health', '消费体检'),
          ],
        ),
      );

  Widget _topTab(String key, String label) {
    final on = _view == key;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _view = key),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(color: on ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(9)),
          alignment: Alignment.center,
          child: Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: on ? AppColors.primaryDark : Colors.white70)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_view == 'health') {
      return HealthPanel(
        allTransactions: widget.allTransactions,
        accounts: widget.accounts,
        categories: widget.categories,
        installments: widget.installments,
        settings: widget.settings,
        onRefresh: widget.onRefresh,
        topSwitcher: _buildTopSwitcher(),
      );
    }
    final offMap = _offsetMap();
    final catMap = {for (final c in widget.categories) c.id!: c};

    late DateTime start, end, prevStart, prevEnd, yoyStart, yoyEnd;
    if (_mode == 'month') {
      start = DateTime(_anchor.year, _anchor.month, 1);
      end = DateTime(_anchor.year, _anchor.month + 1, 0);
      prevStart = DateTime(_anchor.year, _anchor.month - 1, 1);
      prevEnd = DateTime(_anchor.year, _anchor.month, 0);
      yoyStart = DateTime(_anchor.year - 1, _anchor.month, 1);
      yoyEnd = DateTime(_anchor.year - 1, _anchor.month + 1, 0);
    } else if (_mode == 'year') {
      start = DateTime(_anchor.year, 1, 1);
      end = DateTime(_anchor.year, 12, 31);
      prevStart = DateTime(_anchor.year - 1, 1, 1);
      prevEnd = DateTime(_anchor.year - 1, 12, 31);
      yoyStart = prevStart;
      yoyEnd = prevEnd;
    } else {
      start = _customRange.start;
      end = _customRange.end;
      final span = end.difference(start).inDays + 1;
      prevStart = start.subtract(Duration(days: span));
      prevEnd = start.subtract(const Duration(days: 1));
      yoyStart = DateTime(start.year - 1, start.month, start.day);
      yoyEnd = DateTime(end.year - 1, end.month, end.day);
    }

    final curTotal = _sumNetExpense(start, end, offMap);
    final prevTotal = _sumNetExpense(prevStart, prevEnd, offMap);
    final yoyTotal = _sumNetExpense(yoyStart, yoyEnd, offMap);

    final sStr = fmtDate(start), eStr = '${fmtDate(end)} 23:59:59';
    final parentTotals = <int, double>{};
    final subTotals = <int, Map<String, double>>{};

    for (final t in widget.allTransactions) {
      if (t.excludeFromStats || t.txType != 'expense') continue;
      if (t.date.compareTo(sStr) < 0 || t.date.compareTo(eStr) > 0) continue;
      final net = t.amount - (offMap[t.id] ?? 0);
      if (net <= 0) continue;
      final cat = t.categoryId != null ? catMap[t.categoryId] : null;
      final pid = cat?.parentId ?? cat?.id ?? -1;
      final subName = cat?.parentId != null ? cat!.name : '直接归类';
      parentTotals[pid] = (parentTotals[pid] ?? 0) + net;
      subTotals.putIfAbsent(pid, () => {});
      subTotals[pid]![subName] = (subTotals[pid]![subName] ?? 0) + net;
    }

    final sortedParents = parentTotals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final activePid = (_selectedParentId != null && parentTotals.containsKey(_selectedParentId))
        ? _selectedParentId
        : (sortedParents.isNotEmpty ? sortedParents.first.key : null);

    final slices = <DonutSlice>[];
    for (int i = 0; i < sortedParents.length; i++) {
      final pid = sortedParents[i].key;
      final name = pid == -1 ? '未分类' : (catMap[pid]?.name ?? '未分类');
      slices.add(DonutSlice(name, sortedParents[i].value, AppColors.chartPalette[i % AppColors.chartPalette.length]));
    }

    final activeSubs = activePid != null
        ? (subTotals[activePid]!.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
        : <MapEntry<String, double>>[];
    final activeParentTotal = activePid != null ? (parentTotals[activePid] ?? 0) : 0.0;
    final activeParentName = activePid == null || activePid == -1 ? '未分类' : (catMap[activePid]?.name ?? '未分类');

    final periodTitle = _mode == 'month'
        ? '${_anchor.year}年${_anchor.month}月'
        : (_mode == 'year' ? '${_anchor.year}年' : '${fmtDate(_customRange.start).substring(5)} ~ ${fmtDate(_customRange.end).substring(5)}');

    return ListView(
      padding: const EdgeInsets.only(bottom: 92),
      children: [
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [Color(0xFF16A384), Color(0xFF0F846B)]),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
          ),
          padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 14, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildTopSwitcher(),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('深度报表', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
                  Row(
                    children: [
                      if (_mode != 'custom')
                        IconButton(
                          icon: const Icon(Icons.chevron_left, color: Colors.white),
                          onPressed: () => setState(() => _anchor = _mode == 'month'
                              ? DateTime(_anchor.year, _anchor.month - 1)
                              : DateTime(_anchor.year - 1, _anchor.month)),
                        ),
                      Text(periodTitle, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                      if (_mode != 'custom')
                        IconButton(
                          icon: const Icon(Icons.chevron_right, color: Colors.white),
                          onPressed: () => setState(() => _anchor = _mode == 'month'
                              ? DateTime(_anchor.year, _anchor.month + 1)
                              : DateTime(_anchor.year + 1, _anchor.month)),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _m('当期净支出', '¥ ${fmtMoney(curTotal)}'),
                  _m('较上期环比', _deltaText(curTotal, prevTotal)),
                  _m('较去年同比', _deltaText(curTotal, yoyTotal)),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'month', label: Text('按月')),
              ButtonSegment(value: 'year', label: Text('按年')),
              ButtonSegment(value: 'custom', label: Text('自定义区间')),
            ],
            selected: {_mode},
            onSelectionChanged: (v) async {
              final next = v.first;
              if (next == 'custom') {
                final picked = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2015),
                  lastDate: DateTime(2035),
                  initialDateRange: _customRange,
                );
                if (picked != null) setState(() { _customRange = picked; _mode = 'custom'; });
              } else {
                setState(() => _mode = next);
              }
            },
          ),
        ),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('一级分类占比（点击右侧分类下钻二级）', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                const SizedBox(height: 14),
                if (slices.isEmpty)
                  const Center(child: Padding(padding: EdgeInsets.all(20), child: Text('该时段暂无支出数据', style: TextStyle(color: AppColors.muted))))
                else
                  Row(
                    children: [
                      DonutChart(slices: slices),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          children: sortedParents.take(6).toList().asMap().entries.map((entry) {
                            final idx = entry.key;
                            final pid = entry.value.key;
                            final val = entry.value.value;
                            final pct = curTotal > 0 ? (val / curTotal * 100) : 0;
                            final selected = pid == activePid;
                            return InkWell(
                              onTap: () => setState(() => _selectedParentId = pid),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 6),
                                decoration: BoxDecoration(
                                  color: selected ? AppColors.primaryLight : null,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: AppColors.chartPalette[idx % AppColors.chartPalette.length],
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(child: Text(slices[idx].label, style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis)),
                                    Text('${pct.toStringAsFixed(0)}% · ¥${val.toStringAsFixed(0)}',
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        if (activeSubs.isNotEmpty)
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('二级分类下钻 · $activeParentName', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                      Text('¥ ${fmtMoney(activeParentTotal)}', style: const TextStyle(fontSize: 12, color: AppColors.sub)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ...activeSubs.map((s) {
                    final ratio = activeParentTotal > 0 ? (s.value / activeParentTotal) : 0.0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(s.key, style: const TextStyle(fontSize: 12)),
                              Text('¥${fmtMoney(s.value)} (${(ratio * 100).toStringAsFixed(1)}%)',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                            ],
                          ),
                          const SizedBox(height: 5),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: ratio,
                              minHeight: 7,
                              backgroundColor: const Color(0xFFEDF3F1),
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('近 6 个月净资产趋势', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                TrendLineChart(points: _buildNetWorthTrend(offMap)),
              ],
            ),
          ),
        ),
        SpendingHeatmapCard(allTransactions: widget.allTransactions, anchorMonth: _anchor),
      ],
    );
  }

  Widget _m(String label, String val) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
          const SizedBox(height: 2),
          Text(val, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
        ],
      );
}
