import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/finance_health_service.dart';
import '../theme/app_theme.dart';
import 'finance_profile_page.dart';

class HealthPanel extends StatefulWidget {
  final List<TxRecord> allTransactions;
  final List<AccountModel> accounts;
  final List<CategoryModel> categories;
  final List<InstallmentModel> installments;
  final Map<String, String> settings;
  final VoidCallback onRefresh;
  final Widget topSwitcher;

  const HealthPanel({
    super.key,
    required this.allTransactions,
    required this.accounts,
    required this.categories,
    required this.installments,
    required this.settings,
    required this.onRefresh,
    required this.topSwitcher,
  });

  @override
  State<HealthPanel> createState() => _HealthPanelState();
}

class _HealthPanelState extends State<HealthPanel> {
  bool _isYearly = false;
  DateTime _anchor = DateTime(DateTime.now().year, DateTime.now().month);

  Color _fg(String lv) => lv == 'bad' ? AppColors.expense : (lv == 'warn' ? AppColors.amber : AppColors.primaryDark);
  Color _bg(String lv) => lv == 'bad' ? const Color(0xFFFDEEEE) : (lv == 'warn' ? AppColors.amberBg : AppColors.primaryLight);

  @override
  Widget build(BuildContext context) {
    final report = FinanceHealthEngine.analyze(
      allTransactions: widget.allTransactions,
      accounts: widget.accounts,
      categories: widget.categories,
      installments: widget.installments,
      settings: widget.settings,
      isYearly: _isYearly,
      anchor: _anchor,
    );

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
              widget.topSwitcher,
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(99),
                    onTap: () async {
                      final changed = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(builder: (_) => FinanceProfilePage(categories: widget.categories)),
                      );
                      if (changed == true) widget.onRefresh();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(color: Colors.white.withOpacity(0.18), borderRadius: BorderRadius.circular(99)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.person_outline_rounded, color: Colors.white, size: 14),
                          const SizedBox(width: 4),
                          Text('${report.profile.shortName} · 修改 ›', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.18), borderRadius: BorderRadius.circular(9)),
                    child: Row(
                      children: [
                        _periodBtn('月分析', !_isYearly, () => setState(() => _isYearly = false)),
                        _periodBtn('年分析', _isYearly, () => setState(() => _isYearly = true)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.14), borderRadius: BorderRadius.circular(14)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            InkWell(
                              onTap: () => setState(() => _anchor = _isYearly
                                  ? DateTime(_anchor.year - 1, _anchor.month)
                                  : DateTime(_anchor.year, _anchor.month - 1)),
                              child: const Icon(Icons.chevron_left, color: Colors.white, size: 20),
                            ),
                            Text(report.periodLabel, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                            InkWell(
                              onTap: () => setState(() => _anchor = _isYearly
                                  ? DateTime(_anchor.year + 1, _anchor.month)
                                  : DateTime(_anchor.year, _anchor.month + 1)),
                              child: const Icon(Icons.chevron_right, color: Colors.white, size: 20),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            if (report.badCount > 0) _lamp('${report.badCount} 红'),
                            if (report.warnCount > 0) _lamp('${report.warnCount} 黄'),
                            _lamp('${report.okCount} 绿'),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(report.summaryText, style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.4)),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('核心财务指标', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.sub)),
              Text(report.incomeLabel, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.52,
            ),
            itemCount: report.metrics.length,
            itemBuilder: (_, i) {
              final m = report.metrics[i];
              return Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(child: Text(m.name, style: const TextStyle(fontSize: 11, color: AppColors.sub, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: _bg(m.level), borderRadius: BorderRadius.circular(99)),
                            child: Text(m.badge, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: _fg(m.level))),
                          ),
                        ],
                      ),
                      Text(m.valueText, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.text)),
                      Text(m.refText, style: const TextStyle(fontSize: 10, color: AppColors.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('财务诊断与建议', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.sub)),
                    Text('按重要程度排序', style: TextStyle(fontSize: 11, color: AppColors.muted)),
                  ],
                ),
                const SizedBox(height: 6),
                ...report.diagnoses.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final d = entry.value;
                  return Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: idx == 0 ? null : const BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          margin: const EdgeInsets.only(top: 1),
                          decoration: BoxDecoration(color: _bg(d.level), borderRadius: BorderRadius.circular(8)),
                          alignment: Alignment.center,
                          child: Text('${idx + 1}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _fg(d.level))),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(d.title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                              const SizedBox(height: 3),
                              Text(d.detail, style: const TextStyle(fontSize: 11, color: AppColors.sub, height: 1.45)),
                            ],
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
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 10, 20, 4),
          child: Text('参考线基于通用家庭财务经验，请结合自身实际情况灵活参考。', style: TextStyle(fontSize: 10, color: AppColors.muted), textAlign: TextAlign.center),
        ),
      ],
    );
  }

  Widget _periodBtn(String label, bool on, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: on ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(7)),
          child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: on ? AppColors.primaryDark : Colors.white70)),
        ),
      );

  Widget _lamp(String text) => Container(
        margin: const EdgeInsets.only(left: 5),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.22), borderRadius: BorderRadius.circular(99)),
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
      );
}
