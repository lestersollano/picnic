import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../theme/app_theme.dart';

class FoodPlaceholder extends StatelessWidget {
  const FoodPlaceholder({super.key, this.height = 84, this.radius = 10});
  final double height, radius;
  @override
  Widget build(BuildContext context) => Container(
    height: height,
    width: double.infinity,
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[kCream, kAccentWash],
      ),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: kCreamLine),
    ),
    child: const Icon(LucideIcons.utensils, size: 34, color: kAccentSky),
  );
}
