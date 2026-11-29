import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class StepLabel extends StatelessWidget {
  const StepLabel(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
    decoration: BoxDecoration(
      color: kAccentWash,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 12,
        height: 1.1,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.7,
        color: kAccentDeep,
      ),
    ),
  );
}
