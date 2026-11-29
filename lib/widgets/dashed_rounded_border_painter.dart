import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class DashedRoundedBorderPainter extends CustomPainter {
  DashedRoundedBorderPainter({
    this.color = kAccentLight,
    this.radius = 16,
    this.strokeWidth = 2,
    this.dashLength = 7,
    this.gapLength = 5,
  });

  final Color color;
  final double radius, strokeWidth, dashLength, gapLength;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            strokeWidth / 2,
            strokeWidth / 2,
            math.max(size.width - strokeWidth, 0),
            math.max(size.height - strokeWidth, 0),
          ),
          Radius.circular(radius),
        ),
      );
    for (final m in path.computeMetrics()) {
      double d = 0;
      while (d < m.length) {
        final end = math.min(d + dashLength, m.length);
        canvas.drawPath(m.extractPath(d, end), paint);
        d = end + gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant DashedRoundedBorderPainter old) =>
      old.color != color ||
      old.radius != radius ||
      old.strokeWidth != strokeWidth ||
      old.dashLength != dashLength ||
      old.gapLength != gapLength;
}
