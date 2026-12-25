import 'package:flutter/material.dart';

class AppColors {
  static const bg = Color(0xFFEFF4F2);
  static const card = Color(0xFFFFFFFF);
  static const primary = Color(0xFF129678);
  static const primaryLight = Color(0xFFE6F7F2);
  static const primaryDark = Color(0xFF0B6E58);
  static const text = Color(0xFF16221F);
  static const sub = Color(0xFF637570);
  static const muted = Color(0xFF95A5A0);
  static const expense = Color(0xFFE05A5A);
  static const amber = Color(0xFFD98A2B);
  static const amberBg = Color(0xFFFFF4E5);
  static const blue = Color(0xFF2F6FD6);
  static const blueBg = Color(0xFFE9F2FF);
  static const border = Color(0xFFE6EFEA);

  static const chartPalette = [
    Color(0xFF149A7C),
    Color(0xFF48BFE3),
    Color(0xFFF4A261),
    Color(0xFF9B8AFB),
    Color(0xFFE05A5A),
    Color(0xFF2A9D8F),
    Color(0xFFE9C46A),
    Color(0xFF6C9A8B),
  ];
}

ThemeData buildAppTheme() {
  return ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      surface: AppColors.card,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: AppColors.card,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: Color(0xB3E2EDE9)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.bg,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    ),
  );
}

String fmtMoney(double v) {
  final neg = v < 0;
  final s = v.abs().toStringAsFixed(2);
  final parts = s.split('.');
  final buf = StringBuffer();
  final whole = parts[0];
  for (int i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) buf.write(',');
    buf.write(whole[i]);
  }
  return '${neg ? '-' : ''}${buf.toString()}.${parts[1]}';
}

String fmtDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String fmtDateTime(DateTime d) =>
    '${fmtDate(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:00';

String weekdayZh(int w) => const ['', '周一', '周二', '周三', '周四', '周五', '周六', '周日'][w];

class MoneyText extends StatelessWidget {
  final double amount;
  final String prefix;
  final double intSize;
  final double decSize;
  final Color color;
  final Color? decColor;

  const MoneyText({
    super.key,
    required this.amount,
    this.prefix = '¥ ',
    this.intSize = 32,
    this.decSize = 18,
    this.color = Colors.white,
    this.decColor,
  });

  @override
  Widget build(BuildContext context) {
    final full = fmtMoney(amount);
    final dotIdx = full.lastIndexOf('.');
    final intPart = dotIdx > 0 ? full.substring(0, dotIdx) : full;
    final decPart = dotIdx > 0 ? full.substring(dotIdx) : '';
    return Text.rich(
      TextSpan(
        style: TextStyle(fontFeatures: const [FontFeature.tabularFigures()], color: color),
        children: [
          if (prefix.isNotEmpty) TextSpan(text: prefix, style: TextStyle(fontSize: decSize, fontWeight: FontWeight.w600)),
          TextSpan(text: intPart, style: TextStyle(fontSize: intSize, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
          if (decPart.isNotEmpty)
            TextSpan(text: decPart, style: TextStyle(fontSize: decSize, fontWeight: FontWeight.w600, color: decColor ?? color.withOpacity(0.78))),
        ],
      ),
    );
  }
}

class EmeraldHero extends StatelessWidget {
  final Widget child;
  final double bottomPad;
  const EmeraldHero({super.key, required this.child, this.bottomPad = 48});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF1BB995), Color(0xFF0E8268)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -28,
            top: -20,
            child: Container(
              width: 136,
              height: 136,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withOpacity(0.08), width: 20),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(18, MediaQuery.of(context).padding.top + 14, 18, bottomPad),
            child: child,
          ),
        ],
      ),
    );
  }
}

class EmptyStateCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  const EmptyStateCard({super.key, required this.icon, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
        child: Column(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(18)),
              child: Icon(icon, color: AppColors.primary, size: 28),
            ),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.text)),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.sub), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
