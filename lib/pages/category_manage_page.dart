import 'package:flutter/material.dart';
import '../db/app_db.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../theme/icon_catalog.dart';

class CategoryManagePage extends StatefulWidget {
  const CategoryManagePage({super.key});

  @override
  State<CategoryManagePage> createState() => _CategoryManagePageState();
}

class _CategoryManagePageState extends State<CategoryManagePage> {
  String _type = 'expense';
  List<CategoryModel> _categories = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await AppDb.instance.getCategories();
    if (mounted) setState(() => _categories = list);
  }

  Future<void> _confirmDelete(CategoryModel cat, {required bool isParent}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('删除「${cat.name}」？'),
        content: Text(
          isParent
              ? '将删除该一级分类及其下所有二级分类。历史账单不会被删除，会自动归为「未分类」。'
              : '将删除该二级分类。历史账单不会被删除，会自动归为「未分类」。',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.expense),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确认删除'),
          ),
        ],
      ),
    );
    if (ok == true && cat.id != null) {
      await AppDb.instance.deleteCategory(cat.id!);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final roots = _categories.where((c) => c.type == _type && c.parentId == null).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('分类与图标管理'),
        actions: [
          TextButton.icon(
            onPressed: () => _openEditor(parentId: null),
            icon: const Icon(Icons.add, color: Colors.white, size: 18),
            label: const Text('新增一级', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'expense', label: Text('支出分类')),
                ButtonSegment(value: 'income', label: Text('收入分类')),
              ],
              selected: {_type},
              onSelectionChanged: (v) => setState(() => _type = v.first),
            ),
          ),
          Expanded(
            child: roots.isEmpty
                ? const Center(child: Text('暂无分类，点右上角「新增一级」创建', style: TextStyle(color: AppColors.muted)))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
                    itemCount: roots.length,
                    itemBuilder: (_, i) {
                      final root = roots[i];
                      final subs = _categories.where((c) => c.parentId == root.id).toList();
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  AppIconBadge(iconKey: root.icon, size: 36),
                                  const SizedBox(width: 10),
                                  Expanded(child: Text(root.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
                                  TextButton(
                                    onPressed: () => _openEditor(parentId: root.id, defaultIcon: root.icon),
                                    child: const Text('+ 二级', style: TextStyle(fontSize: 12)),
                                  ),
                                  IconButton(
                                    tooltip: '编辑名称与图标',
                                    icon: const Icon(Icons.edit_outlined, size: 19, color: AppColors.sub),
                                    onPressed: () => _openEditor(existing: root, parentId: null),
                                  ),
                                  IconButton(
                                    tooltip: '删除一级分类',
                                    icon: const Icon(Icons.delete_outline, size: 19, color: AppColors.expense),
                                    onPressed: () => _confirmDelete(root, isParent: true),
                                  ),
                                ],
                              ),
                              if (subs.isNotEmpty) ...[
                                const Divider(height: 16, color: AppColors.border),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: subs.map((s) {
                                    final def = IconCatalog.resolve(s.icon);
                                    return InputChip(
                                      avatar: Icon(def.icon, size: 16, color: def.fg),
                                      label: Text(s.name, style: const TextStyle(fontSize: 12)),
                                      backgroundColor: AppColors.bg,
                                      side: const BorderSide(color: AppColors.border),
                                      onPressed: () => _openEditor(existing: s, parentId: root.id),
                                      onDeleted: () => _confirmDelete(s, isParent: false),
                                      deleteIconColor: AppColors.muted,
                                    );
                                  }).toList(),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _openEditor({CategoryModel? existing, required int? parentId, String? defaultIcon}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    String selectedIcon = IconCatalog.resolve(existing?.icon ?? defaultIcon).key;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => DraggableScrollableSheet(
          initialChildSize: 0.78,
          maxChildSize: 0.92,
          minChildSize: 0.5,
          expand: false,
          builder: (ctx, scrollCtrl) => Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AppIconBadge(iconKey: selectedIcon, size: 36),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        existing == null
                            ? (parentId == null ? '新增一级分类' : '新增二级分类')
                            : '编辑分类「${existing.name}」',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: '分类名称', hintText: '请输入分类名称'),
                ),
                const SizedBox(height: 14),
                const Text('选择图标（含 52 个场景图标 + 底部 5 个通用图标）', style: TextStyle(fontSize: 12, color: AppColors.sub)),
                const SizedBox(height: 8),
                Expanded(
                  child: SingleChildScrollView(
                    controller: scrollCtrl,
                    child: AppIconPickerGrid(
                      icons: IconCatalog.categoryIcons,
                      selectedKey: selectedIcon,
                      onSelected: (k) => setS(() => selectedIcon = k),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () async {
                      final name = nameCtrl.text.trim();
                      if (name.isEmpty) return;
                      await AppDb.instance.saveCategory(CategoryModel(
                        id: existing?.id,
                        name: name,
                        parentId: existing != null ? existing.parentId : parentId,
                        type: existing?.type ?? _type,
                        icon: selectedIcon,
                      ));
                      if (ctx.mounted) Navigator.pop(ctx);
                      await _load();
                    },
                    child: const Text('保存分类', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
