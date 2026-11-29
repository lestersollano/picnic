import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    this.onTap,
    this.trailingIcon,
    this.height = 56,
    this.borderRadius = kRadius,
    this.textStyle,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? trailingIcon;
  final double height, borderRadius;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    final BorderRadius radius = BorderRadius.circular(borderRadius);
    return Opacity(
      opacity: enabled ? 1 : 0.42,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[kAccent, kAccentDeep],
          ),
          boxShadow: enabled
              ? <BoxShadow>[
                  BoxShadow(
                    color: kAccent.withValues(alpha: 0.28),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            splashColor: Colors.white.withValues(alpha: 0.18),
            highlightColor: Colors.white.withValues(alpha: 0.08),
            child: SizedBox(
              height: height,
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      label,
                      style:
                          textStyle ??
                          const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.1,
                            color: Colors.white,
                          ),
                    ),
                    if (trailingIcon != null) ...<Widget>[
                      const SizedBox(width: 10),
                      Icon(trailingIcon, size: 22, color: Colors.white),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
