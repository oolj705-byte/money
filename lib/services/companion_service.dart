import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import '../db/app_db.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import 'companion_quotes.dart';

class CompanionConfig {
  final bool enabled;
  final String name;
  final String personality; // tsundere, gentle
  final String? customAvatarPath;
  final List<String> customQuotes;
  final bool secretUnlocked;
  final bool useMature;

  const CompanionConfig({
    this.enabled = true,
    this.name = '薄荷喵',
    this.personality = 'tsundere',
    this.customAvatarPath,
    this.customQuotes = const [],
    this.secretUnlocked = false,
    this.useMature = false,
  });

  bool get isMatureActive => secretUnlocked && useMature;

  ImageProvider get avatarProvider {
    if (customAvatarPath != null && customAvatarPath!.isNotEmpty && File(customAvatarPath!).existsSync()) {
      return FileImage(File(customAvatarPath!));
    }
    return AssetImage(isMatureActive ? 'assets/images/mint_cat_mature.jpg' : 'assets/images/mint_cat_chibi.jpg');
  }

  factory CompanionConfig.fromSettings(Map<String, String> s) {
    List<String> cq = [];
    final raw = s['companion_custom_quotes'];
    if (raw != null && raw.isNotEmpty) {
      try {
        cq = (jsonDecode(raw) as List).map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
      } catch (_) {}
    }
    return CompanionConfig(
      enabled: (s['companion_enabled'] ?? '1') == '1',
      name: (s['companion_name'] ?? '').trim().isEmpty ? '薄荷喵' : s['companion_name']!.trim(),
      personality: s['companion_personality'] == 'gentle' ? 'gentle' : 'tsundere',
      customAvatarPath: s['companion_avatar_path'],
      customQuotes: cq,
      secretUnlocked: s['companion_secret_unlocked'] == '1',
      useMature: s['companion_use_mature'] == '1',
    );
  }
}

class CompanionService {
  static final _rng = Random();
  static final List<String> _recent = [];
  static OverlayEntry? _activeEntry;

  static Future<CompanionConfig> loadConfig() async {
    final s = await AppDb.instance.getAllSettings();
    return CompanionConfig.fromSettings(s);
  }

  static String _pickFrom(List<String> pool) {
    if (pool.isEmpty) return '记好啦~';
    final fresh = pool.where((q) => !_recent.contains(q)).toList();
    final src = fresh.isNotEmpty ? fresh : pool;
    final picked = src[_rng.nextInt(src.length)];
    _recent.add(picked);
    if (_recent.length > 8) _recent.removeAt(0);
    return picked;
  }

  static Map<String, List<String>> _bank(CompanionConfig cfg) {
    if (cfg.isMatureActive) return CompanionQuotes.mature;
    return cfg.personality == 'gentle' ? CompanionQuotes.gentle : CompanionQuotes.tsundere;
  }

  static String pickForTx(CompanionConfig cfg, TxRecord tx, String catName) {
    final bank = _bank(cfg);
    final dt = DateTime.tryParse(tx.date.replaceAll('/', '-')) ?? DateTime.now();
    final isNight = dt.hour >= 22 && dt.minute >= 30 || dt.hour >= 23 || dt.hour < 4;

    String key = 'general';
    if (catName.contains('医') || catName.contains('药') || catName.contains('病')) {
      key = 'med';
    } else if (tx.txType == 'offset') {
      key = 'offset';
    } else if (tx.txType == 'income' || tx.txType == 'interest') {
      key = 'income';
    } else if (isNight && tx.txType == 'expense') {
      key = 'night';
    } else if (tx.txType == 'expense' && tx.amount >= 300) {
      key = 'big';
    } else if (catName.contains('餐') || catName.contains('外卖') || catName.contains('食') || catName.contains('饮') || catName.contains('奶茶') || catName.contains('咖啡')) {
      key = 'food';
    } else if (catName.contains('购') || catName.contains('娱') || catName.contains('服') || catName.contains('数码')) {
      key = 'shop';
    }
    return _pickFrom(bank[key] ?? bank['general']!);
  }

  static String pickForPoke(CompanionConfig cfg) {
    final bank = _bank(cfg);
    final pool = <String>[...(bank['general'] ?? const []), ...cfg.customQuotes];
    return _pickFrom(pool);
  }

  static void showBubble(BuildContext context, CompanionConfig cfg, String text, {bool forceShow = false}) {
    if (!forceShow && !cfg.enabled) return;
    _activeEntry?.remove();
    _activeEntry = null;

    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => _CompanionToastWidget(
        cfg: cfg,
        text: text,
        onDismiss: () {
          if (_activeEntry == entry) {
            entry.remove();
            _activeEntry = null;
          }
        },
      ),
    );
    _activeEntry = entry;
    overlay.insert(entry);
  }
}

class _CompanionToastWidget extends StatefulWidget {
  final CompanionConfig cfg;
  final String text;
  final VoidCallback onDismiss;
  const _CompanionToastWidget({required this.cfg, required this.text, required this.onDismiss});

  @override
  State<_CompanionToastWidget> createState() => _CompanionToastWidgetState();
}

class _CompanionToastWidgetState extends State<_CompanionToastWidget> {
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() { if (mounted) setState(() => _visible = true); });
    Future.delayed(const Duration(milliseconds: 3500), () {
      if (!mounted) return;
      setState(() => _visible = false);
      Future.delayed(const Duration(milliseconds: 260), () {
        if (mounted) widget.onDismiss();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final mature = widget.cfg.isMatureActive;
    final topPad = MediaQuery.of(context).padding.top + 10;

    return Positioned(
      top: topPad,
      left: 14,
      right: 14,
      child: Material(
        color: Colors.transparent,
        child: AnimatedSlide(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          offset: _visible ? Offset.zero : const Offset(0, -1.2),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 240),
            opacity: _visible ? 1 : 0,
            child: GestureDetector(
              onTap: widget.onDismiss,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  gradient: mature ? const LinearGradient(colors: [Color(0xFF162E29), Color(0xFF22463E)]) : null,
                  color: mature ? null : Colors.white.withOpacity(0.97),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: mature ? const Color(0xFFE5BF6A) : const Color(0xFFCBECE1), width: 1.4),
                  boxShadow: [BoxShadow(color: const Color(0xFF0B4E3F).withOpacity(0.22), blurRadius: 24, offset: const Offset(0, 10))],
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image(image: widget.cfg.avatarProvider, width: 44, height: 44, fit: BoxFit.cover),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.cfg.name,
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: mature ? const Color(0xFFF5D78E) : AppColors.primaryDark),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.text,
                            style: TextStyle(fontSize: 12.5, height: 1.4, color: mature ? const Color(0xFFF3FAF7) : AppColors.text),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
