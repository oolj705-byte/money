import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

class SpendingHeatmapCard extends StatefulWidget {
  final List<TxRecord> allTransactions;
  final DateTime anchorMonth;

  const SpendingHeatmapCard({
    super.key,
    required this.allTransactions,
    required this.anchorMonth,
  });

  @override
  State<SpendingHeatmapCard> createState() => _SpendingHeatmapCardState();
}

class _SpendingHeatmapCardState extends State<SpendingHeatmapCard> {
  String _mode = 'cal'; // cal, year
  String _selectedKey = fmtDate(DateTime.now());

  static const _lvColors = [
    Color(0xFFF1F6F4), // 0: 零消费
    Color(0xFFCBEFE2), // 1: 轻度
    Color(0xFF74D4B5), // 2: 正常
    Color(0xFF1E9F7F), // 3: 偏高
    Color(0xFF0C5F4C), // 4: 高额
  ];

  int _levelOf(double amt, double avgDaily) {
    if (amt <= 0.005) return 0;
    final base = avgDaily > 1 ? avgDaily : 50.0;
    final r = amt / base;
    if (r <= 0.8) return 1;
    if (r <= 1.5) return 2;
    if (r <= 2.5) return 3;
    return 4;
  }

  @override
  Widget build(BuildContext context) {
    final offMap = <int, double>{};
    for (final t in widget.allTransactions) {
      if (t.txType == 'offset' && t.linkedTxId != null) {
        offMap[t.linkedTxId!] = (offMap[t.linkedTxId!] ?? 0) + t.amount;
      }
    }

    final dayAmt = <String, double>{};
    final dayCnt = <String, int>{};
    DateTime? firstTxDate;

    for (final t in widget.allTransactions) {
      if (t.date.length < 10) continue;
      final dk = t.date.substring(0, 10);
      final dt = DateTime.tryParse(dk);
      if (dt != null && (firstTxDate == null || dt.isBefore(firstTxDate))) {
        firstTxDate = DateTime(dt.year, dt.month, dt.day);
      }
      if (t.excludeFromStats || t.txType != 'expense') continue;
      final net = t.amount - (offMap[t.id] ?? 0);
      if (net > 0) {
        dayAmt[dk] = (dayAmt[dk] ?? 0) + net;
        dayCnt[dk] = (dayCnt[dk] ?? 0) + 1;
      }
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final startTrack = firstTxDate ?? today;

    // 计算参考日均（近 90 天有记账以来的真实均值）
    double sum90 = 0;
    int activeDays90 = 0;
    for (int i = 0; i < 90; i++) {
      final d = today.subtract(Duration(days: i));
      if (d.isBefore(startTrack)) break;
      activeDays90++;
      sum90 += dayAmt[fmtDate(d)] ?? 0;
    }
    final avgDaily = activeDays90 > 0 ? (sum90 / activeDays90) : 50.0;

    // 统计本月零消费、全年零消费、最长连续零消费
    int monthZero = 0, yearZero = 0, maxStreak = 0, curStreak = 0;
    final yStart = DateTime(today.year, 1, 1);
    final scanStart = startTrack.isAfter(yStart) ? startTrack : yStart;
    DateTime cur = scanStart;
    while (!cur.isAfter(today)) {
      final k = fmtDate(cur);
      final isZero = (dayAmt[k] ?? 0) <= 0.005;
      if (isZero) {
        yearZero++;
        if (cur.year == widget.anchorMonth.year && cur.month == widget.anchorMonth.month) monthZero++;
        curStreak++;
        if (curStreak > maxStreak) maxStreak = curStreak;
      } else {
        curStreak = 0;
      }
      cur = cur.add(const Duration(days: 1));
    }

    final selDt = DateTime.tryParse(_selectedKey) ?? today;
    final selAmt = dayAmt[_selectedKey] ?? 0;
    final selCnt = dayCnt[_selectedKey] ?? 0;
    final selLv = _levelOf(selAmt, avgDaily);
    const lvNames = ['零消费 ✨', '轻度消费', '正常消费', '偏高消费', '高额支出'];

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('消费热力图', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(color: const Color(0xFFEDF3F1), borderRadius: BorderRadius.circular(9)),
                  child: Row(
                    children: [
                      _modeBtn('月历视图', _mode == 'cal', () => setState(() => _mode = 'cal')),
                      _modeBtn('年度格子', _mode == 'year', () => setState(() => _mode = 'year')),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _zBox('$monthZero 天', '本月零消费')),
                const SizedBox(width: 8),
                Expanded(child: _zBox('$yearZero 天', '全年零消费')),
                const SizedBox(width: 8),
                Expanded(child: _zBox('$maxStreak 天', '最长连续零消费')),
              ],
            ),
            const SizedBox(height: 14),
            if (_mode == 'cal')
              _buildCalendarGrid(dayAmt, startTrack, today, avgDaily)
            else
              _buildYearGrid(dayAmt, startTrack, today, avgDaily),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('参考日均 ¥${avgDaily.toStringAsFixed(1)}', style: const TextStyle(fontSize: 10, color: AppColors.muted)),
                Row(
                  children: [
                    const Text('零消费 ', style: TextStyle(fontSize: 10, color: AppColors.muted)),
                    ..._lvColors.map((c) => Container(
                          width: 11,
                          height: 11,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)),
                        )),
                    const Text(' 高额', style: TextStyle(fontSize: 10, color: AppColors.muted)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF6FBF9),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFD3ECE4)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${selDt.year}年${selDt.month}月${selDt.day}日 ${weekdayZh(selDt.weekday)}',
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(selAmt <= 0.005 ? '零消费日 ✨ 当天无净支出' : '净支出 ¥${fmtMoney(selAmt)} · 共 $selCnt 笔',
                          style: const TextStyle(fontSize: 11, color: AppColors.sub)),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(99)),
                    child: Text(lvNames[selLv], style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primaryDark)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _modeBtn(String lbl, bool on, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(color: on ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(7)),
          child: Text(lbl, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: on ? AppColors.primaryDark : AppColors.sub)),
        ),
      );

  Widget _zBox(String val, String lbl) => Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
        decoration: BoxDecoration(color: const Color(0xFFF6FBF9), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFE1F1EB))),
        child: Column(
          children: [
            Text(val, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.primaryDark)),
            const SizedBox(height: 2),
            Text(lbl, style: const TextStyle(fontSize: 10, color: AppColors.sub)),
          ],
        ),
      );

  Widget _buildCalendarGrid(Map<String, double> dayAmt, DateTime startTrack, DateTime today, double avgDaily) {
    final first = DateTime(widget.anchorMonth.year, widget.anchorMonth.month, 1);
    final daysInMonth = DateTime(widget.anchorMonth.year, widget.anchorMonth.month + 1, 0).day;
    final pad = first.weekday - 1; // 0=Mon..6=Sun
    final totalCells = pad + daysInMonth;

    return Column(
      children: [
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            Text('一', style: TextStyle(fontSize: 10, color: AppColors.muted)),
            Text('二', style: TextStyle(fontSize: 10, color: AppColors.muted)),
            Text('三', style: TextStyle(fontSize: 10, color: AppColors.muted)),
            Text('四', style: TextStyle(fontSize: 10, color: AppColors.muted)),
            Text('五', style: TextStyle(fontSize: 10, color: AppColors.muted)),
            Text('六', style: TextStyle(fontSize: 10, color: AppColors.muted)),
            Text('日', style: TextStyle(fontSize: 10, color: AppColors.muted)),
          ],
        ),
        const SizedBox(height: 6),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 7, crossAxisSpacing: 5, mainAxisSpacing: 5, childAspectRatio: 1.05),
          itemCount: totalCells,
          itemBuilder: (_, idx) {
            if (idx < pad) return const SizedBox.shrink();
            final day = idx - pad + 1;
            final d = DateTime(widget.anchorMonth.year, widget.anchorMonth.month, day);
            final k = fmtDate(d);
            final outOfRange = d.isAfter(today) || d.isBefore(startTrack);
            final amt = dayAmt[k] ?? 0;
            final lv = outOfRange ? -1 : _levelOf(amt, avgDaily);
            final sel = k == _selectedKey;
            final txtCol = lv >= 3 ? Colors.white : (lv == 0 ? const Color(0xFF7C928B) : AppColors.primaryDark);

            return GestureDetector(
              onTap: outOfRange ? null : () => setState(() => _selectedKey = k),
              child: Container(
                decoration: BoxDecoration(
                  color: lv < 0 ? const Color(0xFFF7F9F8) : _lvColors[lv],
                  borderRadius: BorderRadius.circular(10),
                  border: sel ? Border.all(color: AppColors.primaryDark, width: 2) : null,
                ),
                alignment: Alignment.center,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('$day', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: lv < 0 ? AppColors.muted : txtCol)),
                    if (lv >= 0)
                      Text(amt <= 0.005 ? '¥0' : '¥${amt.round()}',
                          style: TextStyle(fontSize: 8.5, color: txtCol.withOpacity(0.9)), maxLines: 1, overflow: TextOverflow.clip),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildYearGrid(Map<String, double> dayAmt, DateTime startTrack, DateTime today, double avgDaily) {
    final endSun = today.add(Duration(days: 7 - today.weekday));
    final startMon = endSun.subtract(const Duration(days: 52 * 7 - 1));
    int lastM = -1;
    final cols = <Widget>[];
    for (int w = 0; w < 52; w++) {
      final cs = startMon.add(Duration(days: w * 7));
      final showM = cs.month != lastM;
      if (showM) lastM = cs.month;
      cols.add(Padding(
        padding: const EdgeInsets.only(right: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 15,
              child: Text(showM ? '${cs.month}月' : '', style: const TextStyle(fontSize: 9, color: AppColors.muted)),
            ),
            ...List.generate(7, (r) {
              final d = cs.add(Duration(days: r));
              final k = fmtDate(d);
              final out = d.isAfter(today) || d.isBefore(startTrack);
              final lv = out ? -1 : _levelOf(dayAmt[k] ?? 0, avgDaily);
              final sel = k == _selectedKey;
              return GestureDetector(
                onTap: out ? null : () => setState(() => _selectedKey = k),
                child: Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.only(bottom: 4),
                  decoration: BoxDecoration(
                    color: lv < 0 ? const Color(0xFFF3F6F5) : _lvColors[lv],
                    borderRadius: BorderRadius.circular(3.5),
                    border: sel ? Border.all(color: AppColors.primaryDark, width: 1.6) : null,
                  ),
                ),
              );
            }),
          ],
        ),
      ));
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      reverse: true,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: cols),
    );
  }
}
