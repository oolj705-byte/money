import 'package:flutter/material.dart';
import '../db/app_db.dart';
import '../models/models.dart';
import '../services/finance_health_service.dart';
import '../theme/app_theme.dart';
import '../theme/icon_catalog.dart';

class FinanceProfilePage extends StatefulWidget {
  final List<CategoryModel> categories;
  const FinanceProfilePage({super.key, required this.categories});

  @override
  State<FinanceProfilePage> createState() => _FinanceProfilePageState();
}

class _FinanceProfilePageState extends State<FinanceProfilePage> {
  String _identity = 'early';
  final _refIncCtrl = TextEditingController();
  Set<int> _essentialIds = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await FinanceHealthService.loadSettings();
    if (!mounted) return;
    setState(() {
      _identity = s['finance_identity'] ?? 'early';
      _refIncCtrl.text = s['ref_monthly_income'] ?? '';
      _essentialIds = FinanceHealthService.resolveEssentialRootIds(widget.categories, s['essential_cat_ids']);
      _loading = false;
    });
  }

  Future<void> _save() async {
    final db = AppDb.instance;
    await db.setSetting('finance_identity', _identity);
    await db.setSetting('ref_monthly_income', _refIncCtrl.text.trim());
    await db.setSetting('essential_cat_ids', _essentialIds.join(','));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('财务身份与体检设置已保存')));
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final expenseRoots = widget.categories.where((c) => c.type == 'expense' && c.parentId == null && c.id != null).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('财务身份与体检设置')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('1. 选择当前财务身份', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.sub)),
                        const SizedBox(height: 10),
                        ...FinanceHealthService.profiles.map((p) {
                          final on = p.key == _identity;
                          return InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => setState(() => _identity = p.key),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: on ? AppColors.primaryLight : AppColors.bg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: on ? AppColors.primary : AppColors.border, width: on ? 1.5 : 1),
                              ),
                              child: Row(
                                children: [
                                  Icon(on ? Icons.radio_button_checked : Icons.radio_button_off, color: on ? AppColors.primary : AppColors.muted, size: 20),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(p.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                        const SizedBox(height: 2),
                                        Text(p.desc, style: const TextStyle(fontSize: 11, color: AppColors.sub)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('2. 月均参考收入 / 生活费（选填）', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.sub)),
                        const SizedBox(height: 4),
                        const Text('留空则自动按近 3~6 个月账单平滑估算；刚启用或月初未发薪时可在此填基准值。', style: TextStyle(fontSize: 11, color: AppColors.sub)),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _refIncCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(prefixText: '¥ ', hintText: '留空则按历史账单自动估算'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('3. 勾选「基础刚需分类」', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.sub)),
                        const SizedBox(height: 4),
                        const Text('按分类唯一 ID 识别，同名二级分类归属各自上级，互不干扰。', style: TextStyle(fontSize: 11, color: AppColors.sub)),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: expenseRoots.map((c) {
                            final on = _essentialIds.contains(c.id!);
                            final def = IconCatalog.resolve(c.icon);
                            return FilterChip(
                              avatar: Icon(def.icon, size: 15, color: def.fg),
                              label: Text(c.name, style: const TextStyle(fontSize: 12)),
                              selected: on,
                              selectedColor: AppColors.primaryLight,
                              checkmarkColor: AppColors.primaryDark,
                              onSelected: (v) => setState(() {
                                if (v) {
                                  _essentialIds.add(c.id!);
                                } else {
                                  _essentialIds.remove(c.id!);
                                }
                              }),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: _save,
                    child: const Text('保存设置', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
    );
  }
}
