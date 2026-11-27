import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'step_label.dart';

class ScreenTitle extends StatelessWidget {
  const ScreenTitle({super.key, this.step, required this.title, this.sub});
  final String? step, sub;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (step != null) StepLabel(step!),
          const SizedBox(height: 6),
          Text(
            title,
            style: const TextStyle(
              fontSize: 28,
              height: 1.15,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              color: kInk,
            ),
          ),
          if (sub != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              sub!,
              style: const TextStyle(fontSize: 14, height: 1.4, color: kMuted),
            ),
          ],
        ],
      ),
    );
  }
}
