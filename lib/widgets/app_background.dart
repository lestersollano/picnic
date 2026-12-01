import 'dart:math';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'soft_loading_gradient.dart';

/// The pastel artwork shipped in `assets/images/`.
///
/// List any new `background_*.jpeg` file here and in `pubspec.yaml` to widen
/// the pool.
const List<String> kBackgroundImages = <String>[
  'assets/images/background_1.jpeg',
  'assets/images/background_2.jpeg',
  'assets/images/background_3.jpeg',
];

/// Paints one of [kBackgroundImages] behind [child], picked at random.
///
/// A new instance is created every time a screen opens, so each visit gets a
/// fresh background. The page starts on plain white and the artwork fades in
/// as soon as its first frame is decoded. The white veil keeps text and
/// controls readable while letting the soft shapes show through.
class AppBackground extends StatefulWidget {
  const AppBackground({super.key, required this.child});

  final Widget child;

  @override
  State<AppBackground> createState() => _AppBackgroundState();
}

class _AppBackgroundState extends State<AppBackground>
    with SingleTickerProviderStateMixin {
  static final Random _random = Random();

  /// Avoids showing the same image twice in a row across screens.
  static int? _lastIndex;

  /// White hold, then a quick fade to the artwork.
  static const Duration _fadeDuration = Duration(milliseconds: 400);

  late final int _index = _pickIndex();

  late final AnimationController _controller;
  late final Animation<double> _fade;

  /// The fade only starts once the image has a frame to show, so a slow
  /// decode never makes the background pop in at full strength.
  bool _fadeStarted = false;

  /// The soft gradient behind the artwork while it decodes.
  bool _showLoadingGradient = true;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _fadeDuration);
    _controller.addStatusListener(_handleFadeStatus);
    _fade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.1, 1, curve: Curves.easeOutCubic),
    );
  }

  void _handleFadeStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      setState(() => _showLoadingGradient = false);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _startFade() {
    if (_fadeStarted) return;
    _fadeStarted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.forward();
    });
  }

  static int _pickIndex() {
    if (kBackgroundImages.length == 1) {
      _lastIndex = 0;
      return 0;
    }
    int index;
    do {
      index = _random.nextInt(kBackgroundImages.length);
    } while (index == _lastIndex);
    _lastIndex = index;
    return index;
  }

  @override
  Widget build(BuildContext context) {
    // Decode at screen width rather than the asset's full 1530px so each
    // background uses a sensible amount of memory. The first frame can report
    // a zero width while the view is still being measured, in which case the
    // asset decodes at its natural size.
    final double screenWidth = MediaQuery.sizeOf(context).width;
    final int? cacheWidth = screenWidth <= 0
        ? null
        : (screenWidth * MediaQuery.devicePixelRatioOf(context)).round();

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        // A soft looping gradient holds the page until the artwork decodes.
        if (_showLoadingGradient)
          const SoftLoadingGradient(cycles: 2)
        else
          const ColoredBox(color: kBg),
        Image.asset(
          kBackgroundImages[_index],
          fit: BoxFit.cover,
          cacheWidth: cacheWidth,
          errorBuilder: (_, _, _) {
            // Stop the loop if the artwork cannot be decoded at all.
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _showLoadingGradient) {
                setState(() => _showLoadingGradient = false);
              }
            });
            return const SizedBox.shrink();
          },
          frameBuilder: (_, Widget child, int? frame, bool sync) {
            if (sync || frame != null) _startFade();
            return FadeTransition(opacity: _fade, child: child);
          },
        ),
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: <double>[0, 0.24, 0.58, 1],
                colors: <Color>[
                  Color(0xB8FFFFFF),
                  Color(0x80FFFFFF),
                  Color(0x6BFFFFFF),
                  Color(0x8CFFFFFF),
                ],
              ),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}
