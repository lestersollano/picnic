import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'image_reveal.dart';

/// Circular profile image with a tinted monogram fallback.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.initials,
    this.avatarUrl,
    this.size = 38,
    this.tint = kAccentWash,
  });

  final String initials;
  final String? avatarUrl;
  final double size;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final String? source = avatarUrl?.trim();
    if (source != null && source.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          source,
          width: size,
          height: size,
          fit: BoxFit.cover,
          frameBuilder: imageRevealFrameBuilder,
          errorBuilder: (_, _, _) => _monogram(),
        ),
      );
    }
    return _monogram();
  }

  Widget _monogram() {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: tint,
        border: Border.all(color: kLine),
      ),
      child: Text(
        initials.toUpperCase(),
        style: TextStyle(
          fontSize: size * 0.34,
          fontWeight: FontWeight.w800,
          color: kAccentDeep,
        ),
      ),
    );
  }
}
