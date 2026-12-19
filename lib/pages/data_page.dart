import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../db/app_db.dart';
import '../models/models.dart';
import '../services/csv_service.dart';
import '../services/interest_service.dart';
import '../theme/app_theme.dart';

class DataPage extends StatelessWidget {
  final List<TxRecord> allTransactions;
  final List<CategoryModel> categories;
  final VoidCallback onRefresh;

  const DataPage({
    super.key,
    required this.allTransactions,
    required this.categories,
    required this.onRefresh,
  });

  Future<void> _importCsv(BuildContext context) async {
    final res = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['csv', 'txt']);
    if (res == null || res.files.single.path == null) return;
    final file = File(res.files.single.path!);
    final summary = await CsvService.importXiaoQingZhangCsv(file);
    onRefresh();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(summary.message)));
    }
  }

  Future<void> _exportCsv(BuildContext context) async {
    final f = await CsvService.exportAllToCsv();
    await Share.shareXFiles([XFile(f.path)], text: 'money 记账 CSV 备份');
  }

  Future<void> _exportJson(BuildContext context) async {
    final f = await CsvService.exportAllToJson();
    await Share.shareXFiles([XFile(f.path)], text: 'money 完整 JSON 备份');
  }

  Future<void> _runInterest(BuildContext context) async {
    final r = await InterestService.settleDailyInterest();
    onRefresh();
    if (context.mounted) {
      final msg = r.count > 0
          ? '已自动入账 ${r.count} 笔利息收入，共 +¥${fmtMoney(r.totalAmount)}'
          : '今日利息均已结算，或暂无开启自动计息的账户';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendingReimburse = allTransactions.where((t) => t.reimburseStatus == 'pending').toList();

    return ListView(
      padding: const EdgeInsets.only(bottom: 92),
      children: [
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [Color(0xFF16A384), Color(0xFF0F846B)]),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
          ),
          padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 16, 20, 22),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('数据与管理', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.bold)),
              SizedBox(height: 4),
              Text('完全离线本地存储 · 零广告 · 永久免费', style: TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            children: [
              ListTile(
                leading: _ico('📥'),
                title: const Text('小青账 CSV 一键导入', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: const Text('自动识别 18 列字段、二级分类、账户与退款金额', style: TextStyle(fontSize: 11, color: AppColors.sub)),
                trailing: const Icon(Icons.chevron_right, color: AppColors.primary),
                onTap: () => _importCsv(context),
              ),
              const Divider(height: 1, indent: 64, color: AppColors.border),
              ListTile(
                leading: _ico('📈'),
                title: const Text('立即检查并入账今日利息', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: const Text('App 每次启动也会自动按年化利率补记每日利息', style: TextStyle(fontSize: 11, color: AppColors.sub)),
                trailing: const Icon(Icons.chevron_right, color: AppColors.sub),
                onTap: () => _runInterest(context),
              ),
              const Divider(height: 1, indent: 64, color: AppColors.border),
              ListTile(
                leading: _ico('📤'),
                title: const Text('导出账单为 Excel / CSV', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: const Text('免费无限次导出，方便对账与留存', style: TextStyle(fontSize: 11, color: AppColors.sub)),
                trailing: const Icon(Icons.chevron_right, color: AppColors.sub),
                onTap: () => _exportCsv(context),
              ),
              const Divider(height: 1, indent: 64, color: AppColors.border),
              ListTile(
                leading: _ico('💾'),
                title: const Text('导出完整 JSON 备份', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: const Text('包含账单、账户、分期与大件成本，可分享至网盘留存', style: TextStyle(fontSize: 11, color: AppColors.sub)),
                trailing: const Icon(Icons.chevron_right, color: AppColors.sub),
                onTap: () => _exportJson(context),
              ),
            ],
          ),
        ),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            children: [
              ListTile(
                leading: _ico('🏷️'),
                title: const Text('新增自定义一级 / 二级分类', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: Text('当前共有 ${categories.length} 个分类', style: const TextStyle(fontSize: 11, color: AppColors.sub)),
                trailing: const Icon(Icons.chevron_right, color: AppColors.sub),
                onTap: () => _addCategoryDialog(context),
              ),
              const Divider(height: 1, indent: 64, color: AppColors.border),
              ListTile(
                leading: _ico('🔄'),
                title: const Text('待报销 / 垫付追踪', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: Text('当前有 ${pendingReimburse.length} 笔待报销记录', style: const TextStyle(fontSize: 11, color: AppColors.sub)),
                trailing: const Icon(Icons.chevron_right, color: AppColors.sub),
                onTap: () => _showReimburseDialog(context, pendingReimburse),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _ico(String emoji) => Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(12)),
        alignment: Alignment.center,
        child: Text(emoji, style: const TextStyle(fontSize: 18)),
      );

  Future<void> _addCategoryDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    String type = 'expense';
    int? parentId;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final roots = categories.where((c) => c.type == type && c.parentId == null).toList();
          return AlertDialog(
            title: const Text('新增分类'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: type,
                  decoration: const InputDecoration(labelText: '收支类型'),
                  items: const [
                    DropdownMenuItem(value: 'expense', child: Text('支出分类')),
                    DropdownMenuItem(value: 'income', child: Text('收入分类')),
                  ],
                  onChanged: (v) => setS(() {
                    type = v ?? 'expense';
                    parentId = null;
                  }),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int?>(
                  value: parentId,
                  decoration: const InputDecoration(labelText: '所属一级分类（不选则创建为一级）'),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('作为一级分类')),
                    ...roots.map((r) => DropdownMenuItem<int?>(value: r.id, child: Text('${r.icon} ${r.name}'))),
                  ],
                  onChanged: (v) => setS(() => parentId = v),
                ),
                const SizedBox(height: 10),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: '分类名称')),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
              FilledButton(
                onPressed: () async {
                  if (nameCtrl.text.trim().isEmpty) return;
                  await AppDb.instance.saveCategory(CategoryModel(
                    name: nameCtrl.text.trim(),
                    parentId: parentId,
                    type: type,
                    icon: type == 'income' ? '💰' : '🏷️',
                  ));
                  if (ctx.mounted) Navigator.pop(ctx);
                  onRefresh();
                },
                child: const Text('保存'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showReimburseDialog(BuildContext context, List<TxRecord> list) async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('待报销 / 垫付记录'),
        content: list.isEmpty
            ? const Text('太棒了，当前没有未结清的报销记录！')
            : SizedBox(
                width: double.maxFinite,
                child: ListView(
                  shrinkWrap: true,
                  children: list
                      .map((t) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('¥${fmtMoney(t.amount)} · ${t.note.isEmpty ? '无备注' : t.note}',
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                            subtitle: Text(t.date.substring(0, 10), style: const TextStyle(fontSize: 11)),
                          ))
                      .toList(),
                ),
              ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('关闭'))],
      ),
    );
  }
}
