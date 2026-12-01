import 'package:flutter/material.dart';

import 'soft_loading_gradient.dart';

/// Reveals an image once its first frame is decoded.
///
/// While the image is loading, the same space is filled by
/// [SoftLoadingGradient]. When the frame arrives the image fades in over the
/// gradient, then the gradient is removed from the tree.
///
/// Pass it from an [Image]'s `frameBuilder`:
///
/// ```dart
/// frameBuilder: (context, child, frame, wasSynchronouslyLoaded) => ImageReveal(
///   hasFrame: wasSynchronouslyLoaded || frame != null,
///   child: child,
/// ),
/// ```
/// A ready-made [Image.frameBuilder] that pairs every image with the loading
/// gradient and fade-in reveal.
Widget imageRevealFrameBuilder(
  BuildContext context,
  Widget child,
  int? frame,
  bool wasSynchronouslyLoaded,
) {
  return ImageReveal(
    hasFrame: wasSynchronouslyLoaded || frame != null,
    child: child,
  );
}

class ImageReveal extends StatefulWidget {
  const ImageReveal({
    super.key,
    required this.hasFrame,
    required this.child,
    this.duration = const Duration(milliseconds: 320),
    this.curve = Curves.easeOutCubic,
  });

  /// Whether the image has a decoded frame to show.
  final bool hasFrame;

  /// The image to fade in.
  final Widget child;

  final Duration duration;
  final Curve curve;

  @override
  State<ImageReveal> createState() => _ImageRevealState();
}

class _ImageRevealState extends State<ImageReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  late final Animation<double> _opacity = _controller.drive(
    CurveTween(curve: widget.curve),
  );

  bool _showPlaceholder = false;

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener(_handleStatus);
    if (widget.hasFrame) {
      // Cached or synchronously decoded images should not flash a placeholder.
      _controller.value = 1;
    } else {
      _showPlaceholder = true;
    }
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && _showPlaceholder && mounted) {
      setState(() => _showPlaceholder = false);
    }
  }

  @override
  void didUpdateWidget(covariant ImageReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.hasFrame && widget.hasFrame) {
      _controller.forward(from: 0);
    } else if (oldWidget.hasFrame && !widget.hasFrame) {
      // A new image provider is decoding in this position: reset the reveal.
      _controller.value = 0;
      setState(() => _showPlaceholder = true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Widget image = FadeTransition(opacity: _opacity, child: widget.child);
    if (!_showPlaceholder) return image;
    return Stack(
      fit: StackFit.passthrough,
      children: <Widget>[
        const Positioned.fill(child: SoftLoadingGradient()),
        image,
      ],
    );
  }
}
