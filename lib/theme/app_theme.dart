import 'package:flutter/material.dart';

class AppColors {
  static const bg = Color(0xFFF6F8F7);
  static const card = Color(0xFFFFFFFF);
  static const primary = Color(0xFF149A7C);
  static const primaryLight = Color(0xFFE6F6F2);
  static const primaryDark = Color(0xFF0D7A62);
  static const text = Color(0xFF1A2421);
  static const sub = Color(0xFF6B7C77);
  static const muted = Color(0xFF9AA8A4);
  static const expense = Color(0xFFE05A5A);
  static const amber = Color(0xFFD98A2B);
  static const amberBg = Color(0xFFFFF4E5);
  static const blue = Color(0xFF2F6FD6);
  static const blueBg = Color(0xFFE9F2FF);
  static const border = Color(0xFFE8EFEC);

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
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.border),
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
