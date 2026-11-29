import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'step_label.dart';

class ScreenTitle extends StatelessWidget {
  const ScreenTitle({
    super.key,
    this.step,
    required this.title,
    this.sub,
    this.padding = const EdgeInsets.fromLTRB(20, 4, 20, 0),
    this.titleSize = 28,
    this.subSize = 14,
    this.titleWeight = FontWeight.w800,
    this.subWeight = FontWeight.w400,
  });

  final String? step, sub;
  final String title;
  final EdgeInsetsGeometry padding;
  final double titleSize, subSize;
  final FontWeight titleWeight, subWeight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (step != null) ...<Widget>[
            StepLabel(step!),
            const SizedBox(height: 8),
          ],
          Text(
            title,
            style: TextStyle(
              fontSize: titleSize,
              height: 1.15,
              fontWeight: titleWeight,
              letterSpacing: -0.5,
              color: kInk,
            ),
          ),
          if (sub != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              sub!,
              style: TextStyle(
                fontSize: subSize,
                height: 1.45,
                fontWeight: subWeight,
                color: kMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
