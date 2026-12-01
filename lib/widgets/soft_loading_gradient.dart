import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A soft, slowly drifting gradient shown while an image is still decoding.
///
/// A pale blue highlight travels diagonally across a near-white tile, so a
/// waiting photo feels alive without pulling attention away from the content.
/// Motion is skipped when the platform asks for reduced animation.
class SoftLoadingGradient extends StatefulWidget {
  const SoftLoadingGradient({
    super.key,
    this.borderRadius = BorderRadius.zero,
    this.cycles,
  });

  final BorderRadius borderRadius;

  /// How many passes to play before the gradient settles, or null to keep
  /// drifting for as long as the placeholder stays on screen.
  final int? cycles;

  @override
  State<SoftLoadingGradient> createState() => _SoftLoadingGradientState();
}

class _SoftLoadingGradientState extends State<SoftLoadingGradient>
    with SingleTickerProviderStateMixin {
  static const Duration _duration = Duration(milliseconds: 1800);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _duration,
  );

  bool _animating = false;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener(_handleStatus);
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && widget.cycles != null) {
      setState(() {
        _animating = false;
        _finished = true;
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool shouldAnimate = !MediaQuery.disableAnimationsOf(context);
    if (shouldAnimate && !_animating && !_finished) {
      _animating = true;
      _controller.repeat(count: widget.cycles);
    } else if (!shouldAnimate && _animating) {
      _animating = false;
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: widget.borderRadius,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (BuildContext context, Widget? child) {
            // Without motion the highlight rests in the middle of the tile.
            final double progress = _animating ? _controller.value : 0.5;
            final double shift = (progress * 3) - 1.5;
            return DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment(-1.6 + shift, -0.7),
                  end: Alignment(-0.1 + shift, 0.7),
                  colors: const <Color>[
                    kAccentWash,
                    Color(0xFFF8FBFF),
                    kAccentWash,
                  ],
                  stops: const <double>[0.2, 0.5, 0.8],
                ),
                borderRadius: widget.borderRadius,
              ),
            );
          },
        ),
      ),
    );
  }
}
