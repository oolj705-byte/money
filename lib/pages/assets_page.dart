import 'package:flutter/material.dart';
import '../db/app_db.dart';
import '../models/models.dart';
import '../services/interest_service.dart';
import '../theme/app_theme.dart';
import '../theme/icon_catalog.dart';

class AssetsPage extends StatefulWidget {
  final List<AccountModel> accounts;
  final List<InstallmentModel> installments;
  final List<BigItemModel> bigItems;
  final VoidCallback onRefresh;

  const AssetsPage({
    super.key,
    required this.accounts,
    required this.installments,
    required this.bigItems,
    required this.onRefresh,
  });

  @override
  State<AssetsPage> createState() => _AssetsPageState();
}

class _AssetsPageState extends State<AssetsPage> {
  String _sub = 'acc'; // acc, item

  @override
  Widget build(BuildContext context) {
    double totalAssets = 0, totalDebt = 0;
    for (final a in widget.accounts) {
      if (!a.includeInNetWorth) continue;
      if (a.balance >= 0) {
        totalAssets += a.balance;
      } else {
        totalDebt += a.balance.abs();
      }
    }
    final netWorth = totalAssets - totalDebt;
    final activeBigItems = widget.bigItems.where((b) => !b.retired).toList();
    final totalDailyCost = activeBigItems.fold<double>(0, (s, b) => s + b.dailyCost);

    final normalAccounts = widget.accounts.where((a) => a.type != 'credit' && a.type != 'debt').toList();
    final creditAccounts = widget.accounts.where((a) => a.type == 'credit' || a.type == 'debt').toList();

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
                  const Text('资产与大件', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.bold)),
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(backgroundColor: Colors.white.withOpacity(0.2), foregroundColor: Colors.white),
                    onPressed: () => _sub == 'acc' ? _editAccount(null) : _editBigItem(null),
                    child: Text(_sub == 'acc' ? '+ 新建账户' : '+ 新增大件'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text('总净资产（元）', style: TextStyle(color: Colors.white70, fontSize: 12)),
              MoneyText(amount: netWorth, intSize: 34, decSize: 18, color: Colors.white),
            ],
          ),
        ),
        Transform.translate(
          offset: const Offset(0, -26),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                boxShadow: [BoxShadow(color: const Color(0xFF0E382E).withOpacity(0.08), blurRadius: 22, offset: const Offset(0, 10))],
              ),
              child: Row(
                children: [
                  Expanded(child: _m('总资产', '¥ ${fmtMoney(totalAssets)}', AppColors.text)),
                  Expanded(child: _m('总负债', '¥ ${fmtMoney(totalDebt)}', AppColors.expense)),
                  Expanded(child: _m('大件日均', '¥ ${totalDailyCost.toStringAsFixed(2)}/天', AppColors.primary)),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'acc', label: Text('资金账户 & 计息')),
              ButtonSegment(value: 'item', label: Text('大件使用成本')),
            ],
            selected: {_sub},
            onSelectionChanged: (v) => setState(() => _sub = v.first),
          ),
        ),
        if (_sub == 'acc') ...[
          _buildAccountSection('储蓄与理财账户（点击可设年化自动每日计息）', normalAccounts),
          _buildAccountSection('信用账户与负债', creditAccounts),
          _buildInstallmentSection(),
        ] else ...[
          _buildBigItemSection(),
        ],
      ],
    );
  }

  Widget _m(String label, String val, Color c) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: AppColors.sub, fontSize: 10)),
          const SizedBox(height: 3),
          Text(val, style: TextStyle(color: c, fontSize: 13, fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()]), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      );

  Widget _buildAccountSection(String title, List<AccountModel> list) {
    if (list.isEmpty) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 12, color: AppColors.sub, fontWeight: FontWeight.w600)),
            const Divider(height: 16, color: AppColors.border),
            ...list.map((a) {
              final estDaily = (a.balance > 0 && a.annualRate > 0) ? (a.balance * a.annualRate / 100 / 365) : 0.0;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                onTap: () => _editAccount(a),
                leading: AppIconBadge(iconKey: a.icon, isAccount: true, size: 40),
                title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                subtitle: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    if (a.type == 'credit' && (a.billingDay != null || a.dueDay != null))
                      Text('账单日 ${a.billingDay ?? '-'}号 · 还款日 ${a.dueDay ?? '-'}号', style: const TextStyle(fontSize: 11, color: AppColors.sub)),
                    if (a.autoInterest && a.annualRate > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(6)),
                        child: Text(
                          '年化 ${a.annualRate.toStringAsFixed(2)}% · 自动每日计息 (~¥${estDaily.toStringAsFixed(2)}/天)',
                          style: const TextStyle(fontSize: 10, color: AppColors.primaryDark, fontWeight: FontWeight.w600),
                        ),
                      )
                    else if (a.annualRate > 0)
                      Text('年化 ${a.annualRate.toStringAsFixed(2)}%（未开启自动计息）', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                  ],
                ),
                trailing: Text(
                  '¥ ${fmtMoney(a.balance)}',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: a.balance < 0 ? AppColors.expense : AppColors.text),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildInstallmentSection() {
    final accMap = {for (final a in widget.accounts) a.id!: a.name};
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('分期还款追踪', style: TextStyle(fontSize: 12, color: AppColors.sub, fontWeight: FontWeight.w600)),
                TextButton(onPressed: _addInstallment, child: const Text('+ 新增分期')),
              ],
            ),
            if (widget.installments.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('暂无进行中的分期', style: TextStyle(fontSize: 12, color: AppColors.muted)),
              )
            else
              ...widget.installments.map((ins) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${ins.title}（${accMap[ins.accountId] ?? ''}）', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    subtitle: Text('已还 ${ins.paidPeriods}/${ins.totalPeriods} 期 · 每期 ¥${fmtMoney(ins.perPeriod)}',
                        style: const TextStyle(fontSize: 11, color: AppColors.sub)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (ins.paidPeriods < ins.totalPeriods)
                          TextButton(
                            onPressed: () async {
                              await AppDb.instance.saveInstallment(InstallmentModel(
                                id: ins.id,
                                accountId: ins.accountId,
                                title: ins.title,
                                totalAmount: ins.totalAmount,
                                totalPeriods: ins.totalPeriods,
                                paidPeriods: ins.paidPeriods + 1,
                                monthlyFee: ins.monthlyFee,
                                startDate: ins.startDate,
                              ));
                              widget.onRefresh();
                            },
                            child: const Text('还1期'),
                          ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.muted),
                          onPressed: () async {
                            await AppDb.instance.deleteInstallment(ins.id!);
                            widget.onRefresh();
                          },
                        ),
                      ],
                    ),
                  )),
          ],
        ),
      ),
    );
  }

  Widget _buildBigItemSection() {
    if (widget.bigItems.isEmpty) {
      return const EmptyStateCard(
        icon: Icons.devices_other_rounded,
        title: '还没有记录大件物品',
        subtitle: '点右上角「+ 新增大件」，自动追踪手机、电脑等物品的日均使用成本',
      );
    }
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: widget.bigItems.map((b) {
            return ListTile(
              contentPadding: EdgeInsets.zero,
              onTap: () => _editBigItem(b),
              leading: AppIconBadge(iconKey: b.icon, size: 42, overrideIcon: Icons.devices_other_rounded, overrideFg: AppColors.primaryDark, overrideBg: AppColors.primaryLight),
              title: Row(
                children: [
                  Text(b.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  if (b.retired)
                    Container(
                      margin: const EdgeInsets.only(left: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(6)),
                      child: const Text('已退役', style: TextStyle(fontSize: 10, color: AppColors.muted)),
                    ),
                ],
              ),
              subtitle: Text(
                '${b.buyDate} 购入 ¥${fmtMoney(b.price)}${b.resalePrice > 0 ? ' · 回血 ¥${fmtMoney(b.resalePrice)}' : ''} · 已用 ${b.usedDays} 天',
                style: const TextStyle(fontSize: 11, color: AppColors.sub),
              ),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('¥${b.dailyCost.toStringAsFixed(2)}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.primaryDark)),
                  const Text('每天', style: TextStyle(fontSize: 10, color: AppColors.muted)),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Future<void> _editAccount(AccountModel? existing) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final balCtrl = TextEditingController(text: existing?.balance.toStringAsFixed(2) ?? '0.00');
    final rateCtrl = TextEditingController(text: existing?.annualRate.toStringAsFixed(2) ?? '0.00');
    final billCtrl = TextEditingController(text: existing?.billingDay?.toString() ?? '');
    final dueCtrl = TextEditingController(text: existing?.dueDay?.toString() ?? '');
    String type = existing?.type ?? 'savings';
    bool autoInt = existing?.autoInterest ?? false;
    String selectedIcon = IconCatalog.resolve(existing?.icon, isAccount: true).key;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(existing == null ? '新建账户' : '编辑账户 · ${existing.name}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: '账户名称（如 余额宝 / 招行储蓄卡）')),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: type,
                        decoration: const InputDecoration(labelText: '类型'),
                        items: const [
                          DropdownMenuItem(value: 'savings', child: Text('储蓄/零钱/理财')),
                          DropdownMenuItem(value: 'cash', child: Text('现金')),
                          DropdownMenuItem(value: 'credit', child: Text('信用卡/花呗')),
                        ],
                        onChanged: (v) => setS(() => type = v ?? 'savings'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: balCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                        decoration: const InputDecoration(labelText: '当前余额（欠款填负数）'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (type == 'credit')
                  Row(
                    children: [
                      Expanded(child: TextField(controller: billCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '账单日 (1-31)'))),
                      const SizedBox(width: 10),
                      Expanded(child: TextField(controller: dueCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '还款日 (1-31)'))),
                    ],
                  )
                else ...[
                  TextField(
                    controller: rateCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: '年化利率 %（如余额宝填 1.65，活期填 0.20）'),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('自动每天记账利息收入', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    subtitle: const Text('按 账户余额 × 年化利率 ÷ 365 每天自动计入「利息收入」', style: TextStyle(fontSize: 11)),
                    value: autoInt,
                    activeColor: AppColors.primary,
                    onChanged: (v) => setS(() => autoInt = v),
                  ),
                ],
                const SizedBox(height: 10),
                const Text('选择账户图标', style: TextStyle(fontSize: 12, color: AppColors.sub)),
                const SizedBox(height: 8),
                AppIconPickerGrid(
                  icons: IconCatalog.accountIcons,
                  selectedKey: selectedIcon,
                  onSelected: (k) => setS(() => selectedIcon = k),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (existing != null)
                      TextButton(
                        onPressed: () async {
                          await AppDb.instance.deleteAccount(existing.id!);
                          if (ctx.mounted) Navigator.pop(ctx);
                          widget.onRefresh();
                        },
                        child: const Text('删除', style: TextStyle(color: AppColors.expense)),
                      ),
                    const Spacer(),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                      onPressed: () async {
                        if (nameCtrl.text.trim().isEmpty) return;
                        await AppDb.instance.saveAccount(AccountModel(
                          id: existing?.id,
                          name: nameCtrl.text.trim(),
                          type: type,
                          balance: double.tryParse(balCtrl.text.trim()) ?? 0,
                          billingDay: int.tryParse(billCtrl.text.trim()),
                          dueDay: int.tryParse(dueCtrl.text.trim()),
                          annualRate: double.tryParse(rateCtrl.text.trim()) ?? 0,
                          autoInterest: autoInt,
                          lastInterestDate: existing?.lastInterestDate,
                          icon: selectedIcon,
                        ));
                        if (autoInt) await InterestService.settleDailyInterest();
                        if (ctx.mounted) Navigator.pop(ctx);
                        widget.onRefresh();
                      },
                      child: const Text('保存账户'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _addInstallment() async {
    if (widget.accounts.isEmpty) return;
    final titleCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    final periodsCtrl = TextEditingController(text: '12');
    int accId = widget.accounts.first.id!;

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('新增分期'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: '分期名称（如 手机12期免息）')),
            const SizedBox(height: 8),
            TextField(controller: amtCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '总金额')),
            const SizedBox(height: 8),
            TextField(controller: periodsCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '总期数')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () async {
              final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
              final p = int.tryParse(periodsCtrl.text.trim()) ?? 12;
              if (titleCtrl.text.trim().isEmpty || amt <= 0) return;
              await AppDb.instance.saveInstallment(InstallmentModel(
                accountId: accId,
                title: titleCtrl.text.trim(),
                totalAmount: amt,
                totalPeriods: p > 0 ? p : 12,
                startDate: fmtDate(DateTime.now()),
              ));
              if (ctx.mounted) Navigator.pop(ctx);
              widget.onRefresh();
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
  }

  Future<void> _editBigItem(BigItemModel? existing) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final priceCtrl = TextEditingController(text: existing?.price.toStringAsFixed(2) ?? '');
    final resaleCtrl = TextEditingController(text: existing?.resalePrice.toStringAsFixed(2) ?? '0');
    DateTime buyDate = existing != null ? (DateTime.tryParse(existing.buyDate) ?? DateTime.now()) : DateTime.now();
    bool retired = existing?.retired ?? false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(existing == null ? '新增大件物品' : '编辑大件'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: '物品名称（如 iPhone 15 Pro）')),
                const SizedBox(height: 8),
                TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '购入价格（元）')),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('购入日期: ${fmtDate(buyDate)}', style: const TextStyle(fontSize: 13)),
                    TextButton(
                      onPressed: () async {
                        final p = await showDatePicker(context: ctx, initialDate: buyDate, firstDate: DateTime(2010), lastDate: DateTime.now());
                        if (p != null) setS(() => buyDate = p);
                      },
                      child: const Text('选择日期'),
                    ),
                  ],
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('已退役 / 已二手卖出', style: TextStyle(fontSize: 13)),
                  value: retired,
                  onChanged: (v) => setS(() => retired = v ?? false),
                ),
                if (retired)
                  TextField(controller: resaleCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '二手卖出回血金额')),
              ],
            ),
          ),
          actions: [
            if (existing != null)
              TextButton(
                onPressed: () async {
                  await AppDb.instance.deleteBigItem(existing.id!);
                  if (ctx.mounted) Navigator.pop(ctx);
                  widget.onRefresh();
                },
                child: const Text('删除', style: TextStyle(color: AppColors.expense)),
              ),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
            FilledButton(
              onPressed: () async {
                final price = double.tryParse(priceCtrl.text.trim()) ?? 0;
                if (nameCtrl.text.trim().isEmpty || price <= 0) return;
                await AppDb.instance.saveBigItem(BigItemModel(
                  id: existing?.id,
                  name: nameCtrl.text.trim(),
                  price: price,
                  buyDate: fmtDate(buyDate),
                  retired: retired,
                  retireDate: retired ? (existing?.retireDate ?? fmtDate(DateTime.now())) : null,
                  resalePrice: double.tryParse(resaleCtrl.text.trim()) ?? 0,
                ));
                if (ctx.mounted) Navigator.pop(ctx);
                widget.onRefresh();
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
  }
}
