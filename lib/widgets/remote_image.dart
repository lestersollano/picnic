import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../theme/app_theme.dart';
import 'image_reveal.dart';

/// Network image with the app's cream placeholder while loading or on error.
class RemoteImage extends StatelessWidget {
  const RemoteImage({
    super.key,
    required this.url,
    this.height,
    this.width,
    this.radius = 12,
    this.fit = BoxFit.cover,
  });

  final String? url;
  final double? height;
  final double? width;
  final double radius;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final Widget fallback = _Fallback(height: height, radius: radius);
    final String? source = url?.trim();
    if (source == null || source.isEmpty) return fallback;

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.network(
        source,
        height: height,
        width: width,
        fit: fit,
        frameBuilder: imageRevealFrameBuilder,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback({this.height, required this.radius});

  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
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
      child: const Center(
        child: Icon(LucideIcons.image, size: 30, color: kAccentSky),
      ),
    );
  }
}
