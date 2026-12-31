import 'package:flutter/material.dart';
import '../db/app_db.dart';
import '../models/models.dart';
import '../services/companion_service.dart';
import '../theme/app_theme.dart';
import '../theme/icon_catalog.dart';

class AddTxSheet extends StatefulWidget {
  final List<AccountModel> accounts;
  final List<CategoryModel> categories;
  final List<TxRecord> recentExpenses;
  final TxRecord? prefillOffsetTarget;
  final TxRecord? editingTx;

  const AddTxSheet({
    super.key,
    required this.accounts,
    required this.categories,
    required this.recentExpenses,
    this.prefillOffsetTarget,
    this.editingTx,
  });

  @override
  State<AddTxSheet> createState() => _AddTxSheetState();
}

class _AddTxSheetState extends State<AddTxSheet> {
  String _type = 'expense'; // expense, income, transfer, offset
  final _amtCtrl = TextEditingController();
  final _feeCtrl = TextEditingController();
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
  bool _savedAny = false;

  @override
  void initState() {
    super.initState();
    if (widget.accounts.isNotEmpty) {
      _accountId = widget.accounts.first.id;
      if (widget.accounts.length > 1) _toAccountId = widget.accounts[1].id;
    }
    if (widget.editingTx != null) {
      final t = widget.editingTx!;
      _type = (t.txType == 'interest' || t.txType == 'adjust') ? 'income' : t.txType;
      _amtCtrl.text = t.amount.toStringAsFixed(2);
      if (t.fee > 0) _feeCtrl.text = t.fee.toStringAsFixed(2);
      _noteCtrl.text = t.note;
      _tagCtrl.text = t.tags;
      _date = DateTime.tryParse(t.date.replaceAll('/', '-')) ?? DateTime.now();
      _accountId = t.accountId ?? _accountId;
      _toAccountId = t.toAccountId ?? _toAccountId;
      _linkedExpenseId = t.linkedTxId;
      _pendingReimburse = t.reimburseStatus == 'pending';
      _excludeStats = t.excludeFromStats;
      _isSplit = t.isSplit && t.splits.isNotEmpty;
      if (_isSplit) {
        for (final sp in t.splits) {
          _splits.add({'accountId': sp.accountId, 'ctrl': TextEditingController(text: sp.amount.toStringAsFixed(2))});
        }
      }
      _syncDefaultCategory();
      if (t.categoryId != null) {
        for (final c in widget.categories) {
          if (c.id == t.categoryId) {
            if (c.parentId != null) {
              _parentCatId = c.parentId;
              _subCatId = c.id;
            } else {
              _parentCatId = c.id;
              _subCatId = null;
            }
            break;
          }
        }
      }
      return;
    }
    if (widget.prefillOffsetTarget != null) {
      _type = 'offset';
      _linkedExpenseId = widget.prefillOffsetTarget!.id;
      _accountId = widget.prefillOffsetTarget!.accountId ?? _accountId;
    }
    _syncDefaultCategory();
  }

  double _evalAmountExpr(String raw) {
    final clean = raw.replaceAll(' ', '').replaceAll('＋', '+').replaceAll('－', '-');
    if (clean.isEmpty) return 0;
    final matches = RegExp(r'[+\-]?\d*\.?\d+').allMatches(clean);
    double sum = 0;
    for (final m in matches) {
      sum += double.tryParse(m.group(0) ?? '') ?? 0;
    }
    return sum > 0 ? double.parse(sum.toStringAsFixed(2)) : 0;
  }

  bool get _hasExprOp => _amtCtrl.text.contains('+') || _amtCtrl.text.contains('-');

  void _appendOp(String op) {
    final t = _amtCtrl.text.trim();
    if (t.isEmpty || t.endsWith('+') || t.endsWith('-')) return;
    setState(() {
      _amtCtrl.text = '$t$op';
      _amtCtrl.selection = TextSelection.collapsed(offset: _amtCtrl.text.length);
    });
  }

  void _applyEquals() {
    final v = _evalAmountExpr(_amtCtrl.text);
    setState(() {
      _amtCtrl.text = v > 0 ? v.toStringAsFixed(2) : '';
      _amtCtrl.selection = TextSelection.collapsed(offset: _amtCtrl.text.length);
    });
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

  Future<void> _save({bool keepOpen = false}) async {
    final amount = _evalAmountExpr(_amtCtrl.text);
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
      fee: _type == 'transfer' ? (double.tryParse(_feeCtrl.text.trim()) ?? 0) : 0,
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

    if (widget.editingTx != null) {
      await AppDb.instance.updateTransaction(widget.editingTx!, tx);
    } else {
      await AppDb.instance.insertTransaction(tx, updateBalance: true);
    }
    _savedAny = true;
    final cfg = await CompanionService.loadConfig();
    String catName = '';
    if (tx.categoryId != null) {
      for (final c in widget.categories) {
        if (c.id == tx.categoryId) {
          catName = c.name;
          if (c.parentId != null) {
            for (final p in widget.categories) {
              if (p.id == c.parentId) catName = '${p.name} $catName';
            }
          }
          break;
        }
      }
    }
    if (!mounted) return;
    if (cfg.enabled) {
      CompanionService.showBubble(context, cfg, CompanionService.pickForTx(cfg, tx, catName));
    }
    if (keepOpen) {
      setState(() {
        _amtCtrl.clear();
        _noteCtrl.clear();
        _feeCtrl.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已保存，可继续记下一笔'), duration: Duration(seconds: 1)));
    } else {
      Navigator.pop(context, true);
    }
  }

  AccountModel? _findAcc(int? id) {
    if (id == null) return null;
    for (final a in widget.accounts) {
      if (a.id == id) return a;
    }
    return null;
  }

  Future<void> _pickAccount({required bool isTo}) async {
    final chosen = await showModalBottomSheet<int>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: widget.accounts.map((a) {
            return ListTile(
              leading: AppIconBadge(iconKey: a.icon, isAccount: true, size: 34),
              title: Text(a.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              trailing: Text('¥${fmtMoney(a.balance)}', style: const TextStyle(fontSize: 13, color: AppColors.sub)),
              onTap: () => Navigator.pop(ctx, a.id),
            );
          }).toList(),
        ),
      ),
    );
    if (chosen != null) {
      setState(() {
        if (isTo) {
          _toAccountId = chosen;
        } else {
          _accountId = chosen;
        }
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2015),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() => _date = DateTime(picked.year, picked.month, picked.day, _date.hour, _date.minute));
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final maxAvail = mq.size.height - mq.padding.top - mq.viewInsets.bottom - 16;
    final targetH = mq.size.height * 0.62;
    final sheetH = targetH < maxAvail ? targetH : maxAvail.clamp(280.0, targetH);

    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: Container(
        height: sheetH,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            // 1. 顶部固定区：4 Tab + 金额栏
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
              child: Column(
                children: [
                  Container(width: 36, height: 4, margin: const EdgeInsets.only(bottom: 10), decoration: BoxDecoration(color: const Color(0xFFDCE5E2), borderRadius: BorderRadius.circular(99))),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(color: const Color(0xFFEDF3F1), borderRadius: BorderRadius.circular(12)),
                          child: Row(
                            children: [
                              _tabBtn('expense', '支出'),
                              _tabBtn('income', '收入'),
                              _tabBtn('transfer', '转账'),
                              _tabBtn('offset', '冲抵'),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        borderRadius: BorderRadius.circular(99),
                        onTap: () => Navigator.pop(context, _savedAny),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: const BoxDecoration(color: AppColors.bg, shape: BoxShape.circle),
                          child: const Icon(Icons.close, size: 17, color: AppColors.sub),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.bg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFD5EAE4), width: 1.5),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Text('¥ ', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.primaryDark)),
                            Expanded(
                              child: TextField(
                                controller: _amtCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                onChanged: (_) => setState(() {}),
                                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.text),
                                decoration: const InputDecoration(
                                  hintText: '0.00（支持加减）',
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  filled: false,
                                  contentPadding: EdgeInsets.symmetric(vertical: 6),
                                ),
                              ),
                            ),
                            _opChip('+', () => _appendOp('+')),
                            const SizedBox(width: 4),
                            _opChip('-', () => _appendOp('-')),
                            if (_hasExprOp) ...[
                              const SizedBox(width: 4),
                              _opChip('=', _applyEquals, highlight: true),
                            ],
                            if (_type == 'expense') ...[
                              const SizedBox(width: 6),
                              InkWell(
                                borderRadius: BorderRadius.circular(99),
                                onTap: () => setState(() {
                                  _isSplit = !_isSplit;
                                  if (_isSplit && _splits.isEmpty && widget.accounts.length >= 2) {
                                    _splits.add({'accountId': widget.accounts[0].id, 'ctrl': TextEditingController()});
                                    _splits.add({'accountId': widget.accounts[1].id, 'ctrl': TextEditingController()});
                                  }
                                }),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: _isSplit ? AppColors.primary : Colors.white,
                                    borderRadius: BorderRadius.circular(99),
                                    border: Border.all(color: _isSplit ? AppColors.primary : const Color(0xFFC7E3DA)),
                                  ),
                                  child: Text(_isSplit ? '组合付' : '+组合',
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _isSplit ? Colors.white : AppColors.primaryDark)),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (_hasExprOp)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Text('实时计算 = ¥ ${fmtMoney(_evalAmountExpr(_amtCtrl.text))}',
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.primaryDark)),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // 2. 中间独立滚动区
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: _buildBody(),
              ),
            ),
            // 3. 底部永久吸底保存栏
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.border))),
                child: Row(
                  children: [
                    if (widget.editingTx == null) ...[
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.sub,
                          side: const BorderSide(color: AppColors.border),
                          backgroundColor: AppColors.bg,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () => _save(keepOpen: true),
                        child: const Text('再记一笔', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () => _save(keepOpen: false),
                        child: Text(widget.editingTx != null ? '保存修改' : '保存这笔账', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _opChip(String label, VoidCallback onTap, {bool highlight = false}) => InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: highlight ? AppColors.primary : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: highlight ? AppColors.primary : const Color(0xFFC7E3DA)),
          ),
          child: Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: highlight ? Colors.white : AppColors.primaryDark)),
        ),
      );

  Widget _tabBtn(String key, String label) {
    final on = _type == key;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() {
          _type = key;
          _isSplit = false;
          _syncDefaultCategory();
        }),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: on ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: on ? [BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 4, offset: const Offset(0, 1))] : null,
          ),
          alignment: Alignment.center,
          child: Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: on ? AppColors.primaryDark : AppColors.sub)),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_type == 'transfer') return _buildTransferBody();
    if (_type == 'offset') return _buildOffsetBody();

    final targetType = _type == 'income' ? 'income' : 'expense';
    final roots = widget.categories.where((c) => c.type == targetType && c.parentId == null).toList();
    final subs = _parentCatId == null
        ? <CategoryModel>[]
        : widget.categories.where((c) => c.parentId == _parentCatId).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_type == 'income' ? '收入分类' : '一级分类', style: const TextStyle(fontSize: 11, color: AppColors.sub)),
        const SizedBox(height: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 126),
          child: GridView.builder(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 5,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 0.96,
            ),
            itemCount: roots.length,
            itemBuilder: (_, i) {
              final c = roots[i];
              final sel = c.id == _parentCatId;
              final def = IconCatalog.resolve(c.icon);
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() {
                  _parentCatId = c.id;
                  final nextSubs = widget.categories.where((x) => x.parentId == c.id).toList();
                  _subCatId = nextSubs.isNotEmpty ? nextSubs.first.id : null;
                }),
                child: Container(
                  decoration: BoxDecoration(
                    color: sel ? AppColors.primaryLight : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: sel ? AppColors.primary : Colors.transparent, width: 1.4),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(color: def.bg, borderRadius: BorderRadius.circular(10)),
                        child: Icon(def.icon, color: def.fg, size: 18),
                      ),
                      const SizedBox(height: 3),
                      Text(c.name, style: const TextStyle(fontSize: 10, color: AppColors.text), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (subs.isNotEmpty) ...[
          const SizedBox(height: 8),
          const Text('二级分类', style: TextStyle(fontSize: 11, color: AppColors.sub)),
          const SizedBox(height: 6),
          SizedBox(
            height: 32,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _subChip('不选子分类', _subCatId == null, () => setState(() => _subCatId = null)),
                ...subs.map((s) => _subChip(s.name, _subCatId == s.id, () => setState(() => _subCatId = s.id))),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        if (_isSplit) _buildSplitRows() else _buildMetaRow(showExpenseFlags: _type == 'expense'),
        const SizedBox(height: 8),
        _buildNoteAndTagsRow(),
      ],
    );
  }

  Widget _subChip(String label, bool on, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
            decoration: BoxDecoration(
              color: on ? AppColors.primaryLight : AppColors.bg,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: on ? AppColors.primary : AppColors.border),
            ),
            alignment: Alignment.center,
            child: Text(label, style: TextStyle(fontSize: 11, fontWeight: on ? FontWeight.w600 : FontWeight.normal, color: on ? AppColors.primaryDark : AppColors.sub)),
          ),
        ),
      );

  Widget _buildTransferBody() {
    final fromAcc = _findAcc(_accountId);
    final toAcc = _findAcc(_toAccountId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('账户间转账', style: TextStyle(fontSize: 11, color: AppColors.sub)),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _accCard('转出账户', fromAcc, () => _pickAccount(isTo: false))),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Icon(Icons.arrow_forward_rounded, color: AppColors.primary)),
            Expanded(child: _accCard('转入账户', toAcc, () => _pickAccount(isTo: true))),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _metaPill(Icons.calendar_today_rounded, fmtDate(_date).substring(5), false, _pickDate),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _feeCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: const TextStyle(fontSize: 12),
                decoration: const InputDecoration(hintText: '手续费（选填）', prefixText: '¥ ', isDense: true),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(controller: _noteCtrl, style: const TextStyle(fontSize: 12), decoration: const InputDecoration(hintText: '转账备注（如 提现 / 还信用卡）', isDense: true)),
      ],
    );
  }

  Widget _accCard(String label, AccountModel? acc, VoidCallback onTap) => InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
          decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.border)),
          child: Column(
            children: [
              Text(label, style: const TextStyle(fontSize: 10, color: AppColors.sub)),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (acc != null) ...[
                    AppIconBadge(iconKey: acc.icon, isAccount: true, size: 22),
                    const SizedBox(width: 6),
                  ],
                  Flexible(child: Text(acc?.name ?? '选择账户', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
                ],
              ),
            ],
          ),
        ),
      );

  Widget _buildOffsetBody() {
    final list = widget.recentExpenses.take(25).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('选择要冲抵的原支出', style: TextStyle(fontSize: 11, color: AppColors.sub)),
        const SizedBox(height: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 150),
          child: list.isEmpty
              ? const Center(child: Padding(padding: EdgeInsets.all(16), child: Text('暂无可冲抵的历史支出', style: TextStyle(fontSize: 12, color: AppColors.muted))))
              : ListView.builder(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final e = list[i];
                    final on = e.id == _linkedExpenseId;
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => _linkedExpenseId = e.id),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: on ? AppColors.amberBg : AppColors.bg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: on ? AppColors.amber : AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${e.date.substring(5, 10)} · ¥${e.amount.toStringAsFixed(2)}${e.note.isNotEmpty ? ' · ${e.note}' : ''}',
                                style: const TextStyle(fontSize: 12),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(on ? '已选' : '选择', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: on ? AppColors.amber : AppColors.muted)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        const SizedBox(height: 8),
        _buildMetaRow(showExpenseFlags: false, accPrefix: '退回：'),
        const SizedBox(height: 8),
        TextField(controller: _noteCtrl, style: const TextStyle(fontSize: 12), decoration: const InputDecoration(hintText: '冲抵备注（如 AA收款 / 退货退款）', isDense: true)),
      ],
    );
  }

  Widget _buildSplitRows() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ..._splits.map((sp) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<int>(
                        value: sp['accountId'] as int?,
                        isDense: true,
                        items: widget.accounts.map((a) {
                          final ad = IconCatalog.resolve(a.icon, isAccount: true);
                          return DropdownMenuItem(value: a.id, child: Row(children: [Icon(ad.icon, size: 15, color: ad.fg), const SizedBox(width: 6), Text(a.name, style: const TextStyle(fontSize: 12))]));
                        }).toList(),
                        onChanged: (v) => setState(() => sp['accountId'] = v),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: sp['ctrl'] as TextEditingController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        style: const TextStyle(fontSize: 12),
                        decoration: const InputDecoration(hintText: '金额', isDense: true),
                      ),
                    ),
                  ],
                ),
              )),
          Row(
            children: [
              TextButton.icon(
                onPressed: () {
                  if (widget.accounts.isNotEmpty) setState(() => _splits.add({'accountId': widget.accounts.first.id, 'ctrl': TextEditingController()}));
                },
                icon: const Icon(Icons.add, size: 15),
                label: const Text('加一个账户', style: TextStyle(fontSize: 12)),
              ),
              const Spacer(),
              _metaPill(Icons.calendar_today_rounded, fmtDate(_date).substring(5), false, _pickDate),
            ],
          ),
        ],
      );

  Widget _buildMetaRow({required bool showExpenseFlags, String accPrefix = ''}) {
    final acc = _findAcc(_accountId);
    final accDef = IconCatalog.resolve(acc?.icon, isAccount: true);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _metaPill(accDef.icon, '$accPrefix${acc?.name ?? '选账户'} ▾', false, () => _pickAccount(isTo: false), iconColor: accDef.fg),
          const SizedBox(width: 6),
          _metaPill(Icons.calendar_today_rounded, fmtDate(_date).substring(5), false, _pickDate),
          if (showExpenseFlags) ...[
            const SizedBox(width: 6),
            _metaPill(_pendingReimburse ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, '待报销', _pendingReimburse, () => setState(() => _pendingReimburse = !_pendingReimburse)),
            const SizedBox(width: 6),
            _metaPill(_excludeStats ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, '不计收支', _excludeStats, () => setState(() => _excludeStats = !_excludeStats)),
          ],
        ],
      ),
    );
  }

  Widget _metaPill(IconData icon, String text, bool active, VoidCallback onTap, {Color? iconColor}) => InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
          decoration: BoxDecoration(
            color: active ? AppColors.primaryLight : AppColors.bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: active ? AppColors.primary : AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: iconColor ?? (active ? AppColors.primaryDark : AppColors.sub)),
              const SizedBox(width: 4),
              Text(text, style: TextStyle(fontSize: 11, color: active ? AppColors.primaryDark : AppColors.text, fontWeight: active ? FontWeight.w600 : FontWeight.normal)),
            ],
          ),
        ),
      );

  Widget _buildNoteAndTagsRow() => Row(
        children: [
          Expanded(
            flex: 3,
            child: TextField(controller: _noteCtrl, style: const TextStyle(fontSize: 12), decoration: const InputDecoration(hintText: '备注（选填）', isDense: true)),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TextField(controller: _tagCtrl, style: const TextStyle(fontSize: 12), decoration: const InputDecoration(hintText: '#多标签', isDense: true)),
          ),
        ],
      );
}
