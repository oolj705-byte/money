import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../db/app_db.dart';
import '../models/models.dart';
import '../services/companion_service.dart';
import '../services/csv_service.dart';
import '../services/finance_health_service.dart';
import '../services/interest_service.dart';
import '../theme/app_theme.dart';
import 'category_manage_page.dart';
import 'companion_settings_page.dart';
import 'finance_profile_page.dart';

class DataPage extends StatefulWidget {
  final List<TxRecord> allTransactions;
  final List<CategoryModel> categories;
  final int accountsCount;
  final Map<String, String> settings;
  final VoidCallback onRefresh;

  const DataPage({
    super.key,
    required this.allTransactions,
    required this.categories,
    required this.accountsCount,
    required this.settings,
    required this.onRefresh,
  });

  @override
  State<DataPage> createState() => _DataPageState();
}

class _DataPageState extends State<DataPage> {
  int _secretTaps = 0;
  DateTime? _lastTapTime;

  int _calcBookkeepingDays() {
    if (widget.allTransactions.isEmpty) return 0;
    final days = <String>{};
    for (final t in widget.allTransactions) {
      if (t.date.length >= 10) days.add(t.date.substring(0, 10));
    }
    return days.length;
  }

  Future<void> _handleVersionTap() async {
    final now = DateTime.now();
    if (_lastTapTime == null || now.difference(_lastTapTime!).inMilliseconds > 2500) {
      _secretTaps = 1;
    } else {
      _secretTaps++;
    }
    _lastTapTime = now;

    if (_secretTaps >= 7) {
      _secretTaps = 0;
      await AppDb.instance.setSetting('companion_secret_unlocked', '1');
      await AppDb.instance.setSetting('companion_use_mature', '1');
      await AppDb.instance.setSetting('companion_enabled', '1');
      widget.onRefresh();
      final cfg = await CompanionService.loadConfig();
      if (mounted) {
        CompanionService.showBubble(
          context,
          cfg,
          '能发现这里，说明你比一般人更细心。平时装作小猫咪陪你玩，真要管账，还是得姐姐亲自来。',
          forceShow: true,
        );
      }
    }
  }

  Future<void> _importCsv(BuildContext context) async {
    final files = await FilePicker.pickFiles();
    if (files.isEmpty || files.first.path == null) return;
    final summary = await CsvService.importXiaoQingZhangCsv(File(files.first.path!));
    widget.onRefresh();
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
    widget.onRefresh();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(summary.message)));
    }
  }

  Future<void> _runInterest(BuildContext context) async {
    final r = await InterestService.settleDailyInterest();
    widget.onRefresh();
    if (context.mounted) {
      final msg = r.count > 0
          ? '已自动入账 ${r.count} 笔利息收入，共 +¥${fmtMoney(r.totalAmount)}'
          : '今日利息均已结算，或暂无开启自动计息的账户';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendingReimburse = widget.allTransactions.where((t) => t.reimburseStatus == 'pending').toList();
    final profile = FinanceHealthService.getProfile(widget.settings['finance_identity']);
    final cfg = CompanionConfig.fromSettings(widget.settings);
    final days = _calcBookkeepingDays();

    return ListView(
      padding: const EdgeInsets.only(bottom: 100),
      children: [
        EmeraldHero(
          bottomPad: 44,
          child: Row(
            children: [
              GestureDetector(
                onTap: () => CompanionService.showBubble(context, cfg, CompanionService.pickForPoke(cfg), forceShow: true),
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(color: Colors.white.withOpacity(0.75), width: 2),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: Image(image: cfg.avatarProvider, fit: BoxFit.cover),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('我的账本 · 薄荷喵', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 3),
                    Text('当前身份：${profile.name}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        ),
        Transform.translate(
          offset: const Offset(0, -26),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                boxShadow: [BoxShadow(color: const Color(0xFF0E382E).withOpacity(0.08), blurRadius: 22, offset: const Offset(0, 10))],
              ),
              child: Row(
                children: [
                  Expanded(child: _statCell('$days', '已记账天数', AppColors.primary)),
                  Expanded(child: _statCell('${widget.allTransactions.length}', '累计账单笔数', AppColors.text)),
                  Expanded(child: _statCell('${widget.accountsCount}', '资金账户数', AppColors.text)),
                ],
              ),
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 6),
          child: Text('记账与财务设置', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.sub)),
        ),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              ListTile(
                leading: _ico(Icons.category_rounded, const Color(0xFFE86F51), const Color(0xFFFDF0EC)),
                title: const Text('分类与图标管理', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: Text('当前共有 ${widget.categories.length} 个分类，支持增删与换图标', style: const TextStyle(fontSize: 11, color: AppColors.sub)),
                trailing: const Icon(Icons.chevron_right, color: AppColors.muted),
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const CategoryManagePage()));
                  widget.onRefresh();
                },
              ),
              const Divider(height: 1, indent: 64, color: AppColors.border),
              ListTile(
                leading: _ico(Icons.chat_bubble_outline_rounded, const Color(0xFF20A4A4), const Color(0xFFE8F7F7)),
                title: const Text('陪伴角色设置', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: Text('${cfg.name} · ${cfg.enabled ? '陪伴气泡已开启' : '已静音'}', style: const TextStyle(fontSize: 11, color: AppColors.sub)),
                trailing: const Icon(Icons.chevron_right, color: AppColors.muted),
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const CompanionSettingsPage()));
                  widget.onRefresh();
                },
              ),
              const Divider(height: 1, indent: 64, color: AppColors.border),
              ListTile(
                leading: _ico(Icons.health_and_safety_rounded, const Color(0xFF129678), const Color(0xFFE6F7F2)),
                title: const Text('财务身份与体检设置', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: const Text('切换身份、设置参考收入与基础刚需分类', style: TextStyle(fontSize: 11, color: AppColors.sub)),
                trailing: const Icon(Icons.chevron_right, color: AppColors.muted),
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => FinanceProfilePage(categories: widget.categories)));
                  widget.onRefresh();
                },
              ),
              const Divider(height: 1, indent: 64, color: AppColors.border),
              ListTile(
                leading: _ico(Icons.receipt_long_rounded, const Color(0xFFD98A2B), const Color(0xFFFEF4E6)),
                title: const Text('待报销与垫付追踪', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: Text('当前有 ${pendingReimburse.length} 笔待报销记录', style: const TextStyle(fontSize: 11, color: AppColors.sub)),
                trailing: const Icon(Icons.chevron_right, color: AppColors.muted),
                onTap: () => _showReimburseDialog(context, pendingReimburse),
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 14, 20, 6),
          child: Text('数据与备份', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.sub)),
        ),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              ListTile(
                leading: _ico(Icons.download_rounded, const Color(0xFF2F6FD6), const Color(0xFFEAF3FF)),
                title: const Text('小青账 CSV 一键导入', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: const Text('迁移历史账单、二级分类与账户余额', style: TextStyle(fontSize: 11, color: AppColors.sub)),
                trailing: const Icon(Icons.chevron_right, color: AppColors.muted),
                onTap: () => _importCsv(context),
              ),
              const Divider(height: 1, indent: 64, color: AppColors.border),
              ListTile(
                leading: _ico(Icons.backup_rounded, const Color(0xFF7C5CE6), const Color(0xFFF2EEFD)),
                title: const Text('数据导出与备份恢复', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: const Text('导出 Excel/CSV · JSON 完整备份与一键还原', style: TextStyle(fontSize: 11, color: AppColors.sub)),
                trailing: const Icon(Icons.chevron_right, color: AppColors.muted),
                onTap: () => _showBackupSheet(context),
              ),
              const Divider(height: 1, indent: 64, color: AppColors.border),
              ListTile(
                leading: _ico(Icons.trending_up_rounded, const Color(0xFF16A34A), const Color(0xFFEAF8EF)),
                title: const Text('立即结算今日利息', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: const Text('手动检查并入账生息账户今日收益', style: TextStyle(fontSize: 11, color: AppColors.sub)),
                trailing: const Icon(Icons.chevron_right, color: AppColors.muted),
                onTap: () => _runInterest(context),
              ),
            ],
          ),
        ),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _handleVersionTap,
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Text('薄荷喵 · 本地离线存储 · 零广告', style: TextStyle(fontSize: 11, color: AppColors.muted), textAlign: TextAlign.center),
          ),
        ),
      ],
    );
  }

  Widget _statCell(String val, String lbl, Color c) => Column(
        children: [
          Text(val, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c, fontFeatures: const [FontFeature.tabularFigures()])),
          const SizedBox(height: 2),
          Text(lbl, style: const TextStyle(fontSize: 11, color: AppColors.sub)),
        ],
      );

  Widget _ico(IconData icon, Color fg, Color bg) => Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
        alignment: Alignment.center,
        child: Icon(icon, color: fg, size: 20),
      );

  Future<void> _showBackupSheet(BuildContext context) async {
    await showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: _ico(Icons.ios_share_rounded, const Color(0xFF3B82C4), const Color(0xFFEAF2FA)),
              title: const Text('导出账单为 Excel / CSV'),
              subtitle: const Text('免费无限次导出，方便对账与留存'),
              onTap: () { Navigator.pop(ctx); _exportCsv(context); },
            ),
            ListTile(
              leading: _ico(Icons.backup_rounded, const Color(0xFF7C5CE6), const Color(0xFFF2EEFD)),
              title: const Text('导出完整 JSON 备份'),
              subtitle: const Text('包含账单、账户、分期与大件成本'),
              onTap: () { Navigator.pop(ctx); _exportJson(context); },
            ),
            ListTile(
              leading: _ico(Icons.restore_rounded, const Color(0xFF129678), const Color(0xFFE6F7F2)),
              title: const Text('从 JSON 备份恢复全部资料'),
              subtitle: const Text('一键还原之前导出的完整备份'),
              onTap: () { Navigator.pop(ctx); _restoreJson(context); },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showReimburseDialog(BuildContext context, List<TxRecord> list) async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('待报销 / 垫付记录'),
        content: list.isEmpty
            ? const Text('当前没有未结清的报销记录')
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
