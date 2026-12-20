import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../models/models.dart';
import '../services/csv_service.dart';
import '../services/interest_service.dart';
import '../theme/app_theme.dart';
import 'category_manage_page.dart';
import 'finance_profile_page.dart';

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
    final files = await FilePicker.pickFiles();
    if (files.isEmpty || files.first.path == null) return;
    final file = File(files.first.path!);
    final summary = await CsvService.importXiaoQingZhangCsv(file);
    onRefresh();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(summary.message)));
    }
  }

  Future<void> _exportCsv(BuildContext context) async {
    final f = await CsvService.exportAllToCsv();
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], text: 'money 记账 CSV 备份'));
  }

  Future<void> _exportJson(BuildContext context) async {
    final f = await CsvService.exportAllToJson();
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], text: 'money 完整 JSON 备份'));
  }

  Future<void> _restoreJson(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('从 JSON 备份恢复资料？'),
        content: const Text('恢复后会用所选备份文件中的账户、分类、账单和大件数据覆盖当前内容，确认继续吗？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('选择备份文件'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final files = await FilePicker.pickFiles();
    if (files.isEmpty || files.first.path == null) return;
    final summary = await CsvService.importAllFromJson(File(files.first.path!));
    onRefresh();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(summary.message)));
    }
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
                leading: _ico(Icons.download_rounded, const Color(0xFF149A7C), const Color(0xFFE6F6F2)),
                title: const Text('小青账 CSV 一键导入', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: const Text('自动识别 18 列字段、二级分类、账户与退款金额', style: TextStyle(fontSize: 11, color: AppColors.sub)),
                trailing: const Icon(Icons.chevron_right, color: AppColors.primary),
                onTap: () => _importCsv(context),
              ),
              const Divider(height: 1, indent: 64, color: AppColors.border),
              ListTile(
                leading: _ico(Icons.trending_up_rounded, const Color(0xFF16A34A), const Color(0xFFEAF8EF)),
                title: const Text('立即检查并入账今日利息', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: const Text('App 每次启动也会自动按年化利率补记每日利息', style: TextStyle(fontSize: 11, color: AppColors.sub)),
                trailing: const Icon(Icons.chevron_right, color: AppColors.sub),
                onTap: () => _runInterest(context),
              ),
              const Divider(height: 1, indent: 64, color: AppColors.border),
              ListTile(
                leading: _ico(Icons.ios_share_rounded, const Color(0xFF3B82C4), const Color(0xFFEAF2FA)),
                title: const Text('导出账单为 Excel / CSV', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: const Text('免费无限次导出，方便对账与留存', style: TextStyle(fontSize: 11, color: AppColors.sub)),
                trailing: const Icon(Icons.chevron_right, color: AppColors.sub),
                onTap: () => _exportCsv(context),
              ),
              const Divider(height: 1, indent: 64, color: AppColors.border),
              ListTile(
                leading: _ico(Icons.backup_rounded, const Color(0xFF7C5CE6), const Color(0xFFF2EEFD)),
                title: const Text('导出完整 JSON 备份', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: const Text('包含账单、账户、分期与大件成本，可分享至网盘留存', style: TextStyle(fontSize: 11, color: AppColors.sub)),
                trailing: const Icon(Icons.chevron_right, color: AppColors.sub),
                onTap: () => _exportJson(context),
              ),
              const Divider(height: 1, indent: 64, color: AppColors.border),
              ListTile(
                leading: _ico(Icons.restore_rounded, const Color(0xFF149A7C), const Color(0xFFE6F6F2)),
                title: const Text('从 JSON 备份恢复全部资料', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: const Text('一键还原之前导出的 money_backup_*.json 完整备份', style: TextStyle(fontSize: 11, color: AppColors.sub)),
                trailing: const Icon(Icons.chevron_right, color: AppColors.primary),
                onTap: () => _restoreJson(context),
              ),
            ],
          ),
        ),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            children: [
              ListTile(
                leading: _ico(Icons.category_rounded, const Color(0xFFE86F51), const Color(0xFFFDF0EC)),
                title: const Text('分类与图标管理（增删改）', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: Text('当前共有 ${categories.length} 个分类，支持删除与自定义图标', style: const TextStyle(fontSize: 11, color: AppColors.sub)),
                trailing: const Icon(Icons.chevron_right, color: AppColors.primary),
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const CategoryManagePage()));
                  onRefresh();
                },
              ),
              const Divider(height: 1, indent: 64, color: AppColors.border),
              ListTile(
                leading: _ico(Icons.health_and_safety_rounded, const Color(0xFF149A7C), const Color(0xFFE6F6F2)),
                title: const Text('财务身份与体检设置', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: const Text('设置当前身份、参考收入与基础刚需分类', style: TextStyle(fontSize: 11, color: AppColors.sub)),
                trailing: const Icon(Icons.chevron_right, color: AppColors.primary),
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => FinanceProfilePage(categories: categories)));
                  onRefresh();
                },
              ),
              const Divider(height: 1, indent: 64, color: AppColors.border),
              ListTile(
                leading: _ico(Icons.receipt_long_rounded, const Color(0xFFD98A2B), const Color(0xFFFEF4E6)),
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

  Widget _ico(IconData icon, Color fg, Color bg) => Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
        alignment: Alignment.center,
        child: Icon(icon, color: fg, size: 20),
      );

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
