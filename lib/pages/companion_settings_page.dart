import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../db/app_db.dart';
import '../services/companion_service.dart';
import '../theme/app_theme.dart';

class CompanionSettingsPage extends StatefulWidget {
  const CompanionSettingsPage({super.key});

  @override
  State<CompanionSettingsPage> createState() => _CompanionSettingsPageState();
}

class _CompanionSettingsPageState extends State<CompanionSettingsPage> {
  bool _loading = true;
  bool _enabled = true;
  String _personality = 'tsundere';
  String? _avatarPath;
  List<String> _customQuotes = [];
  bool _secretUnlocked = false;
  bool _useMature = false;

  final _nameCtrl = TextEditingController(text: '薄荷喵');
  final _quoteCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cfg = await CompanionService.loadConfig();
    if (!mounted) return;
    setState(() {
      _enabled = cfg.enabled;
      _nameCtrl.text = cfg.name;
      _personality = cfg.personality;
      _avatarPath = cfg.customAvatarPath;
      _customQuotes = List<String>.from(cfg.customQuotes);
      _secretUnlocked = cfg.secretUnlocked;
      _useMature = cfg.useMature;
      _loading = false;
    });
  }

  CompanionConfig _curConfig() => CompanionConfig(
        enabled: _enabled,
        name: _nameCtrl.text.trim().isEmpty ? '薄荷喵' : _nameCtrl.text.trim(),
        personality: _personality,
        customAvatarPath: _avatarPath,
        customQuotes: _customQuotes,
        secretUnlocked: _secretUnlocked,
        useMature: _useMature,
      );

  Future<void> _persist({bool silent = false}) async {
    final db = AppDb.instance;
    await db.setSetting('companion_enabled', _enabled ? '1' : '0');
    await db.setSetting('companion_name', _nameCtrl.text.trim().isEmpty ? '薄荷喵' : _nameCtrl.text.trim());
    await db.setSetting('companion_personality', _personality);
    await db.setSetting('companion_avatar_path', _avatarPath ?? '');
    await db.setSetting('companion_custom_quotes', jsonEncode(_customQuotes));
    await db.setSetting('companion_secret_unlocked', _secretUnlocked ? '1' : '0');
    await db.setSetting('companion_use_mature', _useMature ? '1' : '0');
    if (!silent && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('陪伴角色设置已保存')));
    }
  }

  Future<void> _pickAvatar() async {
    final files = await FilePicker.pickFiles(type: FileType.image);
    if (files.isEmpty || files.first.path == null) return;
    final src = File(files.first.path!);
    final dir = await getApplicationDocumentsDirectory();
    final dest = File(p.join(dir.path, 'custom_companion_avatar_${DateTime.now().millisecondsSinceEpoch}.jpg'));
    await src.copy(dest.path);
    setState(() => _avatarPath = dest.path);
    await _persist(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final cfg = _curConfig();
    return Scaffold(
      appBar: AppBar(title: const Text('陪伴角色设置')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            GestureDetector(
                              onTap: () => CompanionService.showBubble(context, cfg, CompanionService.pickForPoke(cfg), forceShow: true),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(18),
                                child: Image(image: cfg.avatarProvider, width: 62, height: 62, fit: BoxFit.cover),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(cfg.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    spacing: 8,
                                    children: [
                                      OutlinedButton(onPressed: _pickAvatar, child: const Text('相册换头像', style: TextStyle(fontSize: 11))),
                                      if (_avatarPath != null && _avatarPath!.isNotEmpty)
                                        TextButton(
                                          onPressed: () async {
                                            setState(() => _avatarPath = null);
                                            await _persist(silent: true);
                                          },
                                          child: const Text('恢复默认', style: TextStyle(fontSize: 11)),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 20, color: AppColors.border),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('开启记账陪伴气泡', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                          subtitle: const Text('关闭后安静记账，不弹出任何气泡', style: TextStyle(fontSize: 11)),
                          value: _enabled,
                          activeColor: AppColors.primary,
                          onChanged: (v) async {
                            setState(() => _enabled = v);
                            await _persist(silent: true);
                          },
                        ),
                        TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: '角色昵称')),
                      ],
                    ),
                  ),
                ),
                if (_secretUnlocked) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF19352F), Color(0xFF254D44)]),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFFE5BF6A), width: 1.4),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.asset('assets/images/mint_cat_mature.jpg', width: 50, height: 50, fit: BoxFit.cover),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${cfg.name} · 御姐形态', style: const TextStyle(color: Color(0xFFF5D78E), fontSize: 14, fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 2),
                                  const Text('独立黑金气泡与专属姐系语录', style: TextStyle(color: Colors.white70, fontSize: 11)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton(
                                style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE5BF6A), foregroundColor: const Color(0xFF1A2B26)),
                                onPressed: () async {
                                  setState(() => _useMature = !_useMature);
                                  await _persist(silent: true);
                                  if (mounted) {
                                    final nextCfg = _curConfig();
                                    CompanionService.showBubble(context, nextCfg, CompanionService.pickForPoke(nextCfg), forceShow: true);
                                  }
                                },
                                child: Text(_useMature ? '切回 Q 版形态' : '切换为御姐形态', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white30)),
                              onPressed: () async {
                                setState(() {
                                  _secretUnlocked = false;
                                  _useMature = false;
                                });
                                await _persist(silent: true);
                              },
                              child: const Text('重新隐藏', style: TextStyle(fontSize: 12)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('性格模式', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.sub)),
                        const SizedBox(height: 10),
                        SegmentedButton<String>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(value: 'tsundere', label: Text('傲娇毒舌')),
                            ButtonSegment(value: 'gentle', label: Text('温柔陪伴')),
                          ],
                          selected: {_personality},
                          onSelectionChanged: (v) async {
                            setState(() => _personality = v.first);
                            await _persist(silent: true);
                          },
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
                        const Text('自定义专属台词', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.sub)),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(child: TextField(controller: _quoteCtrl, decoration: const InputDecoration(hintText: '输入一句专属台词…', isDense: true))),
                            const SizedBox(width: 8),
                            FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                              onPressed: () async {
                                final q = _quoteCtrl.text.trim();
                                if (q.isEmpty) return;
                                setState(() {
                                  _customQuotes.add(q);
                                  _quoteCtrl.clear();
                                });
                                await _persist(silent: true);
                              },
                              child: const Text('添加'),
                            ),
                          ],
                        ),
                        if (_customQuotes.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: _customQuotes.asMap().entries.map((e) => InputChip(
                                  label: Text(e.value, style: const TextStyle(fontSize: 11)),
                                  backgroundColor: AppColors.primaryLight,
                                  onDeleted: () async {
                                    setState(() => _customQuotes.removeAt(e.key));
                                    await _persist(silent: true);
                                  },
                                )).toList(),
                          ),
                        ],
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
                    onPressed: () async {
                      await _persist();
                      if (mounted) Navigator.pop(context, true);
                    },
                    child: const Text('保存设置', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
    );
  }
}
