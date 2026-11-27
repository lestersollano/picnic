import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class DashedRoundedBorderPainter extends CustomPainter {
  DashedRoundedBorderPainter({this.color = kAccentLight});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            1,
            1,
            math.max(size.width - 2, 0),
            math.max(size.height - 2, 0),
          ),
          const Radius.circular(16),
        ),
      );
    for (final m in path.computeMetrics()) {
      double d = 0;
      while (d < m.length) {
        final end = math.min(d + 7, m.length);
        canvas.drawPath(m.extractPath(d, end), paint);
        d = end + 5;
      }
    }
  }

  @override
  bool shouldRepaint(covariant DashedRoundedBorderPainter old) =>
      old.color != color;
}
