import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A floating circular action used in the step 1 footer.
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.tooltip,
    this.size = 64,
    this.iconSize = 26,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final double size, iconSize;

  @override
  Widget build(BuildContext context) {
    final Widget button = Material(
      color: kBg,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox.square(
          dimension: size,
          child: Icon(
            icon,
            size: iconSize,
            color: kAccentDeep,
            semanticLabel: tooltip,
          ),
        ),
      ),
    );

    final Widget labelled = tooltip == null
        ? button
        : Tooltip(message: tooltip!, child: button);

    return Opacity(
      opacity: onTap == null ? 0.42 : 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: kBg,
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: kAccent.withValues(alpha: 0.16),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: labelled,
      ),
    );
  }
}
