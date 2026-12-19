import 'dart:math';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class DonutSlice {
  final String label;
  final double value;
  final Color color;
  const DonutSlice(this.label, this.value, this.color);
}

class DonutChart extends StatelessWidget {
  final List<DonutSlice> slices;
  final double size;
  const DonutChart({super.key, required this.slices, this.size = 124});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _DonutPainter(slices)),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<DonutSlice> slices;
  _DonutPainter(this.slices);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) / 2 - 10;
    final bgPaint = Paint()
      ..color = const Color(0xFFEDF3F1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18;
    canvas.drawCircle(center, radius, bgPaint);

    final total = slices.fold<double>(0, (s, e) => s + e.value);
    if (total <= 0) return;

    double start = -pi / 2;
    for (final sl in slices) {
      final sweep = (sl.value / total) * 2 * pi;
      final paint = Paint()
        ..color = sl.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 18
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(Rect.fromCircle(center: center, radius: radius), start, sweep, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => old.slices != slices;
}

class TrendPoint {
  final String label;
  final double value;
  const TrendPoint(this.label, this.value);
}

class TrendLineChart extends StatelessWidget {
  final List<TrendPoint> points;
  const TrendLineChart({super.key, required this.points});

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return const SizedBox(height: 90, child: Center(child: Text('暂无趋势数据', style: TextStyle(color: AppColors.muted))));
    }
    return SizedBox(
      height: 110,
      width: double.infinity,
      child: CustomPaint(painter: _LinePainter(points)),
    );
  }
}

class _LinePainter extends CustomPainter {
  final List<TrendPoint> points;
  _LinePainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    final values = points.map((e) => e.value).toList();
    final minV = values.reduce(min);
    final maxV = values.reduce(max);
    final range = (maxV - minV).abs() < 0.01 ? 1.0 : (maxV - minV);

    final padL = 16.0, padR = 16.0, padT = 14.0, padB = 26.0;
    final w = size.width - padL - padR;
    final h = size.height - padT - padB;

    final path = Path();
    final coords = <Offset>[];
    for (int i = 0; i < points.length; i++) {
      final x = points.length == 1 ? padL + w / 2 : padL + (w * i / (points.length - 1));
      final y = padT + h - ((points[i].value - minV) / range) * h;
      coords.add(Offset(x, y));
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    final linePaint = Paint()
      ..color = AppColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, linePaint);

    final dotPaint = Paint()..color = AppColors.primaryDark;
    for (int i = 0; i < coords.length; i++) {
      canvas.drawCircle(coords[i], 3.8, dotPaint);
      final tp = TextPainter(
        text: TextSpan(text: points[i].label, style: const TextStyle(fontSize: 10, color: AppColors.sub)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(coords[i].dx - tp.width / 2, size.height - 16));
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => old.points != points;
}
