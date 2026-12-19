import 'package:flutter/material.dart';
import '../db/app_db.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../theme/icon_catalog.dart';

class AddTxSheet extends StatefulWidget {
  final List<AccountModel> accounts;
  final List<CategoryModel> categories;
  final List<TxRecord> recentExpenses;
  final TxRecord? prefillOffsetTarget;

  const AddTxSheet({
    super.key,
    required this.accounts,
    required this.categories,
    required this.recentExpenses,
    this.prefillOffsetTarget,
  });

  @override
  State<AddTxSheet> createState() => _AddTxSheetState();
}

class _AddTxSheetState extends State<AddTxSheet> {
  String _type = 'expense'; // expense, income, transfer, offset
  final _amtCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _tagCtrl = TextEditingController();
  DateTime _date = DateTime.now();

  int? _parentCatId;
  int? _subCatId;
  int? _accountId;
  int? _toAccountId;
  int? _linkedExpenseId;

  bool _isSplit = false;
  final List<Map<String, dynamic>> _splits = [];
  bool _pendingReimburse = false;
  bool _excludeStats = false;

  @override
  void initState() {
    super.initState();
    if (widget.accounts.isNotEmpty) {
      _accountId = widget.accounts.first.id;
      if (widget.accounts.length > 1) _toAccountId = widget.accounts[1].id;
    }
    if (widget.prefillOffsetTarget != null) {
      _type = 'offset';
      _linkedExpenseId = widget.prefillOffsetTarget!.id;
      _accountId = widget.prefillOffsetTarget!.accountId ?? _accountId;
    }
    _syncDefaultCategory();
  }

  void _syncDefaultCategory() {
    final targetType = _type == 'income' ? 'income' : 'expense';
    final roots = widget.categories.where((c) => c.type == targetType && c.parentId == null).toList();
    if (roots.isNotEmpty) {
      _parentCatId = roots.first.id;
      final subs = widget.categories.where((c) => c.parentId == _parentCatId).toList();
      _subCatId = subs.isNotEmpty ? subs.first.id : null;
    } else {
      _parentCatId = null;
      _subCatId = null;
    }
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amtCtrl.text.trim()) ?? 0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请输入有效金额')));
      return;
    }

    List<TxSplit> txSplits = [];
    if (_type == 'expense' && _isSplit) {
      double splitSum = 0;
      for (final s in _splits) {
        final a = double.tryParse((s['ctrl'] as TextEditingController).text.trim()) ?? 0;
        final accId = s['accountId'] as int?;
        if (a > 0 && accId != null) {
          splitSum += a;
          txSplits.add(TxSplit(accountId: accId, amount: a));
        }
      }
      if (txSplits.length < 2 || (splitSum - amount).abs() > 0.01) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('组合付款各账户之和（¥${splitSum.toStringAsFixed(2)}）需等于总金额')),
        );
        return;
      }
    }

    final tx = TxRecord(
      txType: _type,
      amount: amount,
      categoryId: (_type == 'expense' || _type == 'income') ? (_subCatId ?? _parentCatId) : null,
      accountId: _accountId,
      toAccountId: _type == 'transfer' ? _toAccountId : null,
      isSplit: _type == 'expense' && _isSplit,
      date: fmtDateTime(_date),
      note: _noteCtrl.text.trim(),
      tags: _tagCtrl.text.trim().replaceAll('，', ','),
      excludeFromStats: _excludeStats,
      reimburseStatus: _pendingReimburse ? 'pending' : 'none',
      linkedTxId: _type == 'offset' ? _linkedExpenseId : null,
      splits: txSplits,
    );

    await AppDb.instance.insertTransaction(tx, updateBalance: true);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final targetType = _type == 'income' ? 'income' : 'expense';
    final roots = widget.categories.where((c) => c.type == targetType && c.parentId == null).toList();
    final subs = _parentCatId == null
        ? <CategoryModel>[]
        : widget.categories.where((c) => c.parentId == _parentCatId).toList();

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 16,
        right: 16,
        top: 14,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 'expense', label: Text('支出')),
                      ButtonSegment(value: 'income', label: Text('收入')),
                      ButtonSegment(value: 'transfer', label: Text('转账')),
                      ButtonSegment(value: 'offset', label: Text('冲抵')),
                    ],
                    selected: {_type},
                    onSelectionChanged: (v) => setState(() {
                      _type = v.first;
                      _isSplit = false;
                      _syncDefaultCategory();
                    }),
                  ),
                ),
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amtCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: AppColors.primaryDark),
              decoration: InputDecoration(
                prefixText: '¥ ',
                hintText: '0.00',
                suffixIcon: _type == 'expense'
                    ? TextButton(
                        onPressed: () => setState(() {
                          _isSplit = !_isSplit;
                          if (_isSplit && _splits.isEmpty && widget.accounts.length >= 2) {
                            _splits.add({'accountId': widget.accounts[0].id, 'ctrl': TextEditingController()});
                            _splits.add({'accountId': widget.accounts[1].id, 'ctrl': TextEditingController()});
                          }
                        }),
                        child: Text(_isSplit ? '取消组合付' : '+ 组合付款'),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 12),
            if (_type == 'expense' || _type == 'income') ...[
              const Text('一级分类', style: TextStyle(fontSize: 12, color: AppColors.sub)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: roots.map((c) {
                  final sel = c.id == _parentCatId;
                  final def = IconCatalog.resolve(c.icon);
                  return ChoiceChip(
                    avatar: Icon(def.icon, size: 16, color: def.fg),
                    label: Text(c.name),
                    selected: sel,
                    selectedColor: AppColors.primaryLight,
                    onSelected: (_) => setState(() {
                      _parentCatId = c.id;
                      final nextSubs = widget.categories.where((x) => x.parentId == c.id).toList();
                      _subCatId = nextSubs.isNotEmpty ? nextSubs.first.id : null;
                    }),
                  );
                }).toList(),
              ),
              if (subs.isNotEmpty) ...[
                const SizedBox(height: 10),
                const Text('二级分类', style: TextStyle(fontSize: 12, color: AppColors.sub)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      label: const Text('不选子分类'),
                      selected: _subCatId == null,
                      onSelected: (_) => setState(() => _subCatId = null),
                    ),
                    ...subs.map((s) {
                      final sDef = IconCatalog.resolve(s.icon);
                      return ChoiceChip(
                        avatar: Icon(sDef.icon, size: 15, color: sDef.fg),
                        label: Text(s.name),
                        selected: _subCatId == s.id,
                        selectedColor: AppColors.primaryLight,
                        onSelected: (_) => setState(() => _subCatId = s.id),
                      );
                    }),
                  ],
                ),
              ],
              const SizedBox(height: 12),
            ],
            if (_type == 'offset') ...[
              const Text('关联要冲抵的原支出（退款 / AA / 报销到账）', style: TextStyle(fontSize: 12, color: AppColors.sub)),
              const SizedBox(height: 6),
              DropdownButtonFormField<int>(
                value: _linkedExpenseId,
                isExpanded: true,
                hint: const Text('选择一笔最近支出'),
                items: widget.recentExpenses
                    .take(30)
                    .map((e) => DropdownMenuItem(
                          value: e.id,
                          child: Text(
                            '${e.date.substring(5, 10)} · ¥${e.amount.toStringAsFixed(2)} ${e.note}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ))
                    .toList(),
                onChanged: (v) => setState(() => _linkedExpenseId = v),
              ),
              const SizedBox(height: 12),
            ],
            if (!_isSplit) ...[
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: _accountId,
                      decoration: InputDecoration(labelText: _type == 'transfer' ? '转出账户' : '账户'),
                      items: widget.accounts
                          .map((a) {
                            final ad = IconCatalog.resolve(a.icon, isAccount: true);
                            return DropdownMenuItem(
                              value: a.id,
                              child: Row(children: [Icon(ad.icon, size: 16, color: ad.fg), const SizedBox(width: 6), Text(a.name)]),
                            );
                          })
                          .toList(),
                      onChanged: (v) => setState(() => _accountId = v),
                    ),
                  ),
                  if (_type == 'transfer') ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        value: _toAccountId,
                        decoration: const InputDecoration(labelText: '转入账户'),
                        items: widget.accounts
                            .map((a) {
                              final ad = IconCatalog.resolve(a.icon, isAccount: true);
                              return DropdownMenuItem(
                                value: a.id,
                                child: Row(children: [Icon(ad.icon, size: 16, color: ad.fg), const SizedBox(width: 6), Text(a.name)]),
                              );
                            })
                            .toList(),
                        onChanged: (v) => setState(() => _toAccountId = v),
                      ),
                    ),
                  ],
                ],
              ),
            ] else ...[
              const Text('组合付款明细', style: TextStyle(fontSize: 12, color: AppColors.sub)),
              const SizedBox(height: 6),
              ..._splits.asMap().entries.map((entry) {
                final sp = entry.value;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: DropdownButtonFormField<int>(
                          value: sp['accountId'] as int?,
                          items: widget.accounts
                              .map((a) {
                                final ad = IconCatalog.resolve(a.icon, isAccount: true);
                                return DropdownMenuItem(
                                  value: a.id,
                                  child: Row(children: [Icon(ad.icon, size: 16, color: ad.fg), const SizedBox(width: 6), Text(a.name)]),
                                );
                              })
                              .toList(),
                          onChanged: (v) => setState(() => sp['accountId'] = v),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: sp['ctrl'] as TextEditingController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(hintText: '金额'),
                        ),
                      ),
                    ],
                  ),
                );
              }),
              TextButton.icon(
                onPressed: () {
                  if (widget.accounts.isNotEmpty) {
                    setState(() => _splits.add({'accountId': widget.accounts.first.id, 'ctrl': TextEditingController()}));
                  }
                },
                icon: const Icon(Icons.add, size: 16),
                label: const Text('增加一个付款账户'),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _tagCtrl,
                    decoration: const InputDecoration(labelText: '多标签（逗号分隔）', hintText: '朋友聚餐,出差'),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(2015),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null) {
                      setState(() => _date = DateTime(picked.year, picked.month, picked.day, _date.hour, _date.minute));
                    }
                  },
                  icon: const Icon(Icons.calendar_today, size: 15),
                  label: Text(fmtDate(_date).substring(5)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(controller: _noteCtrl, decoration: const InputDecoration(labelText: '备注', hintText: '写点什么…')),
            if (_type == 'expense')
              Row(
                children: [
                  Checkbox(value: _pendingReimburse, onChanged: (v) => setState(() => _pendingReimburse = v ?? false)),
                  const Text('标记待报销', style: TextStyle(fontSize: 13)),
                  const SizedBox(width: 12),
                  Checkbox(value: _excludeStats, onChanged: (v) => setState(() => _excludeStats = v ?? false)),
                  const Text('不计入收支统计', style: TextStyle(fontSize: 13)),
                ],
              ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: _save,
                child: const Text('保存这笔账', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
